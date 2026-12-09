# Guia de deploy — BookVerse na VPS

O BookVerse roda numa VPS Linux (Ubuntu 24.04) com Docker Compose. A mesma VPS hospeda outros projetos; um único **Caddy** recebe todo o tráfego (portas 80/443) e encaminha cada domínio para o projeto certo.

## Como está montado

| Parte | Onde fica na VPS | O que faz |
|---|---|---|
| API Spring Boot | container `bookverse-api` | Regras de negócio, JWT, Flyway |
| PostgreSQL 18 | container `banco` (volume `dados-banco`) | Dados persistentes |
| Front-end | `/opt/sites/bookverse/frontend` | HTML + JavaScript estático |
| Regra do Caddy | `/opt/sites/bookverse/site.caddy` | Domínio, HTTPS, `/api` → API |
| Segredos | `/opt/bookverse/deploy/.env` | Senha do banco, chave JWT, admin |

Endereço: **https://bookverse.189-24-38-121.sslip.io** (o sslip.io resolve o IP direto no nome, sem precisar comprar domínio).

## Publicar uma nova versão

Do seu computador (Git Bash), na raiz do repositório:

```bash
./deploy/publicar.sh 189.24.38.121
```

O script empacota `backend`, `deploy` e `frontend`, envia para a VPS, recompila a API e atualiza o site. Na **primeira** publicação ele também gera o `.env` com senhas aleatórias.

## Comandos úteis (depois de entrar na VPS por SSH)

```bash
ssh -i ~/.ssh/conde_vps root@189.24.38.121
cd /opt/bookverse/deploy
```

| Para | Comando |
|---|---|
| Ver os containers | `docker compose ps` |
| Ver os logs da API | `docker compose logs --tail 100 bookverse-api` |
| Reiniciar a API | `docker compose restart bookverse-api` |
| Ver a senha do administrador | `grep ADMIN /opt/bookverse/deploy/.env` |
| Backup do banco | `docker compose exec -T banco pg_dump -U bookverse bookverse > backup.sql` |

## Problemas comuns

- **Site abre, mas dá erro ao carregar livros:** veja `docker compose logs bookverse-api`. Se a API ainda estiver subindo, aguarde ~30 s.
- **Certificado HTTPS não sai:** confira se as portas 80 e 443 estão liberadas no firewall (`ufw status`).
- **Mudei o front-end e não apareceu:** o navegador guarda cache; recarregue com Ctrl+Shift+R.
