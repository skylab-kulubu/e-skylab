#!/usr/bin/env bash
# YALNIZ YEREL DEMO: deploy/quickstart için sırları ve yerel sertifikaları üretir.
#
#   bash scripts/quickstart-secrets.sh            # .env yoksa üretir
#   bash scripts/quickstart-secrets.sh --force    # .env'i ve üretilen dosyaları yeniden üretir
#
# Ürettikleri (hepsi git dışı, deploy/quickstart/.gitignore):
#   deploy/quickstart/.env                               .env.example'daki her __URET*__ rastgele (chmod 600)
#   deploy/quickstart/generated/ca/ca.crt                yerel CA (yalnız *.localhost ve mailpit adlarına izinli)
#   deploy/quickstart/generated/tls/tls.crt, tls.key     caddy ve Mailpit'in sertifikası
#   deploy/quickstart/generated/rabbitmq/definitions.json  RabbitMQ topolojisi + demo kullanıcısı (parola özeti)
# CA'nın özel anahtarı sertifika imzalanır imzalanmaz silinir: bu CA'yla başka sertifika üretilemez.
# Parolalar değişeceği için --force'tan önce deploy/quickstart içinde docker compose down -v çalıştır.
# Gereken: bash (macOS /bin/bash 3.2 dahil), openssl (OpenSSL ya da LibreSSL), sed.
set -euo pipefail

usage() {
  sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
}

force=false
for arg in "$@"; do
  case $arg in
    --force) force=true ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      printf 'Bilinmeyen seçenek: %s\n' "$arg" >&2
      usage >&2
      exit 2
      ;;
  esac
done

script_path=$0
script_dir=$(dirname -- "$script_path")
quickstart_dir=$(cd -- "$script_dir/../deploy/quickstart" && pwd)
example_file="$quickstart_dir/.env.example"
env_file="$quickstart_dir/.env"
generated_dir="$quickstart_dir/generated"
definitions_template="$quickstart_dir/rabbitmq/definitions.template.json"

command -v openssl >/dev/null 2>&1 || {
  printf 'openssl bulunamadı; kurup yeniden çalıştır.\n' >&2
  exit 1
}

if [[ -e $env_file && $force != true ]]; then
  printf '%s zaten var; dokunulmadı.\n' "$env_file" >&2
  printf 'Yeniden üretmek için önce deploy/quickstart içinde docker compose down -v, sonra bash scripts/quickstart-secrets.sh --force.\n' >&2
  exit 1
fi

umask 077
work_dir=$(mktemp -d "${TMPDIR:-/tmp}/skylab-quickstart.XXXXXX")
trap 'rm -rf "$work_dir"' EXIT

random_hex() {
  openssl rand -hex "$1"
}

random_base64() {
  openssl rand -base64 "$1" | tr -d '\n'
}

# --- .env --------------------------------------------------------------------------------------
# .env.example satır satır kopyalanır; yalnız __URET*__ değerleri rastgele değerle değişir.
{
  printf '%s\n' "# YALNIZ YEREL DEMO — production'da kullanma. scripts/quickstart-secrets.sh üretti."
  printf '%s\n\n' '# Değerler rastgele; bu dosyayı paylaşma, depoya ekleme.'
  while IFS= read -r line || [[ -n $line ]]; do
    case $line in
      *=__URET__) value=$(random_hex 24) ;;
      *=__URET_KISA__) value=$(random_hex 8) ;;
      *=__URET_BASE64_32__) value=$(random_base64 32) ;;
      *=__URET_BASE64_33__) value=$(random_base64 33) ;;
      *=__URET_BASE64_48__) value=$(random_base64 48) ;;
      *=__URET*)
        printf '.env.example içinde bilinmeyen yer tutucu: %s\n' "$line" >&2
        exit 1
        ;;
      *)
        printf '%s\n' "$line"
        continue
        ;;
    esac
    printf '%s=%s\n' "${line%%=*}" "$value"
  done <"$example_file"
} >"$work_dir/env"

rabbitmq_username=$(sed -n 's/^QS_RABBITMQ_USERNAME=//p' "$work_dir/env")
rabbitmq_password=$(sed -n 's/^QS_RABBITMQ_PASSWORD=//p' "$work_dir/env")
if [[ -z $rabbitmq_username || -z $rabbitmq_password ]]; then
  printf 'QS_RABBITMQ_USERNAME ya da QS_RABBITMQ_PASSWORD üretilemedi.\n' >&2
  exit 1
fi

# --- Yerel CA ve sunucu sertifikası ------------------------------------------------------------
mkdir -p "$work_dir/generated/ca" "$work_dir/generated/tls" "$work_dir/generated/rabbitmq"

