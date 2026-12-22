#!/usr/bin/env bash
# YALNIZ YEREL DEMO: hızlı kurulumun uçtan uca sınaması. Kurulum ayaktayken depo kökünde:
#
#   bash deploy/quickstart/sinama/uctan-uca.sh
#
# Sınadıkları:
#   - her konteyner çalışıyor (sağlık denetimi olanlar "healthy"), account-center-migrate "exited (0)";
#   - her servisin sağlık ucu 200; dış adresler caddy'den yerel CA ile HTTPS (curl --cacert);
#   - *.localhost adları konteyner ağında caddy'ye çözülür ve konteynerler yerel CA'ya güvenir;
#   - realm içe aktarılmış, ${QS_*} yer tutucuları dolmuş (Admin REST: istemci adresleri ve sırları);
#   - hesap merkezinin girişi Keycloak'a yönlendirir (PAR) ve Keycloak giriş formunu açar;
#   - SkyNotify Mailpit'e STARTTLS ile posta gönderir (SkyNotify STARTTLS'siz göndermez).
# QS_SINAMA_TARAYICI=1 ise iki demo kullanıcı tarayıcıda hesap merkezine girer (sinama/giris.cjs:
# Node, playwright-core ve Chrome gerekir; NODE_PATH playwright-core'un node_modules'ünü göstermeli).
# Posta sınaması core'un servis hesabına bir süreliğine SkyNotify şablon yazma rolü verir, bir şablon
# ekler ve rolü geri alır; şablon kalır.
# Gereken: bash, curl, jq, docker compose. Çıkış: 0 hepsi geçti, 1 en az biri kaldı, 2 ön koşul yok.
# Tek tırnak içindeki $ jq programına ve düz "${QS_*}" metnine aittir, kabuğa değil.
# shellcheck disable=SC2016
set -uo pipefail

kok=$(cd -- "$(dirname -- "$0")/../../.." && pwd)
qs="$kok/deploy/quickstart"
env_file="$qs/.env"
ca="$qs/generated/ca/ca.crt"
cikti=${QS_SINAMA_CIKTI:-}
is=$(mktemp -d "${TMPDIR:-/tmp}/skylab-sinama.XXXXXX")
trap 'rm -rf "$is"' EXIT

for arac in curl jq docker; do
  command -v "$arac" >/dev/null 2>&1 || {
    printf '%s bulunamadı.\n' "$arac" >&2
    exit 2
  }
done
if [[ ! -f $env_file || ! -f $ca ]]; then
  printf '.env ya da yerel CA yok: depo kökünde önce bash scripts/quickstart-secrets.sh\n' >&2
  exit 2
fi

deger() {
  sed -n "s/^$1=//p" "$env_file" | tail -n 1 | tr -d '\n'
}

E=$(deger QS_E_ORIGIN)
MY=$(deger QS_MY_ORIGIN)
ADMIN=$(deger QS_ADMIN_ORIGIN)
API=$(deger QS_API_ORIGIN)
NOTIFY=$(deger QS_NOTIFY_ORIGIN)
MAIL=$(deger QS_MAIL_ORIGIN)
MAILPIT=$(deger QS_MAILPIT_ORIGIN)
RABBIT=$(deger QS_RABBITMQ_ORIGIN)
REALM="$E/admin/realms/e-skylab"

