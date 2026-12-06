#!/usr/bin/env bash
# Publica o BookVerse na VPS. Uso: ./deploy/publicar.sh IP_DA_VPS
set -euo pipefail

IP="${1:?Informe o IP da VPS: ./deploy/publicar.sh 1.2.3.4}"
CHAVE="$HOME/.ssh/conde_vps"
SSH="ssh -i $CHAVE -o StrictHostKeyChecking=accept-new root@$IP"
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
DOMINIO="bookverse.${IP//./-}.sslip.io"
TMP="$(mktemp -d)"

echo "==> Preparando o front-end (API no mesmo endereço: /api)"
cp -r "$RAIZ/frontend" "$TMP/frontend"
(cd "$TMP/frontend" && BOOKVERSE_API_URL=/api node scripts/gerar-config-api.mjs)

echo "==> Empacotando"
tar -czf "$TMP/bookverse.tar.gz" -C "$RAIZ" backend deploy -C "$TMP" frontend
scp -i "$CHAVE" -o StrictHostKeyChecking=accept-new "$TMP/bookverse.tar.gz" "root@$IP:/tmp/bookverse.tar.gz"

echo "==> Atualizando a VPS"
$SSH "DOMINIO=$DOMINIO bash -s" <<'REMOTO'
set -euo pipefail
mkdir -p /opt/bookverse /opt/sites/bookverse
cd /opt/bookverse
find . -mindepth 1 -maxdepth 1 ! -name deploy -exec rm -rf {} +
find deploy -mindepth 1 ! -name .env -exec rm -rf {} + 2>/dev/null || true
tar -xzf /tmp/bookverse.tar.gz -C /opt/bookverse && rm /tmp/bookverse.tar.gz

# Segredos gerados uma única vez, só na VPS.
if [ ! -f deploy/.env ]; then
  umask 077
  cat > deploy/.env <<ENV
DOMINIO=$DOMINIO
DB_PASSWORD=$(openssl rand -hex 24)
JWT_SECRET=$(openssl rand -hex 48)
ADMIN_EMAIL=cxxpdev@gmail.com
ADMIN_SENHA=$(openssl rand -base64 18 | tr -d '/+=' | cut -c1-20)
ENV
fi

# Site estático + regra do Caddy para este domínio.
rm -rf /opt/sites/bookverse/frontend
cp -r frontend /opt/sites/bookverse/frontend
cat > /opt/sites/bookverse/site.caddy <<CADDY
$DOMINIO {
	encode gzip
	handle /api/* {
		reverse_proxy bookverse-api:8080
	}
	handle {
		root * /srv-sites/bookverse/frontend
		file_server
	}
}
CADDY

cd deploy
docker compose up -d --build
docker image prune -f > /dev/null
docker compose ps
REMOTO
echo "==> Publicado: https://$DOMINIO"
