#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
PORT=${PORT:-4173}

if [ -s "$HOME/.nvm/nvm.sh" ]; then
  # shellcheck source=/dev/null
  source "$HOME/.nvm/nvm.sh"
  nvm use 22 >/dev/null 2>&1 || true
fi

cd "$ROOT/web"
echo "Construindo aplicação web (web/dist)..."
npm run build

IP=$(hostname -I 2>/dev/null | awk '{print $1}' || true)
echo ""
echo "================================================================"
echo " Fake Loc pronto para teste em rede local (iPadOS Safari)"
echo "----------------------------------------------------------------"
if [ -n "$IP" ]; then
  echo " Abra no Safari do iPad:  http://$IP:$PORT/"
else
  echo " Abra no Safari do iPad usando o IP desta máquina na porta $PORT"
fi
echo " (Para PWA offline com Service Worker, prefira deploy HTTPS Vercel)"
echo " Pressione Ctrl+C para encerrar."
echo "================================================================"
echo ""

exec npx vite preview --host 0.0.0.0 --port "$PORT"