gecen=0
kalan=0
gec() {
  gecen=$((gecen + 1))
  printf 'GEÇTİ  %s\n' "$1"
}
kal() {
  kalan=$((kalan + 1))
  printf 'KALDI  %s\n' "$1"
  if [[ $# -gt 1 && -n $2 ]]; then
    printf '       %s\n' "$2"
  fi
  if [[ -n ${GITHUB_ACTIONS:-} ]]; then
    printf '::error::%s\n' "$1"
  fi
  return 0
}
baslik() {
  printf '\n== %s\n' "$1"
}

compose() {
  docker compose -f "$qs/compose.yaml" "$@"
}

# Bütün dış istekler yerel CA ile doğrulanır; -k yok.
istek() {
  curl -sS --cacert "$ca" --max-time 30 "$@"
}

# https_2xx AD URL [JQ_KOŞULU]: 2xx (sağlık uçlarının çoğu 204 döner) ve (verildiyse) gövdede koşul.
# Koşulda $E kullanılabilir.
https_2xx() {
  local ad=$1 url=$2 kosul=${3:-} kod
  if ! kod=$(istek -o "$is/govde" -w '%{http_code}' "$url" 2>"$is/hata"); then
    kal "$ad" "$(head -c 300 "$is/hata")"
    return 0
  fi
  if [[ $kod != 2?? ]]; then
    kal "$ad" "HTTP $kod: $url"
    return 0
  fi
  if [[ -n $kosul ]] && ! jq -e --arg E "$E" "$kosul" "$is/govde" >/dev/null 2>&1; then
    kal "$ad" "yanıt beklenen gibi değil: $url"
    return 0
  fi
  gec "$ad"
}

# --- 1. Konteynerler -------------------------------------------------------------------------------
konteynerler() {
  local servisler ps servis satir durum saglik cikis
  baslik 'Konteynerler'
  if ! servisler=$(compose config --services 2>"$is/hata"); then
    kal 'compose config' "$(head -c 300 "$is/hata")"
    return 0
  fi
  ps=$(compose ps -a --format json | jq -c -s 'if length == 1 and (.[0] | type) == "array" then .[0] else . end | .[]')
  for servis in $servisler; do
    satir=$(printf '%s\n' "$ps" | jq -c --arg s "$servis" 'select(.Service == $s)' | head -n 1)
    if [[ -z $satir ]]; then
      kal "konteyner $servis" 'konteyner yok'
      continue
    fi
    durum=$(jq -r '.State' <<<"$satir")
    saglik=$(jq -r '.Health // ""' <<<"$satir")
    cikis=$(jq -r '.ExitCode // 0' <<<"$satir")
    if [[ $servis == account-center-migrate ]]; then
      if [[ $durum == exited && $cikis == 0 ]]; then
        gec "konteyner $servis (exited 0)"
      else
        kal "konteyner $servis" "durum $durum, çıkış $cikis"
      fi
    elif [[ $durum == running && ($saglik == "" || $saglik == healthy) ]]; then
      gec "konteyner $servis ($durum${saglik:+, $saglik})"
    else
      kal "konteyner $servis" "durum $durum${saglik:+, sağlık $saglik}"
    fi
  done
}

# --- 2. Sağlık uçları ve HTTPS ---------------------------------------------------------------------
saglik_uclari() {
  local kod
  baslik 'Sağlık uçları (dış adresler caddy üzerinden, yerel CA ile HTTPS)'
  https_2xx "Keycloak: OIDC keşif belgesi, iss $E/realms/e-skylab" \
    "$E/realms/e-skylab/.well-known/openid-configuration" '.issuer == ($E + "/realms/e-skylab")'
  https_2xx 'core: /v1/health' "$API/v1/health"
  https_2xx 'account-center: /api/health' "$MY/api/health"
  https_2xx 'skynotify-backend: /api/skynotify/health' "$API/api/skynotify/health"
  https_2xx 'skynotify-frontend: /api/health' "$NOTIFY/api/health"
  https_2xx 'skymail-frontend: /api/health' "$MAIL/api/health"
  https_2xx 'Mailpit: /api/v1/info' "$MAILPIT/api/v1/info" 'has("Version")'
  https_2xx 'RabbitMQ yönetim arayüzü' "$RABBIT/"

  baslik 'Sağlık uçları (yalnız konteyner ağında)'
  if compose exec -T keycloak bash -c \
    "exec 3<>/dev/tcp/127.0.0.1/9000 && printf 'GET /health/ready HTTP/1.0\r\nHost: localhost\r\n\r\n' >&3 && read -r durum <&3 && [[ \$durum == *' 200 '* ]]" \
    >/dev/null 2>&1; then
    gec 'keycloak: :9000/health/ready'
  else
    kal 'keycloak: :9000/health/ready'
  fi
  if compose exec -T skymail-frontend node -e \
    "fetch('http://skymail-backend:3000/readyz').then(r => process.exit(r.ok ? 0 : 1), () => process.exit(1))" \
    >/dev/null 2>&1; then
    gec 'skymail-backend: /readyz'
  else
    kal 'skymail-backend: /readyz'
  fi
  if compose exec -T inscribed curl -fsS -o /dev/null http://localhost:5000/health/ready >/dev/null 2>&1; then
    gec 'inscribed: /health/ready'
  else
    kal 'inscribed: /health/ready'
  fi

  baslik 'TLS'
  # Yerel CA olmadan el sıkışma kalmalı: sertifika gerçekten bu CA'dan.
  kod=0
  curl -sS --max-time 15 -o /dev/null "$MY/api/health" 2>/dev/null || kod=$?
  if [[ $kod == 60 ]]; then
    gec 'yerel CA olmadan sertifika reddediliyor (curl 60)'
  else
    kal 'yerel CA olmadan sertifika reddediliyor' "curl çıkışı $kod (60 beklenirdi)"
  fi
}

# --- 3. Konteyner ağında *.localhost -------------------------------------------------------------
konteyner_adlari() {
  local caddy_ip sonuc satir ad ip js
  baslik 'Konteyner ağında *.localhost (hesap merkezi konteynerinden, Node)'
  caddy_ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$(compose ps -q caddy)" 2>/dev/null)
  if [[ -z ${caddy_ip// /} ]]; then
    kal 'caddy konteynerinin adresi' 'docker inspect boş döndü'
    return 0
  fi
  # Ad çözümü ve HTTPS, konteynerin kendi çalışma zamanıyla (NODE_EXTRA_CA_CERTS yerel CA).
  js='
const dns = require("node:dns").promises;
(async () => {
  const origins = process.argv.slice(1);
  for (const origin of origins) {
    const host = new URL(origin).hostname;
    const { address } = await dns.lookup(host, { family: 4 });
    console.log("ad " + host + " " + address);
  }
  const discovery = await fetch(origins[0] + "/realms/e-skylab/.well-known/openid-configuration");
  const body = await discovery.json();
  console.log("kesif " + discovery.status + " " + body.issuer);
  const core = await fetch(origins[1] + "/v1/health");
  console.log("core " + core.status);
})().catch((error) => {
  console.error(String((error && error.cause) || error));
  process.exit(1);
});'
  if ! sonuc=$(compose exec -T account-center node -e "$js" "$E" "$API" "$MY" "$NOTIFY" "$MAIL" "$MAILPIT" 2>"$is/hata"); then
    kal 'hesap merkezi konteynerinden ad çözümü ve HTTPS' "$(head -c 300 "$is/hata")"
    return 0
  fi
  while IFS=' ' read -r tur ad ip; do
    case $tur in
      ad)
        if [[ " $caddy_ip " == *" $ip "* ]]; then
          gec "$ad → caddy ($ip)"
        else
          kal "$ad → caddy" "$ip çözüldü; caddy: ${caddy_ip% }"
        fi
        ;;
      kesif)
        if [[ $ad == 200 && $ip == "$E/realms/e-skylab" ]]; then
          gec 'konteynerden Keycloak keşif belgesi (yerel CA, iss dış adres)'
        else
          kal 'konteynerden Keycloak keşif belgesi' "HTTP $ad, iss $ip"
        fi
        ;;
      core)
        if [[ $ad == 2?? ]]; then
          gec 'konteynerden core /v1/health'
        else
          kal 'konteynerden core /v1/health' "HTTP $ad"
        fi
        ;;
    esac
  done <<<"$sonuc"
}

# --- 4. Realm --------------------------------------------------------------------------------------
yonetici_token() {
  deger QS_KEYCLOAK_ADMIN_PASSWORD | istek -X POST "$E/realms/master/protocol/openid-connect/token" \
    --data-urlencode grant_type=password --data-urlencode client_id=admin-cli \
    --data-urlencode "username=$(deger QS_KEYCLOAK_ADMIN_USERNAME)" --data-urlencode 'password@-' |
    jq -r '.access_token // empty'
}

kc() {
  istek -H "Authorization: Bearer $tok" "$@"
}

istemci_id() {
  jq -r --arg c "$1" '.[] | select(.clientId == $c) | .id' "$is/istemciler"
}

realm() {
  local istemci adres beklenen anahtar id deger_ kullanici gruplar
  baslik 'Realm (Admin REST)'
  tok=$(yonetici_token)
  if [[ -z $tok ]]; then
    kal 'master yöneticisiyle Admin REST token' 'QS_KEYCLOAK_ADMIN_* ile token alınamadı'
    return 0
  fi
  gec 'master yöneticisiyle Admin REST token'

  if kc "$REALM" -o "$is/realm" && jq -e '.realm == "e-skylab" and .enabled == true' "$is/realm" >/dev/null 2>&1; then
    gec 'realm e-skylab içe aktarılmış'
  else
    kal 'realm e-skylab içe aktarılmış'
    return 0
  fi
  kc "$REALM/clients?max=500" -o "$is/istemciler"
  kc "$REALM/users?max=500&briefRepresentation=false" -o "$is/kullanicilar"
  kc "$REALM/groups?max=500&briefRepresentation=false" -o "$is/gruplar"

  for istemci in account-center admin skynotify skymail core skynotify-backend skymail-service skycms; do
    if [[ -n $(istemci_id "$istemci") ]]; then
      gec "istemci $istemci"
    else
      kal "istemci $istemci" 'yok'
    fi
  done

  if jq -e -s '[.[] | .. | strings | select(contains("${QS_"))] | length == 0' \
    "$is/realm" "$is/istemciler" "$is/kullanicilar" "$is/gruplar" >/dev/null; then
    gec 'realm, istemci, kullanıcı ve gruplarda doldurulmamış ${QS_*} yok'
  else
    kal 'doldurulmamış ${QS_*} kaldı' \
      "$(jq -r -s '[.[] | .. | strings | select(contains("${QS_"))] | unique | join(", ")' \
        "$is/realm" "$is/istemciler" "$is/kullanicilar" "$is/gruplar" | head -c 300)"
  fi

  # İstemci adresleri .env'deki kökenlerden: her satır istemci;alan;beklenen.
  while IFS=';' read -r istemci adres beklenen; do
    if jq -e --arg c "$istemci" --arg b "$beklenen" "[.[] | select(.clientId == \$c) | $adres] == [\$b]" \
      "$is/istemciler" >/dev/null 2>&1; then
      gec "istemci $istemci: $beklenen"
    else
      kal "istemci $istemci: $beklenen" \
        "$(jq -c --arg c "$istemci" '.[] | select(.clientId == $c) | {rootUrl, redirectUris}' "$is/istemciler" | head -c 300)"
    fi
  done <<EOF
account-center;.redirectUris[];$MY/api/auth/callback
account-center;.rootUrl;$MY
account-center;.attributes["backchannel.logout.url"];$MY/api/auth/backchannel-logout
account-center;.attributes["post.logout.redirect.uris"];$MY/api/auth/logout/callback
admin;.redirectUris[];$ADMIN/api/auth/callback
skynotify;.redirectUris[];$NOTIFY/api/auth/callback/keycloak
skymail;.redirectUris[];$MAIL/api/auth/callback/keycloak
EOF

  # İstemci sırları .env'dekiyle aynı (değerler basılmaz).
  while IFS='|' read -r istemci anahtar; do
    id=$(istemci_id "$istemci")
    deger_=$(kc "$REALM/clients/$id/client-secret" | jq -r '.value // empty')
    if [[ -n $deger_ && $deger_ == "$(deger "$anahtar")" ]]; then
      gec "istemci $istemci sırrı = $anahtar"
    else
      kal "istemci $istemci sırrı = $anahtar"
    fi
  done <<'EOF'
account-center|QS_ACCOUNT_CENTER_CLIENT_SECRET
admin|QS_ADMIN_CLIENT_SECRET
skymail|QS_SKYMAIL_CLIENT_SECRET
core|QS_CORE_CLIENT_SECRET
skynotify-backend|QS_SKYNOTIFY_BACKEND_CLIENT_SECRET
skymail-service|QS_SKYMAIL_SERVICE_CLIENT_SECRET
EOF

  # Demo kullanıcılar ve grupları.
  while IFS='|' read -r kullanici gruplar; do
    id=$(jq -r --arg u "$kullanici" '.[] | select(.username == $u) | .id' "$is/kullanicilar")
    if [[ -z $id ]]; then
      kal "kullanıcı $kullanici" 'yok'
      continue
    fi
    if kc "$REALM/users/$id/groups" | jq -e --arg g "$gruplar" '[.[].path] | sort == ($g | split(" ") | sort)' >/dev/null 2>&1; then
      gec "kullanıcı $kullanici: $gruplar"
    else
      kal "kullanıcı $kullanici: $gruplar"
    fi
  done <<'EOF'
demo-yonetici|/ADMIN /UYELER /UYELER/YK
demo-uye|/UYELER
EOF

  # SkyNotify'da kaldırılmış rol realm'de olmamalı.
  id=$(istemci_id skynotify)
  if kc "$REALM/clients/$id/roles?max=500" | jq -e '[.[].name] | index("skynotify:mails:tracking:read") == null' >/dev/null 2>&1; then
    gec 'kaldırılmış skynotify:mails:tracking:read rolü yok'
  else
    kal 'kaldırılmış skynotify:mails:tracking:read rolü yok'
  fi

  # Servis hesabı: core istemci kimliğiyle token alır.
  if [[ -n $(servis_token core QS_CORE_CLIENT_SECRET) ]]; then
    gec 'core servis hesabı token alıyor (client_credentials)'
  else
    kal 'core servis hesabı token alıyor (client_credentials)'
  fi
}

servis_token() {
  deger "$2" | istek -X POST "$E/realms/e-skylab/protocol/openid-connect/token" \
    --data-urlencode grant_type=client_credentials --data-urlencode "client_id=$1" --data-urlencode scope=openid \
    --data-urlencode 'client_secret@-' | jq -r '.access_token // empty'
}

# --- 5. Hesap merkezi girişi Keycloak'a yönlendirir ------------------------------------------------
giris_yonlendirmesi() {
  local kod konum
  baslik 'Hesap merkezi girişi'
  if ! kod=$(istek -o /dev/null -D "$is/basliklar" -c "$is/kavanoz" -w '%{http_code}' "$MY/api/auth/login?returnTo=%2F" 2>"$is/hata"); then
    kal 'hesap merkezi /api/auth/login' "$(head -c 300 "$is/hata")"
    return 0
  fi
  konum=$(tr -d '\r' <"$is/basliklar" | sed -n 's/^[Ll]ocation: //p' | tail -n 1)
  case $kod in
    302 | 303 | 307) ;;
    *)
      kal 'hesap merkezi /api/auth/login yönlendiriyor' "HTTP $kod"
      return 0
      ;;
  esac
  case $konum in
    "$E/realms/e-skylab/protocol/openid-connect/auth?"*client_id=account-center*) ;;
    *)
      kal "hesap merkezi girişi Keycloak'a yönlendiriyor" "Location: ${konum%%\?*}"
      return 0
      ;;
  esac
  gec "hesap merkezi girişi Keycloak'a yönlendiriyor ($kod)"
  case $konum in
    *request_uri=*) gec 'yetkilendirme isteği PAR ile (request_uri; istemci sırrı geçerli)' ;;
    *) kal 'yetkilendirme isteği PAR ile (request_uri)' ;;
  esac
  if ! kod=$(istek -L -o "$is/giris.html" -b "$is/kavanoz" -c "$is/kavanoz" -w '%{http_code}' "$konum" 2>"$is/hata"); then
    kal 'Keycloak giriş formu' "$(head -c 300 "$is/hata")"
    return 0
  fi
  if [[ $kod == 200 ]] && grep -q -E 'login-actions/|id="kc-' "$is/giris.html"; then
    gec 'Keycloak giriş formu açılıyor'
  else
    kal 'Keycloak giriş formu açılıyor' "HTTP $kod"
  fi
}

