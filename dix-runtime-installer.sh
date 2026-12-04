#!/usr/bin/env bash
#
# DIIX - Runtime & Services Installer for Ubuntu AWS
# Instalação interativa: Python/pip, Node.js via fnm, Docker/Compose,
# PostgreSQL e Redis. Detecta armazenamento NVMe e usa-o para os dados
# do fnm/Node.js e diretório de trabalho. Pacotes APT são instalados no
# filesystem raiz (que pode ou não estar em NVMe).
#
# Executar como usuário normal (não use sudo no script):
#   chmod +x dix-runtime-installer.sh
#   ./dix-runtime-installer.sh
#
set -Eeuo pipefail
IFS=$'\n\t'

NODE_VERSION="${NODE_VERSION:-26.14.0}"
NPM_VERSION="${NPM_VERSION:-11.21.3}"
TIMEZONE="${TIMEZONE:-America/Sao_Paulo}"
LOG_DIR="${HOME}/.local/state/dix-installer"
LOG_FILE="${LOG_DIR}/install.log"
mkdir -p "$LOG_DIR"
touch "$LOG_FILE"
chmod 600 "$LOG_FILE"
exec > >(tee -a "$LOG_FILE") 2>&1

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*"; }
die() { log "ERRO: $*"; exit 1; }
on_error() {
  local rc=$?
  log "Falha na linha ${BASH_LINENO[0]:-?} (código ${rc}). Log: ${LOG_FILE}"
  exit "$rc"
}
trap on_error ERR

[[ "${EUID}" -ne 0 ]] || die "Execute como usuário normal, sem sudo. O script solicitará sudo quando necessário."
command -v apt-get >/dev/null || die "apt-get não encontrado."
[[ -r /etc/os-release ]] || die "Não foi possível identificar o sistema."
# shellcheck disable=SC1091
source /etc/os-release
[[ "${ID:-}" == "ubuntu" ]] || die "Compatível somente com Ubuntu. Detectado: ${PRETTY_NAME:-desconhecido}"
command -v sudo >/dev/null || die "sudo não está instalado."
sudo -v

clear 2>/dev/null || true
cat <<'BANNER'
============================================================
 DIIX - INSTALADOR DE RUNTIMES E SERVIÇOS | UBUNTU AWS
============================================================
Este instalador é INTERATIVO. Nada será instalado sem você
selecionar os componentes e confirmar o resumo final.

Componentes disponíveis:
  1. Python 3 + pip + venv
  2. Node.js 26.14.0 LTS via fnm + npm 11.21.3
  3. Docker Engine + Docker Compose (plugin)
  4. PostgreSQL (servidor local)
  5. Redis (servidor local)

Armazenamento:
  - O instalador detecta volumes NVMe montados.
  - fnm/Node.js e a área de trabalho DIIX podem ficar no NVMe.
  - Pacotes APT (Python, PostgreSQL, Redis e Docker) são
    instalados no filesystem raiz do Ubuntu. Se a raiz estiver
    em NVMe, esses pacotes também estarão nesse NVMe.
  - Não formata, particiona nem apaga discos.
============================================================
BANNER

# Descobrir dispositivos NVMe montados sem modificar discos.
ROOT_SOURCE="$(findmnt -n -o SOURCE / 2>/dev/null || true)"
ROOT_FSTYPE="$(findmnt -n -o FSTYPE / 2>/dev/null || true)"
ROOT_SOURCE_REAL="$(readlink -f "$ROOT_SOURCE" 2>/dev/null || printf '%s' "$ROOT_SOURCE")"
ROOT_DISK=""
if [[ -n "$ROOT_SOURCE_REAL" ]]; then
  ROOT_DISK="$(lsblk -no PKNAME "$ROOT_SOURCE_REAL" 2>/dev/null | head -1 || true)"
fi
ROOT_IS_NVME="não"
if [[ "$ROOT_SOURCE_REAL" == /dev/nvme* || "${ROOT_DISK:-}" == nvme* ]]; then
  ROOT_IS_NVME="sim"
fi

mapfile -t NVME_MOUNTS < <(
  lsblk -rpno NAME,TYPE,TRAN,MOUNTPOINT 2>/dev/null |
  awk '$2=="part" && ($3=="nvme" || $1 ~ /^\/dev\/nvme/) && $4!="" {print $4}' |
  sort -u
)

