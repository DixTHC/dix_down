#!/usr/bin/env bash
#
# AWS Ubuntu - Bootstrap inicial automatizado
# Uso: chmod +x aws-ubuntu-bootstrap.sh && sudo ./aws-ubuntu-bootstrap.sh
#
# O script:
# - valida Ubuntu e privilégios;
# - atualiza o sistema (upgrade + full-upgrade);
# - instala ferramentas administrativas e de desenvolvimento;
# - configura timezone America/Sao_Paulo;
# - configura atualizações automáticas de segurança;
# - configura UFW permitindo a porta SSH detectada antes de ativá-lo;
# - cria diretórios de trabalho;
# - cria swap somente em máquinas com pouca RAM e sem swap existente;
# - coleta diagnóstico final, incluindo GPU NVIDIA se houver.
#
# Não instala drivers NVIDIA/CUDA, Docker ou runtimes específicos.
# O UFW não substitui os Security Groups da AWS.

set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_NAME="$(basename "$0")"
LOG_FILE="/var/log/aws-ubuntu-bootstrap.log"
TIMEZONE="${TIMEZONE:-America/Sao_Paulo}"
SWAP_SIZE_GB="${SWAP_SIZE_GB:-4}"
ENABLE_UFW="${ENABLE_UFW:-1}"
CREATE_SWAP="${CREATE_SWAP:-1}"
PROJECT_DIRS=("${HOME:-/root}/projects" "${HOME:-/root}/apps" "${HOME:-/root}/data" "${HOME:-/root}/logs")

log() {
  printf '[%s] %s\n' "$(date '+%F %T')" "$*" | tee -a "$LOG_FILE"
}

die() {
  log "ERRO: $*"
  exit 1
}

on_error() {
  local code=$?
  log "Falha na linha ${BASH_LINENO[0]:-desconhecida}; código ${code}. Consulte ${LOG_FILE}"
  exit "$code"
}
trap on_error ERR

[[ "${EUID}" -eq 0 ]] || die "Execute com sudo: sudo bash ${SCRIPT_NAME}"

mkdir -p /var/log
touch "$LOG_FILE"
chmod 600 "$LOG_FILE"
exec > >(tee -a "$LOG_FILE") 2>&1

log "Iniciando configuração do Ubuntu AWS."

command -v apt-get >/dev/null 2>&1 || die "apt-get não encontrado."
[[ -r /etc/os-release ]] || die "Não foi possível identificar o sistema."
# shellcheck disable=SC1091
source /etc/os-release
[[ "${ID:-}" == "ubuntu" ]] || die "Este script foi desenvolvido para Ubuntu. Sistema detectado: ${PRETTY_NAME:-desconhecido}"

export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a

log "Sistema detectado: ${PRETTY_NAME:-Ubuntu}"
log "Atualizando índices e pacotes..."
apt-get update
apt-get upgrade -y
apt-get full-upgrade -y
apt-get autoremove -y
apt-get autoclean -y

log "Instalando ferramentas administrativas e de desenvolvimento..."
apt-get install -y \
  apt-transport-https \
  bash-completion \
  btop \
  build-essential \
  ca-certificates \
  curl \
  dnsutils \
  git \
  gnupg \
  htop \
  iftop \
  iotop \
  iproute2 \
  iputils-ping \
  jq \
  less \
  lsb-release \
  lsof \
  make \
  net-tools \
  ncdu \
  openssh-client \
  pkg-config \
  python3 \
  python3-dev \
  python3-full \
  python3-pip \
  python3-venv \
  rsync \
  screen \
  software-properties-common \
  sysstat \
  tar \
  tmux \
  traceroute \
  tree \
  ufw \
  unattended-upgrades \
  unzip \
  vim \
  wget \
  zip \
  zlib1g-dev \
  libbz2-dev \
  libffi-dev \
  liblzma-dev \
  libpq-dev \
  libreadline-dev \
  libsqlite3-dev \
  libssl-dev \
  xz-utils

log "Configurando fuso horário: ${TIMEZONE}"
timedatectl set-timezone "$TIMEZONE"
timedatectl set-ntp true || true

log "Gerando locale pt_BR.UTF-8 (sem alterar o locale padrão do sistema)..."
if ! command -v locale-gen >/dev/null 2>&1; then
  apt-get install -y locales
fi
locale-gen pt_BR.UTF-8 || true

log "Configurando atualizações automáticas..."
cat >/etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
systemctl enable unattended-upgrades
systemctl restart unattended-upgrades || true

log "Configurando coleta de estatísticas do sistema..."
systemctl enable --now sysstat 2>/dev/null || true