# --- 6. Tarayıcıyla giriş (isteğe bağlı) -----------------------------------------------------------
tarayici_girisi() {
  local kullanici anahtar
  [[ ${QS_SINAMA_TARAYICI:-} == 1 ]] || return 0
  baslik 'Tarayıcıyla giriş (Chrome, playwright-core)'
  while IFS='|' read -r kullanici anahtar; do
    if QS_SINAMA_PAROLA=$(deger "$anahtar") QS_SINAMA_KULLANICI=$kullanici QS_MY_ORIGIN=$MY QS_E_ORIGIN=$E \
      QS_SINAMA_CIKTI=${cikti:-$is} node "$qs/sinama/giris.cjs"; then
      gec "$kullanici hesap merkezine girdi"
    else
      kal "$kullanici hesap merkezine girdi"
    fi
  done <<'EOF'
demo-uye|QS_DEMO_MEMBER_PASSWORD
demo-yonetici|QS_DEMO_ADMIN_PASSWORD
EOF
}

# --- 7. SkyNotify → Mailpit (STARTTLS) -------------------------------------------------------------
skynotify_postasi() {
  local skynotify_id core_id hesap rol rol_kodu servis kod konu govde sablon i bulundu
  baslik 'SkyNotify → Mailpit (STARTTLS)'
  tok=$(yonetici_token)
  if [[ -z $tok ]]; then
    kal 'Admin REST token' ''
    return 0
  fi
  kc "$REALM/clients?max=500" -o "$is/istemciler"
  skynotify_id=$(istemci_id skynotify)
  core_id=$(istemci_id core)
  hesap=$(kc "$REALM/clients/$core_id/service-account-user" | jq -r '.id // empty')
  rol=$(kc "$REALM/clients/$skynotify_id/roles/skynotify%3Atemplates%3Awrite")
  # Şablonu yalnız bir kişi yazar; sınama süresince core'un servis hesabı yazar.
  rol_kodu=$(kc -X POST -H 'Content-Type: application/json' --data "[$rol]" -o /dev/null -w '%{http_code}' \
    "$REALM/users/$hesap/role-mappings/clients/$skynotify_id")
  if [[ $rol_kodu != 204 ]]; then
    kal 'core servis hesabına geçici şablon yazma rolü' "HTTP $rol_kodu"
    return 0
  fi

  servis=$(servis_token core QS_CORE_CLIENT_SECRET)
  konu="SKY LAB hızlı kurulum sınaması $(date +%s)-$$"
  govde=$(jq -nc --arg konu "$konu" '{
    name: $konu,
    subject: $konu,
    html_content: "<p>Hızlı kurulumun uçtan uca sınaması.</p>",
    plain_text_content: "Hızlı kurulumun uçtan uca sınaması.",
    react_email_content: "<p>Hızlı kurulumun uçtan uca sınaması.</p>"
  }')
  kod=$(istek -X POST -H "Authorization: Bearer $servis" -H 'Content-Type: application/json' --data "$govde" \
    -o "$is/sablon" -w '%{http_code}' "$API/api/skynotify/v1/templates")
  kc -X DELETE -H 'Content-Type: application/json' --data "[$rol]" -o /dev/null \
    "$REALM/users/$hesap/role-mappings/clients/$skynotify_id"
  sablon=$(jq -r '.id // empty' "$is/sablon" 2>/dev/null)
  if [[ $kod != 201 || -z $sablon ]]; then
    kal 'SkyNotify şablonu oluşturuldu' "HTTP $kod $(head -c 300 "$is/sablon")"
    return 0
  fi
  gec 'SkyNotify şablonu oluşturuldu'

  govde=$(jq -nc --arg s "$sablon" '{template_id: $s, recipient_email: "demo-uye@demo.yildizskylab.com", recipient_full_name: "Demo Üye", body_variables: {}}')
  kod=$(istek -X POST -H "Authorization: Bearer $servis" -H 'Content-Type: application/json' --data "$govde" \
    -o "$is/gonderim" -w '%{http_code}' "$API/api/skynotify/v1/mail_tasks/single")
  if [[ $kod != 201 ]]; then
    kal 'SkyNotify gönderimi kuyruğa alındı' "HTTP $kod $(head -c 300 "$is/gonderim")"
    return 0
  fi
  gec 'SkyNotify gönderimi kuyruğa alındı'

  bulundu=false
  for i in $(seq 1 60); do
    if istek "$MAILPIT/api/v1/messages?limit=100" 2>/dev/null |
      jq -e --arg k "$konu" '.messages | any(.Subject == $k and any(.To[]; .Address == "demo-uye@demo.yildizskylab.com"))' >/dev/null 2>&1; then
      bulundu=true
      break
    fi
    sleep 2
  done
  if [[ $bulundu == true ]]; then
    gec "posta Mailpit'te (SkyNotify STARTTLS zorunlu; yerel CA, ${i}. denemede)"
  else
    kal "posta Mailpit'te" '120 saniyede gelmedi; docker compose logs skynotify-backend'
  fi
}

konteynerler
saglik_uclari
konteyner_adlari
realm
giris_yonlendirmesi
tarayici_girisi
skynotify_postasi

printf '\nSonuç: %d geçti, %d kaldı.\n' "$gecen" "$kalan"
[[ $kalan == 0 ]]