echo
log "Ubuntu: ${PRETTY_NAME:-desconhecido}"
log "Filesystem raiz: ${ROOT_SOURCE:-desconhecido} (${ROOT_FSTYPE:-?}); raiz em NVMe: ${ROOT_IS_NVME}"
if ((${#NVME_MOUNTS[@]})); then
  echo "Volumes/partições NVMe montados:"
  printf '  - %s\n' "${NVME_MOUNTS[@]}"
else
  echo "Nenhum volume NVMe separado foi detectado como montado."
fi

echo
read -r -p "Deseja continuar com o instalador interativo? [s/N]: " CONTINUE
[[ "$CONTINUE" =~ ^[sS]([iI][mM])?$ ]] || { log "Cancelado pelo usuário."; exit 0; }

ask_component() {
  local label="$1" answer
  read -r -p "Instalar ${label}? [s/N]: " answer
  [[ "$answer" =~ ^[sS]([iI][mM])?$ ]]
}

DO_PYTHON=0
DO_NODE=0
DO_DOCKER=0
DO_POSTGRES=0
DO_REDIS=0

echo
log "Selecione os componentes:"
ask_component "Python 3 + pip + venv" && DO_PYTHON=1
ask_component "Node.js ${NODE_VERSION} via fnm + npm ${NPM_VERSION}" && DO_NODE=1
ask_component "Docker Engine + Docker Compose" && DO_DOCKER=1
ask_component "PostgreSQL" && DO_POSTGRES=1
ask_component "Redis" && DO_REDIS=1

if (( DO_PYTHON + DO_NODE + DO_DOCKER + DO_POSTGRES + DO_REDIS == 0 )); then
  log "Nenhum componente selecionado. Encerrando sem alterações."
  exit 0
fi

DEFAULT_BASE="${HOME}/.local/opt/dix"
if ((${#NVME_MOUNTS[@]})); then
  DEFAULT_BASE="${NVME_MOUNTS[0]}/dix-runtime/${USER}"
elif [[ "$ROOT_IS_NVME" == "sim" ]]; then
  DEFAULT_BASE="${HOME}/.local/opt/dix"
fi

echo
echo "Diretório base para fnm/Node.js e workspace DIIX."
echo "Sugestão detectada: ${DEFAULT_BASE}"
read -r -p "Informe outro caminho ou pressione Enter para aceitar: " CUSTOM_BASE
BASE_DIR="${CUSTOM_BASE:-$DEFAULT_BASE}"
BASE_DIR="${BASE_DIR%/}"
[[ -n "$BASE_DIR" && "$BASE_DIR" == /* ]] || die "O diretório base precisa ser um caminho absoluto."
if [[ -e "$BASE_DIR" && ! -d "$BASE_DIR" ]]; then
  die "O caminho existe e não é um diretório: ${BASE_DIR}"
fi

echo
echo "Resumo:"
printf '  Python/pip/venv:       %s\n' "$([[ $DO_PYTHON == 1 ]] && echo SIM || echo NÃO)"
printf '  Node.js/fnm/npm:      %s (%s)\n' "$([[ $DO_NODE == 1 ]] && echo SIM || echo NÃO)" "$NODE_VERSION"
printf '  Docker/Compose:       %s\n' "$([[ $DO_DOCKER == 1 ]] && echo SIM || echo NÃO)"
printf '  PostgreSQL:           %s\n' "$([[ $DO_POSTGRES == 1 ]] && echo SIM || echo NÃO)"
printf '  Redis:                %s\n' "$([[ $DO_REDIS == 1 ]] && echo SIM || echo NÃO)"
printf '  Base NVMe/workspace:  %s\n' "$BASE_DIR"
printf '  Log:                  %s\n' "$LOG_FILE"
echo
read -r -p "Confirma a instalação desses componentes? [s/N]: " CONFIRM
[[ "$CONFIRM" =~ ^[sS]([iI][mM])?$ ]] || { log "Instalação cancelada antes de alterar o sistema."; exit 0; }

log "Criando diretórios no caminho escolhido..."
sudo install -d -o "$USER" -g "$(id -gn)" -m 0755 "$BASE_DIR"
mkdir -p "$BASE_DIR/workspace" "$BASE_DIR/cache"

log "Atualizando índices APT..."
sudo apt-get update

if (( DO_PYTHON )); then
  log "Instalando Python 3, pip e venv..."
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
    python3 python3-pip python3-venv python3-dev python3-full \
    build-essential pkg-config libssl-dev libffi-dev
  PYTHON_BIN="$(command -v python3)"
  "$PYTHON_BIN" --version
  "$PYTHON_BIN" -m pip --version || true
  log "Nota: Ubuntu pode bloquear pip global por PEP 668. Use ambientes virtuais:"
  log "  python3 -m venv ${BASE_DIR}/workspace/.venv"
  log "  source ${BASE_DIR}/workspace/.venv/bin/activate"
fi

if (( DO_NODE )); then
  log "Preparando fnm e Node.js no caminho selecionado..."
  FNM_DIR="${BASE_DIR}/.fnm"
  mkdir -p "$FNM_DIR"
  export FNM_DIR
  if ! command -v fnm >/dev/null 2>&1; then
    curl -fsSL https://fnm.vercel.app/install | bash -s -- --skip-shell
  fi

  # O instalador fnm pode instalar em FNM_DIR; também contempla binário já instalado.
  if [[ -x "${FNM_DIR}/fnm" ]]; then
    FNM_BIN="${FNM_DIR}/fnm"
  elif command -v fnm >/dev/null 2>&1; then
    FNM_BIN="$(command -v fnm)"
  else
    FNM_BIN="$(find "$HOME/.local" "$HOME/.fnm" -type f -name fnm -perm -u+x 2>/dev/null | head -1 || true)"
  fi
  [[ -n "${FNM_BIN:-}" && -x "$FNM_BIN" ]] || die "Não foi possível localizar o executável fnm após a instalação."

  # Persistir o diretório fnm no perfil Bash do usuário.
  PROFILE_LINE1='export FNM_DIR="'"$FNM_DIR"'"'
  PROFILE_LINE2='eval "$('"$FNM_BIN"' env --use-on-cd --shell bash)"'
  touch "$HOME/.bashrc"
  grep -Fqx "$PROFILE_LINE1" "$HOME/.bashrc" || printf '\n%s\n' "$PROFILE_LINE1" >> "$HOME/.bashrc"
  grep -Fqx "$PROFILE_LINE2" "$HOME/.bashrc" || printf '%s\n' "$PROFILE_LINE2" >> "$HOME/.bashrc"

  export PATH="$(dirname "$FNM_BIN"):$PATH"
  eval "$("$FNM_BIN" env --shell bash)"
  "$FNM_BIN" install "$NODE_VERSION"
  "$FNM_BIN" default "$NODE_VERSION"
  eval "$("$FNM_BIN" env --use-on-cd --shell bash)"
  node --version
  npm --version

  CURRENT_NPM="$(npm --version)"
  if [[ "$CURRENT_NPM" != "$NPM_VERSION" ]]; then
    log "A versão npm instalada é ${CURRENT_NPM}; solicitada ${NPM_VERSION}. Tentando alinhar..."
    npm install --global "npm@${NPM_VERSION}"
  fi
  log "Node.js: $(node --version); npm: $(npm --version); fnm: $("$FNM_BIN" --version)"
fi

if (( DO_DOCKER )); then
  log "Instalando Docker Engine e Docker Compose plugin pelo repositório oficial..."
  sudo apt-get install -y ca-certificates curl
  sudo install -m 0755 -d /etc/apt/keyrings
  sudo rm -f /etc/apt/keyrings/docker.asc
  sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc
  CODENAME="${VERSION_CODENAME:-$(. /etc/os-release && echo "$VERSION_CODENAME")}"
  ARCH="$(dpkg --print-architecture)"
  printf 'Types: deb\nURIs: https://download.docker.com/linux/ubuntu\nSuites: %s\nComponents: stable\nArchitectures: %s\nSigned-By: /etc/apt/keyrings/docker.asc\n' "$CODENAME" "$ARCH" |
    sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null
  sudo apt-get update
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
    docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  sudo systemctl enable --now docker
  sudo usermod -aG docker "$USER"
  log "Docker instalado. Para usar sem sudo, encerre a sessão SSH e conecte novamente."
  docker --version || true
  sudo docker compose version
fi

if (( DO_POSTGRES )); then
  log "Instalando PostgreSQL..."
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y postgresql postgresql-contrib
  sudo systemctl enable --now postgresql
  sudo systemctl status postgresql --no-pager || true
  log "PostgreSQL instalado. A configuração padrão mantém o serviço local; não foi aberta porta pública."
fi

if (( DO_REDIS )); then
  log "Instalando Redis..."
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y redis-server
  sudo systemctl enable --now redis-server
  sudo systemctl status redis-server --no-pager || true
  log "Redis instalado. A configuração padrão mantém o serviço local; não foi aberta porta pública."
fi

log "================ VERIFICAÇÃO FINAL ================"
if (( DO_PYTHON )); then
  python3 --version
  python3 -m pip --version || true
  python3 -m venv --help >/dev/null && log "venv disponível."
fi
if (( DO_NODE )); then
  # Carregar fnm no shell atual para validar Node.
  export FNM_DIR="${BASE_DIR}/.fnm"
  if [[ -x "${FNM_DIR}/fnm" ]]; then FNM_BIN="${FNM_DIR}/fnm"; else FNM_BIN="$(command -v fnm || true)"; fi
  if [[ -n "${FNM_BIN:-}" ]]; then
    eval "$("$FNM_BIN" env --use-on-cd --shell bash)"
    node --version
    npm --version
  fi
fi
if (( DO_DOCKER )); then
  sudo systemctl is-active docker || true
  sudo docker version --format 'Docker Engine {{.Server.Version}}' || true
  sudo docker compose version || true
fi
if (( DO_POSTGRES )); then
  sudo systemctl is-active postgresql || true
  sudo -u postgres psql -tAc 'SELECT version();' || true
fi
if (( DO_REDIS )); then
  sudo systemctl is-active redis-server || true
  redis-cli ping || true
fi

echo
log "Instalação concluída."
log "Workspace: ${BASE_DIR}/workspace"
log "Log: ${LOG_FILE}"
log "Nenhuma porta pública foi aberta por este instalador."
log "Se Docker foi instalado, reconecte por SSH para aplicar o grupo docker."