log "Configurando firewall UFW..."
if [[ "$ENABLE_UFW" == "1" ]]; then
  SSH_PORT="22"
  if command -v sshd >/dev/null 2>&1; then
    DETECTED_PORT="$(sshd -T 2>/dev/null | awk '$1=="port"{print $2; exit}')"
    [[ -n "${DETECTED_PORT:-}" ]] && SSH_PORT="$DETECTED_PORT"
  fi

  # Se houver SSH escutando em mais de uma porta, permita todas as portas detectadas.
  SSH_PORTS=()
  if command -v ss >/dev/null 2>&1; then
    while IFS= read -r port; do
      [[ "$port" =~ ^[0-9]+$ ]] && SSH_PORTS+=("$port")
    done < <(ss -H -ltnp 2>/dev/null | grep -E 'sshd|:22[[:space:]]' | sed -E 's/.*:([0-9]+)[[:space:]].*/\1/' | sort -nu || true)
  fi
  ((${#SSH_PORTS[@]})) || SSH_PORTS=("$SSH_PORT")

  for port in "${SSH_PORTS[@]}"; do
    ufw allow "${port}/tcp" comment 'SSH access'
  done

  ufw --force enable
  ufw status verbose
else
  log "UFW não foi ativado (ENABLE_UFW=${ENABLE_UFW})."
fi

log "Configurando swap somente se necessário..."
if [[ "$CREATE_SWAP" == "1" ]]; then
  TOTAL_RAM_KB="$(awk '/MemTotal/ {print $2}' /proc/meminfo)"
  TOTAL_RAM_GB=$(( (TOTAL_RAM_KB + 1048575) / 1048576 ))
  CURRENT_SWAP_KB="$(awk '/SwapTotal/ {print $2}' /proc/meminfo)"

  if (( CURRENT_SWAP_KB == 0 && TOTAL_RAM_GB <= 8 )); then
    if [[ ! -e /swapfile ]]; then
      ROOT_FREE_KB="$(df -Pk / | awk 'NR==2 {print $4}')"
      REQUESTED_KB=$((SWAP_SIZE_GB * 1024 * 1024))
      # Preserva pelo menos 2 GiB livres no filesystem raiz.
      MAX_SWAP_KB=$((ROOT_FREE_KB - 2 * 1024 * 1024))
      (( MAX_SWAP_KB > 0 )) || die "Espaço insuficiente para criar swap com segurança."
      (( REQUESTED_KB > MAX_SWAP_KB )) && REQUESTED_KB="$MAX_SWAP_KB"
      (( REQUESTED_KB >= 512 * 1024 )) || die "Menos de 512 MiB disponíveis para swap; criação cancelada."
      SWAP_MB=$((REQUESTED_KB / 1024))
      log "Criando swap de aproximadamente ${SWAP_MB} MiB..."
      fallocate -l "${SWAP_MB}M" /swapfile || dd if=/dev/zero of=/swapfile bs=1M count="$SWAP_MB" status=progress
      chmod 600 /swapfile
      mkswap /swapfile
    fi

    if ! grep -qE '^[[:space:]]*/swapfile[[:space:]]' /etc/fstab; then
      printf '/swapfile none swap sw 0 0\n' >> /etc/fstab
    fi
    swapon /swapfile 2>/dev/null || true
    cat >/etc/sysctl.d/99-aws-bootstrap-swappiness.conf <<'EOF'
vm.swappiness=10
EOF
    sysctl --system >/dev/null
  else
    log "Swap não criada: já existe swap ou RAM acima de 8 GiB."
  fi
fi

log "Criando diretórios de trabalho para o usuário que invocou sudo..."
TARGET_USER="${SUDO_USER:-ubuntu}"
if ! id "$TARGET_USER" >/dev/null 2>&1; then
  TARGET_USER="ubuntu"
fi
if id "$TARGET_USER" >/dev/null 2>&1; then
  TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
  for dir in projects apps data logs; do
    install -d -o "$TARGET_USER" -g "$TARGET_USER" -m 0750 "${TARGET_HOME}/${dir}"
  done
else
  log "Usuário ubuntu não encontrado; diretórios de usuário não foram criados."
fi

log "Verificando se há reinicialização pendente..."
if [[ -f /var/run/reboot-required ]]; then
  log "REINICIALIZAÇÃO NECESSÁRIA."
  if [[ -f /var/run/reboot-required.pkgs ]]; then
    cat /var/run/reboot-required.pkgs
  fi
else
  log "Nenhuma reinicialização sinalizada pelo sistema."
fi

log "================ DIAGNÓSTICO FINAL ================"
printf '\n===== SISTEMA =====\n'
lsb_release -a 2>/dev/null || cat /etc/os-release
uname -a
hostnamectl 2>/dev/null || true

printf '\n===== CPU =====\n'
lscpu | grep -E 'Architecture|CPU\(s\)|Model name|Thread|Socket' || true

printf '\n===== MEMÓRIA / SWAP =====\n'
free -h
swapon --show || true

printf '\n===== ARMAZENAMENTO =====\n'
lsblk
df -h

printf '\n===== REDE =====\n'
ip -br addr
ss -tulpn | head -40 || true

printf '\n===== GPU NVIDIA =====\n'
if command -v nvidia-smi >/dev/null 2>&1; then
  nvidia-smi || true
else
  if command -v lspci >/dev/null 2>&1; then
    lspci | grep -i nvidia || log "GPU NVIDIA não detectada pelo lspci."
  fi
  log "nvidia-smi não está instalado/disponível. Nenhum driver foi instalado."
fi

printf '\n===== SERVIÇOS COM FALHA =====\n'
systemctl --failed --no-pager || true

printf '\n===== FIREWALL =====\n'
ufw status verbose || true

printf '\n===== VERSÕES =====\n'
python3 --version || true
git --version || true
curl --version | head -1 || true

log "Configuração inicial concluída. Log completo: ${LOG_FILE}"
log "IMPORTANTE: confira os Security Groups da AWS. O UFW não altera regras da AWS."
if [[ -f /var/run/reboot-required ]]; then
  log "Reinicie quando for conveniente: sudo reboot"
fi
