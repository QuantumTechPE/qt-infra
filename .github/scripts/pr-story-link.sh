#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Enlaza un PR desde qt/<n> con su historia: agrega "Historia: #N · QT-<n>" al
# inicio de la descripción si falta (sin cerrarla: la cierra la ratificación del
# pase en producción). Idempotente.
#
# Lo llama service-governance.yml (workflow_run, código de master). Antes iba en
# "Auto · Tablero" con pull_request_target, que GitHub bloquea por defecto en
# repos públicos desde diciembre de 2026.
#
# Entradas: GH_TOKEN (GitHub App), REPO (owner/repo), PR_NUMBER
# -----------------------------------------------------------------------------
set -euo pipefail

: "${GH_TOKEN:?}" "${REPO:?}" "${PR_NUMBER:?}"
# shellcheck source=lib-project.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib-project.sh"

pr="$(gh api "repos/${REPO}/pulls/${PR_NUMBER}")"
[[ "$(jq -r '.state' <<<"$pr")" == "open" ]] || exit 0
code="$(code_from_branch "$(jq -r '.head.ref' <<<"$pr")")"
[[ -n "$code" ]] || exit 0

story="$(story_by_code "$REPO" "$code" open | cut -d' ' -f2)"
if [[ -z "$story" ]]; then
  echo "PR #${PR_NUMBER}: no hay historia abierta ${STORY_PREFIX}-${code}."
  exit 0
fi

body="$(jq -r '.body // ""' <<<"$pr")"
if grep -qE "Historia: #${story}\b" <<<"$body"; then
  echo "PR #${PR_NUMBER}: ya está enlazado a #${story}."
  exit 0
fi
gh api -X PATCH "repos/${REPO}/pulls/${PR_NUMBER}" \
  -f body="$(printf 'Historia: #%s · **%s-%s**\n\n%s' "$story" "$STORY_PREFIX" "$code" "$body")" >/dev/null
echo "PR #${PR_NUMBER} enlazado a #${story} (${STORY_PREFIX}-${code})"
