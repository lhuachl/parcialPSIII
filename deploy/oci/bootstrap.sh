#!/usr/bin/env bash
# Bootstrap de una VM OCI (Ubuntu / Oracle Linux) para el despliegue.
# Uso: sudo bash deploy/oci/bootstrap.sh
set -euo pipefail

DEV_PORT="${DEV_PORT:-8081}"
PROD_PORT="${PROD_PORT:-8082}"
BASE_DIR="${BASE_DIR:-/opt/parcial-condo}"
TARGET_USER="${SUDO_USER:-root}"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Ejecutar con sudo: sudo bash $0" >&2
  exit 1
fi

echo "==> Instalando dependencias base"
if command -v apt-get >/dev/null 2>&1; then
  apt-get update -y
  apt-get install -y ca-certificates curl
elif command -v dnf >/dev/null 2>&1; then
  dnf install -y ca-certificates curl
elif command -v yum >/dev/null 2>&1; then
  yum install -y ca-certificates curl
else
  echo "No se detectó apt/dnf/yum" >&2
  exit 1
fi

echo "==> Instalando Docker Engine + Compose plugin"
curl -fsSL https://get.docker.com | sh
systemctl enable --now docker

echo "==> Agregando ${TARGET_USER} al grupo docker"
usermod -aG docker "${TARGET_USER}" || true

echo "==> Creando directorios de despliegue"
mkdir -p "${BASE_DIR}/dev" "${BASE_DIR}/prod"
chown -R "${TARGET_USER}:${TARGET_USER}" "${BASE_DIR}"

echo "==> Configurando firewall local (si aplica)"
if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
  firewall-cmd --permanent --add-port="${PROD_PORT}/tcp"
  firewall-cmd --permanent --add-port="${DEV_PORT}/tcp"
  firewall-cmd --reload
  echo "Puertos abiertos con firewalld: ${PROD_PORT}/tcp, ${DEV_PORT}/tcp"
else
  echo "firewalld no está activo."
  echo "Si el firewall local bloquea, abrí ${PROD_PORT}/tcp y ${DEV_PORT}/tcp (iptables/nftables)."
fi

echo "==> Verificación"
docker --version
docker compose version

cat <<EOF

Bootstrap completado.

Pendientes manuales:
  1. En la consola de OCI: abrir ingress ${PROD_PORT}/tcp y ${DEV_PORT}/tcp en la Security List de la VCN.
  2. Configurar los secrets en GitHub (ver docs/DEPLOY.md).
  3. Hacer push a la rama dev para el primer despliegue.

IP pública de esta VM: \$(curl -s --max-time 5 https://ifconfig.me)
EOF
