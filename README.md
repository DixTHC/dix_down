# DIIX Tools — VPS Linux Version

\<p align="center">   \<img src="[https://raw.githubusercontent.com/DixTHC/dix_down/refs/heads/main/banner.png](https://raw.githubusercontent.com/DixTHC/dix_down/refs/heads/main/banner.png)" width="100%" alt="DIIX Tools - VPS Linux Version"> \</p>

\<p align="center">   \<strong>Scripts Linux para configuração, instalação e automação de ambientes VPS.\</strong> \</p>

Repositório pessoal com ferramentas práticas para preparação de servidores Ubuntu, instalação de runtimes, configuração de serviços e automatização de tarefas comuns de infraestrutura.

## Recursos

- **Ubuntu Bootstrap:** preparação inicial, atualização, ferramentas administrativas, firewall, SWAP e diagnóstico do sistema.
- **Runtime Installer:** instalação interativa de Python, Node.js, Docker, PostgreSQL e Redis.
- **Armazenamento:** detecção de volumes NVMe e configuração de diretórios de trabalho.
- **Automação:** scripts reutilizáveis com registros de execução e verificações.

## Scripts

| Arquivo                    | Descrição                                    |
| -------------------------- | -------------------------------------------- |
| `aws-ubuntu-bootstrap.sh`  | Configuração inicial do Ubuntu / AWS EC2     |
| `dix-runtime-installer.sh` | Instalação interativa de runtimes e serviços |

## Utilização

```bash
git clone https://github.com/DixTHC/dix_down.git
cd dix_down

chmod +x *.sh
```

**1. Preparação inicial do servidor:**

```bash
sudo ./aws-ubuntu-bootstrap.sh
```

**2. Instalação dos componentes desejados:**

```bash
./dix-runtime-installer.sh
```

O instalador apresentará as opções disponíveis e solicitará confirmação antes de realizar as instalações.

## Tecnologias

\<p align="center">
&#x20; \<img src="[https://skillicons.dev/icons?i=linux,bash,python,nodejs,docker,postgres,redis,aws](https://skillicons.dev/icons?i=linux,bash,python,nodejs,docker,postgres,redis,aws)" alt="Tecnologias">
\</p>

## Observações

- Desenvolvido para ambientes Ubuntu.
- O instalador de runtimes deve ser executado como usuário normal, sem `sudo` no comando inicial.
- PostgreSQL e Redis permanecem com configuração local padrão.
- O UFW não substitui as regras de Security Groups da AWS.
- Revise as configurações antes de executar scripts em servidores de produção.

---

\<p align="center">
&#x20; \<strong>DIIX Tools\</strong>\<br>
&#x20; Linux • Automation • Infrastructure • DevOps
\</p>