cat >"$work_dir/ca.cnf" <<'EOF'
[req]
distinguished_name = dn
prompt = no
[dn]
CN = SKY LAB quickstart yerel CA
[v3_ca]
basicConstraints = critical, CA:TRUE, pathlen:0
keyUsage = critical, keyCertSign, cRLSign
subjectKeyIdentifier = hash
nameConstraints = critical, permitted;DNS:localhost, permitted;DNS:mailpit
EOF

cat >"$work_dir/leaf.cnf" <<'EOF'
[v3_leaf]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid
subjectAltName = @names
[names]
DNS.1 = localhost
DNS.2 = e.localhost
DNS.3 = my.localhost
DNS.4 = admin.localhost
DNS.5 = api.localhost
DNS.6 = notify.localhost
DNS.7 = mail.localhost
DNS.8 = mailpit.localhost
DNS.9 = rabbitmq.localhost
DNS.10 = mailpit
EOF

openssl ecparam -name prime256v1 -genkey -noout -out "$work_dir/ca.key" 2>/dev/null
openssl req -new -x509 -sha256 -days 3650 -key "$work_dir/ca.key" \
  -config "$work_dir/ca.cnf" -extensions v3_ca \
  -out "$work_dir/generated/ca/ca.crt"

openssl ecparam -name prime256v1 -genkey -noout -out "$work_dir/generated/tls/tls.key" 2>/dev/null
openssl req -new -sha256 -key "$work_dir/generated/tls/tls.key" -subj '/CN=localhost' \
  -out "$work_dir/leaf.csr"
serial=$(random_hex 16)
# 397 gün: tarayıcıların sunucu sertifikasına tanıdığı en uzun süreden kısa.
openssl x509 -req -sha256 -days 397 -in "$work_dir/leaf.csr" \
  -CA "$work_dir/generated/ca/ca.crt" -CAkey "$work_dir/ca.key" -set_serial "0x$serial" \
  -extfile "$work_dir/leaf.cnf" -extensions v3_leaf \
  -out "$work_dir/generated/tls/tls.crt" 2>/dev/null
# CA anahtarı burada biter: bilgisayarın güvendiği bu CA ile başka sertifika imzalanamaz.
rm -f "$work_dir/ca.key"
openssl verify -CAfile "$work_dir/generated/ca/ca.crt" "$work_dir/generated/tls/tls.crt" >/dev/null

# --- RabbitMQ tanımları ------------------------------------------------------------------------
# rabbit_password_hashing_sha256: base64(tuz + sha256(tuz + parola)), tuz 4 bayt.
salt_escaped=$(random_hex 4 | sed 's/../\\x&/g')
printf '%b' "$salt_escaped" >"$work_dir/salt"
[[ $(wc -c <"$work_dir/salt" | tr -d ' ') == 4 ]] || {
  printf 'RabbitMQ parola tuzu 4 bayt üretilemedi.\n' >&2
  exit 1
}
{
  cat "$work_dir/salt"
  printf '%s' "$rabbitmq_password"
} | openssl dgst -sha256 -binary >"$work_dir/digest"
password_hash=$(cat "$work_dir/salt" "$work_dir/digest" | openssl base64 -A)
sed -e "s|__RABBITMQ_PASSWORD_HASH__|$password_hash|g" \
  -e "s|__RABBITMQ_USERNAME__|$rabbitmq_username|g" \
  "$definitions_template" >"$work_dir/generated/rabbitmq/definitions.json"
if grep -q '__RABBITMQ_' "$work_dir/generated/rabbitmq/definitions.json"; then
  printf 'RabbitMQ tanım şablonunda doldurulmamış yer tutucu kaldı.\n' >&2
  exit 1
fi

# --- Yerine koy --------------------------------------------------------------------------------
# Konteynerler (root olmayan kullanıcılarla) okuyabilsin diye üretilenler herkese okunur;
# .env yalnız sahibine. tls.key bu CA'dan başka hiçbir yerde geçerli olmayan bir demo anahtarıdır.
chmod 755 "$work_dir/generated" "$work_dir/generated/ca" "$work_dir/generated/tls" "$work_dir/generated/rabbitmq"
chmod 644 "$work_dir/generated/ca/ca.crt" "$work_dir/generated/tls/tls.crt" "$work_dir/generated/tls/tls.key" \
  "$work_dir/generated/rabbitmq/definitions.json"
chmod 600 "$work_dir/env"

rm -rf "$generated_dir"
mv "$work_dir/generated" "$generated_dir"
mv -f "$work_dir/env" "$env_file"

printf 'Hazır (yalnız yerel demo):\n'
printf '  %s (sırlar, chmod 600)\n' "$env_file"
printf '  %s (tarayıcının güveneceği yerel CA)\n' "$generated_dir/ca/ca.crt"
printf 'Sonra: cd deploy/quickstart && docker compose up -d\n'
printf 'Demo parolaları: grep QS_DEMO_ deploy/quickstart/.env\n'
