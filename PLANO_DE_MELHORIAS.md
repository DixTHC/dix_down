# Plano de melhorias do diix-create

Análise da versão atual. **Nenhum código foi alterado.**
Origem de cada item: **R** = reproduzido em uma cópia do projeto; **L** = visto na leitura; **V** = suspeita que precisa de teste no OpenCode ou no Windows.

## 1. Problemas encontrados

### Críticos: resultado errado sem aviso

| ID | Problema | Origem |
| --- | --- | --- |
| C1 | Teste que falha em subpasta ou módulo é ignorado e o resultado sai "OK" (Python, Node, TypeScript) | R |
| C2 | Em Java e PHP, um segundo arquivo de teste nunca roda; sai "OK" mesmo que ele falhe | R |
| C3 | `adicionar.py` com outra linguagem grava `node` no estado, mas mantém os comandos de Python, sem aviso; `MODELO.md` continua com o modelo antigo | R |
| C4 | Ao adotar código na raiz, uma pasta da arquitetura pode coincidir com a de docs ou logs e misturar o conteúdo | R |
| C5 | Pasta de código chamada `opencode.json`: a configuração de permissões deixa de ser criada, sem aviso | R |
| C6 | O comando `diix_create.md` diz "não escreva código", mas a skill permite o esqueleto | L |

### Altos: falhas e criação pela metade

| ID | Problema | Origem |
| --- | --- | --- |
| A1 | Pastas chamadas `README.md` ou `AGENTS.md` causam erro no meio da gravação e deixam arquivos parciais | R |
| A2 | `comandos.json` quebrado faz `adicionar.py` falhar depois de já ter criado pastas | R |
| A3 | Configuração malformada (lista no lugar de objeto, `entrevista` com textos) gera traceback | R |
| A4 | `executar.py`: JSON quebrado ou pasta inexistente geram traceback; comando em texto é listado letra por letra | R |
| A5 | `executar.py` trata qualquer argumento com `*` como padrão de arquivos | R |
| A6 | Código de saída 2 significa tanto "falta autorização" quanto "ação inválida" | R |
| A7 | Se o executor for encerrado por fora, o processo filho continua rodando | R |
| A8 | `estado.json` quebrado ou modelo de usuário incompleto geram traceback | R |
| A9 | Criar "diretório novo" com um nome que já tem arquivos mescla sem avisar | R |

### Médios: detecção, manutenção e instruções

| ID | Problema | Origem |
| --- | --- | --- |
| M1 | `.opencode/package.json` faz uma pasta vazia ser detectada como Node | R |
| M2 | Dentro de uma subpasta, o projeto já iniciado não é reconhecido | R |
| M3 | Reinstalar mantém arquivos obsoletos da skill | R |
| M4 | `.diix/executar.py` e `registrar.py` de projetos existentes nunca são atualizados | R |
| M5 | Modelos do próprio usuário interferem nos testes do repositório | R |
| M6 | A skill manda fazer "uma pergunta por mensagem", mas `nomes.md` e `modelos.md` pedem várias | L |
| M7 | Tecnologia ou linguagem pode ser perguntada duas vezes (`perguntas.md` e `modelos.md`) | L |
| M8 | `docs/README.md` não cita `regras/` e promete tarefas que não existem; `logs/README.md` não cita `execucoes.md` | L |
| M9 | Pasta nova: a permissão do OpenCode criada nela não vale na sessão aberta fora dela | V |
| M10 | O limite de tempo do terminal do OpenCode pode ser menor que os 300 s do executor | V |
| M11 | `python3` nas instruções pode não existir no Windows; acentos e encerramento de processos não testados lá | V |
| M12 | A skill depende de o modelo descobrir o caminho `SKILL_DIR` | V |

## 2. Redundâncias

| ID | Redundância | Ação |
| --- | --- | --- |
| R1 | Lista de ações repetida em `config.py`, `montar.py` e `executar.py` | Uma constante no pacote; `executar.py` mantém a sua por ser independente |
| R2 | `criar_estrutura.py` e `adicionar.py` repetem planejar, conferir e gravar | Um único aplicador |
| R3 | Dois blocos no `AGENTS.md`, com marcadores de nomes diferentes e escritos em dois lugares | Um bloco, com versão, e leitura compatível com os antigos |
| R4 | `ARQUITETURA.md` e `MODELO.md` tratam do mesmo assunto | Juntar em `ARQUITETURA.md` nos projetos novos |
| R5 | `package.json` define testes diferentes dos de `comandos.json` | Alinhar os dois |
| R6 | Árvores de exemplo em `modelos.md` repetem `arquiteturas.json` | Gerar pelo `modelos_disponiveis.py` |

