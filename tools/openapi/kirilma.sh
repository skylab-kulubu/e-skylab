#!/usr/bin/env bash
# Kırılan değişiklik raporu (ADR-0102 karar 8): oasdiff breaking ve operationId
# değişimleri. Kırmızı yapmaz; bulguları uyarı satırı, iş özeti ve (istenirse)
# PR yorumu olarak yazar. Her durumda 0 ile çıkar.
#
# Ortam: TABAN, ADAY (belge yolları), OASDIFF (ikili), ARAC (tools/openapi),
#        BELGE (görünen ad), YORUM (true/false), GH_TOKEN, PR (numara, boş olabilir),
#        GITHUB_REPOSITORY, GITHUB_STEP_SUMMARY (yoksa yazılmaz).
set -uo pipefail

ISARET='<!-- e-skylab openapi-gate -->'
ozet() { if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then cat >> "$GITHUB_STEP_SUMMARY"; else cat; fi; }

rc=0
kirilma=$("$OASDIFF" breaking "$TABAN" "$ADAY" --format singleline 2>&1) || rc=$?
if [[ $rc -ne 0 ]]; then
  echo "::warning title=OpenAPI kırılma denetimi::oasdiff çalışmadı (çıkış $rc); rapor yok."
  printf '%s\n' "$kirilma" | head -20
  kirilma=''
fi
opid=$(node "$ARAC/operation-ids.cjs" "$TABAN" "$ADAY" 2>&1) || opid=''

satirlar=()
while IFS= read -r s; do [[ -n "$s" ]] && satirlar+=("$s"); done <<< "$kirilma"
while IFS= read -r s; do [[ -n "$s" ]] && satirlar+=("$s"); done <<< "$opid"

{
  echo "### OpenAPI kırılan değişiklik: \`$BELGE\`"
  echo
  if [[ ${#satirlar[@]} -eq 0 ]]; then
    echo "Kırılan değişiklik yok."
  else
    echo "Uyarıdır, PR'ı kırmızı yapmaz (ADR-0102 karar 8). İstemcileri etkileyebilir:"
    echo
    for s in "${satirlar[@]}"; do echo "- ${s//$'\r'/}"; done
  fi
} > "${RUNNER_TEMP:-/tmp}/openapi-gate-rapor.md"

ozet < "${RUNNER_TEMP:-/tmp}/openapi-gate-rapor.md"
for s in "${satirlar[@]+"${satirlar[@]}"}"; do
  echo "::warning title=OpenAPI kırılan değişiklik::${s//$'\n'/ }"
done

if [[ "${YORUM:-false}" == "true" && -n "${PR:-}" && -n "${GH_TOKEN:-}" ]]; then
  govde="$ISARET"$'\n'"$(cat "${RUNNER_TEMP:-/tmp}/openapi-gate-rapor.md")"
  # --paginate ile --jq her sayfaya ayrı uygulanır: her eşleşen yorum bir satır
  # olur, ilki (en eskisi) bash'te seçilir.
  eskiler=$(gh api "repos/$GITHUB_REPOSITORY/issues/$PR/comments" --paginate \
    --jq ".[] | select(.body | startswith(\"$ISARET\")) | .id" 2>/dev/null) || eskiler=''
  eski=${eskiler%%$'\n'*}
  if [[ -n "$eski" ]]; then
    gh api -X PATCH "repos/$GITHUB_REPOSITORY/issues/comments/$eski" -f body="$govde" > /dev/null 2>&1 \
      || echo "::notice::PR yorumu güncellenemedi (pull-requests: write izni yok olabilir)."
  elif [[ ${#satirlar[@]} -gt 0 ]]; then
    gh api -X POST "repos/$GITHUB_REPOSITORY/issues/$PR/comments" -f body="$govde" > /dev/null 2>&1 \
      || echo "::notice::PR yorumu yazılamadı (pull-requests: write izni yok olabilir)."
  fi
fi
exit 0
