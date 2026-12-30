#!/usr/bin/env bash
# Execute na raiz antes do scanner oficial.
set -euo pipefail
branch=$(git branch --show-current)
case "$branch" in
  develop|dev|development|desenvolvimento|desenv) ;;
  *) echo "Branch nao autorizada: $branch" >&2; exit 1 ;;
esac
dirty=$(git status --porcelain --untracked-files=all)
if [[ -n "$dirty" ]]; then
  echo "Arvore suja. Resolva antes da analise." >&2; exit 1
fi
sha=$(git rev-parse HEAD)
upstream=$(git rev-parse '@{u}')
if [[ "$sha" != "$upstream" ]]; then
  echo "HEAD difere do upstream local. Atualize conforme o fluxo." >&2; exit 1
fi
printf 'Branch: %s | Commit: %s\n' "$branch" "$sha"
echo 'OK local. Confirme que git fetch/pull foi realizado e o remoto nao mudou.'