Mantidas de propósito: o ajuste de UTF-8 nos scripts independentes e a regra de permissão repetida na skill e no `AGENTS.md`, que são lidos em momentos diferentes.

## 3. Plano de execução

Cada fase começa pelo teste que reproduz o problema e termina com todos os testes passando.

### Fase 0: validar no ambiente real (você)
- Rodar `/diix_create` em pasta vazia e em pasta com código, anotando versão do OpenCode e sistema.
- Confirma ou descarta M9 a M12.
- **Pronto quando:** houver o registro das duas execuções. As fases 1 a 3 não dependem disso.

### Fase 1: testes confiáveis (C1, C2, R5)
- Node e TypeScript: buscar testes em todas as subpastas, ignorando `node_modules`.
- Python: um executor pequeno no esqueleto que encontre todo `test_*.py`, ignorando ambientes virtuais.
- Java e PHP: executor que descubra e rode todos os testes.
- Falhar quando nenhum teste for executado.
- Go, Rust e C#: verificar o mesmo cenário; o C# exige uma máquina com .NET.
- **Pronto quando:** um teste que falha, colocado em subpasta, reprovar em cada linguagem.

### Fase 2: gravação segura (C3, C4, C5, A1, A2, A3, A8, A9, R1, R2)
- Fluxo único: ler tudo, validar, montar o plano, conferir, só então gravar.
- Conferir colisões entre os próprios arquivos planejados, sem diferenciar maiúsculas, e nomes reservados do Windows.
- Um validador para configuração, estado, comandos e catálogo, com mensagem clara.
- Troca de linguagem: recusar sem `--substituir-comandos`, mostrando antes e depois; atualizar a arquitetura documentada sem apagar texto do usuário.
- Opção `--novo` que recusa destino já ocupado.
- **Pronto quando:** cada entrada ruim terminar com mensagem em português, sem traceback e sem nenhum arquivo alterado.

### Fase 3: executor robusto (A4, A5, A6, A7)
- Validar `comandos.json` e a pasta antes de mostrar o plano.
- Expandir só argumentos marcados, por exemplo `{glob:src/**/*.java}`, mantendo leitura dos projetos antigos.
- Código próprio para "falta autorização" (10) e atualização de `execucao.md` e dos testes.
- Encerrar os processos filhos também quando o executor receber sinal de término.
- **Pronto quando:** os quatro cenários virarem testes e passarem.

### Fase 4: instruções e atualização (C6, M1 a M4, M6 a M8, R3, R4, R6)
- Alinhar comando e skill; definir "uma decisão por mensagem" e agrupar só os nomes.
- Perguntar a tecnologia uma única vez.
- Ignorar `.opencode` e `node_modules` na detecção; procurar projeto iniciado nas pastas acima.
- Gravar a versão no `estado.json` e criar `atualizar.py`, que mostra o que mudará e pede confirmação.
- Instaladores substituem a pasta da skill, sem tocar nos modelos do usuário.
- **Pronto quando:** um projeto criado pela versão atual for atualizado sem perder conteúdo.

### Fase 5: ambiente e qualidade (M5, M9 a M12)
- Isolar os testes com `DIIX_MODELOS` apontando para pasta vazia.
- Testar o `install.ps1` e os esqueletos no Windows e em .NET.
- Aplicar o que a fase 0 mostrar.
- Opcional: integração contínua em Windows e Linux, `.gitignore`, versão e licença.

## 4. O que não fazer agora

- Dividir em várias skills.
- Adotar bibliotecas externas de template ou validação.
- Criar um esqueleto diferente para cada combinação de linguagem e tipo antes de a base estar confiável.

## 5. Decisões suas

| Decisão | Recomendação |
| --- | --- |
| Um projeto pode ter várias linguagens (ex.: API em C# e web em TypeScript)? | Não nesta rodada; é uma funcionalidade nova, para depois da fase 4 |
| Qual sistema e versão do OpenCode priorizar? | Os que você usa no dia a dia |
