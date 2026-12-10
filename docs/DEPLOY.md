# Despliegue en OCI

Pipeline: `.github/workflows/pipeline.yml`

```
quality ──► docker-test ──► publish ──► deploy-oci ──► release
            (PR termina acá)  (push)      (push)        (main)
```

## Estrategia de ramas

| Rama | Tag Docker | Directorio en la VM | Puerto | Environment |
|---|---|---|---|---|
| `dev` | `:dev` + `:sha-<short>` | `/opt/parcial-condo/dev` | 8081 | `dev` |
| `main` | `:latest` + `:sha-<short>` | `/opt/parcial-condo/prod` | 8082 | `production` |

`dev` funciona como staging real: ambos entornos conviven en la misma VM con proyectos Compose distintos.

## 1. Preparar la VM OCI

- Crear una instancia (Ubuntu o Oracle Linux). La imagen es multi-arch (`amd64`/`arm64`), así que sirve tanto un shape x86 como Ampere A1 (ARM).
- Copiar el repo o solo el script:

```bash
sudo bash deploy/oci/bootstrap.sh
```

El script instala Docker + Compose, crea `/opt/parcial-condo/{dev,prod}` y abre los puertos en el firewall local.

- En la consola de OCI → VCN → Security List → **Add Ingress Rules**:
  - `0.0.0.0/0` → TCP `8082`
  - `0.0.0.0/0` → TCP `8081`
  - (opcional, solo tu IP) TCP `22`

> Oracle Linux suele traer reglas de iptables que rechazan tráfico. Si los puertos no responden, revisar `sudo iptables -L INPUT -n`.

## 2. Secrets y variables en GitHub

Settings → Secrets and variables → Actions:

| Nombre | Tipo | Valor |
|---|---|---|
| `DOCKERHUB_USERNAME` | secret | usuario de Docker Hub |
| `DOCKERHUB_TOKEN` | secret | PAT de Docker Hub con permiso **Read & Write** |
| `OCI_HOST` | secret | IP pública de la VM |
| `OCI_USER` | secret | `opc` (Oracle Linux) o `ubuntu` (Ubuntu) |
| `OCI_SSH_KEY` | secret | clave privada SSH (contenido completo, formato PEM/OpenSSH) |
| `OCI_SSH_PORT` | secret (opcional) | puerto SSH, por defecto `22` |

El repositorio de Docker Hub debe llamarse exactamente `parcial-condo` (el workflow publica `${DOCKERHUB_USERNAME}/parcial-condo`).

Si el repositorio de Docker Hub es **privado**, ejecutar una vez en la VM:

```bash
docker login -u <usuario>
```

## 3. Environments de GitHub

Settings → Environments:

- `dev`: sin aprobación.
- `production`: opcionalmente requerir reviewers para que el deploy a `main` espere aprobación.

## 4. Flujo de trabajo

```bash
git checkout -b dev
git push -u origin dev      # corre quality + docker-test + publish(:dev) + deploy staging
# PR dev -> main, checks requeridos
git checkout main
git merge dev && git push   # publish(:latest) + deploy producción + release
```

## 5. Resultado de la automatización

Cada deploy escribe en:

- **Step Summary** de la ejecución: tabla con estado, entorno, commit, imagen, digest, **IP pública**, URL y latencia del healthcheck.
- **Artifact `deployment-report`**: `report.md` + `report.json` (30 días).
- **Release** `vYYYY.MM.DD-<run>` en `main` con el mismo reporte.

También queda la URL del entorno en la pestaña *Environments* del repo.

## 6. Operación manual en la VM

```bash
cd /opt/parcial-condo/prod
cat compose.yaml
IMAGE=<usuario>/parcial-condo TAG=latest APP_PORT=8082 \
  docker compose -p parcial-condo-prod ps
IMAGE=<usuario>/parcial-condo TAG=latest APP_PORT=8082 \
  docker compose -p parcial-condo-prod logs -f
```

Rollback a un commit anterior:

```bash
IMAGE=<usuario>/parcial-condo TAG=sha-<short> APP_PORT=8082 \
  docker compose -p parcial-condo-prod up -d
```

## 7. Troubleshooting

| Síntoma | Causa probable |
|---|---|
| `unauthorized` al pushear | `DOCKERHUB_TOKEN` inválido o sin permiso Write |
| `permission denied (publickey)` | `OCI_SSH_KEY` mal copiada o `OCI_USER` incorrecto |
| Healthcheck falla tras el deploy | Puerto cerrado en Security List / firewall de la VM |
| `no such image` en la VM | Repo privado sin `docker login` en la VM |
| `port is already allocated` | Otro servicio usa el puerto 80/8081 en la VM (`sudo ss -ltnp`) |
| `exec format error` | Imagen publicada solo para la otra arquitectura (el workflow ya publica multi-arch) |
