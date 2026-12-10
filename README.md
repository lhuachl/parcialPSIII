# parcial-condo

Aplicación React + TypeScript + Vite lista para desplegarse como contenedor.

## Stack

- React 19, TypeScript 7, Vite 8
- pnpm 9 (lockfile v9)
- Nginx para servir el build
- Docker / Docker Compose
- GitHub Actions → Docker Hub → OCI

## Desarrollo local

```bash
pnpm install
pnpm dev
```

## Scripts

| Comando | Descripción |
|---|---|
| `pnpm dev` | Servidor de desarrollo |
| `pnpm build` | Typecheck + build de producción |
| `pnpm lint` | Oxlint |
| `pnpm preview` | Preview del build |

## Docker

```bash
docker build -t parcial-condo:local .
docker compose up -d --build
# http://localhost:8080
```

El contenedor expone `/healthz` y usa un `HEALTHCHECK` propio.

## Pipeline CI/CD

`.github/workflows/pipeline.yml` se dispara en `push` y `pull_request` a `dev`/`main`:

1. **quality**: lint + build con pnpm.
2. **docker-test**: construye la imagen, la levanta con Compose y corre `scripts/smoke-test.sh`.
3. **publish**: publica en Docker Hub multi-arch (`linux/amd64,linux/arm64`) con tags `dev`/`latest`/`sha-<short>`.
4. **deploy-oci**: despliega por SSH en la VM OCI (`dev` → `:8081`, `main` → `:8082`).
5. **release**: en `main`, crea un Release con el reporte.

El resultado (incluida la **IP pública** y el healthcheck) queda en el Step Summary, como artifact `deployment-report` y como Release en `main`.

Guía completa: [docs/DEPLOY.md](docs/DEPLOY.md)
