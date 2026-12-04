# DIIX Tools — VPS Linux Version

<p align="center">
  <img src="https://raw.githubusercontent.com/DixTHC/dix_down/refs/heads/main/banner.png" width="100%" alt="DIIX Tools - VPS Linux Version">
</p>

<p align="center">
  **Scripts Linux para configuração, instalação e automação de ambientes VPS.**
</p>

Repositório pessoal com ferramentas práticas para preparação de servidores Ubuntu, instalação de runtimes, configuração de serviços e automatização de tarefas comuns de infraestrutura.

## Recursos

- **Ubuntu Bootstrap:** preparação inicial, atualização, ferramentas administrativas, firewall, SWAP e diagnóstico do sistema.
- **Runtime Installer:** instalação interativa de Python, Node.js, Docker, PostgreSQL e Redis.
- **Armazenamento:** detecção de volumes NVMe e configuração de diretórios de trabalho.
- **Automação:** scripts reutilizáveis com registros de execução e verificações.

## Scripts

| Arquivo | Descrição |
|---|---|
| `aws-ubuntu-bootstrap.sh` | Configuração inicial do Ubuntu / AWS EC2 |
| `dix-runtime-installer.sh` | Instalação interativa de runtimes e serviços |

## Utilização

```bash
git clone https://github.com/DixTHC/dix_down.git
cd dix_down
chmod +x *.sh
```

**Preparação inicial:**

```bash
sudo ./aws-ubuntu-bootstrap.sh
```

**Instalação de runtimes:**

```bash
./dix-runtime-installer.sh
```

## Tecnologias

<p align="center">
  <img src="https://skillicons.dev/icons?i=linux,bash,python,nodejs,docker,postgres,redis,aws" alt="Tecnologias">
</p>

## Observações

- Desenvolvido para ambientes Ubuntu.
- Execute o instalador de runtimes como usuário normal.
- PostgreSQL e Redis utilizam configuração local padrão.
- Revise as configurações antes de executar em produção.

---

<p align="center">
  **DIIX Tools**<br>
  Linux • Automation • Infrastructure • DevOps
</p>
