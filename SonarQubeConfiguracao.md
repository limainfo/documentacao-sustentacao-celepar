# SonarQube — guia de configuração e análise de código

**Documentação de sustentação CELEPAR / HITSS**  
Revisão proposta: 30/12/2026 · Uso interno

Este guia consolida o passo a passo original de integração do GARH com o workshop **SonarQube manual e local (Etapa 1, v3.5)**. O objetivo é padronizar o trabalho cotidiano sem impor a mesma configuração a todos os sistemas.

> [!IMPORTANT]
> Análise local significa executar o scanner na máquina de desenvolvimento. O resultado oficial continua no servidor corporativo. Um SonarQube instalado via Docker é um ambiente separado de experimentação.

## Índice

- [1. Escolher o procedimento](#1-escolher-o-procedimento)
- [2. Preparar o ambiente](#2-preparar-o-ambiente)
- [3. Criar e configurar o projeto](#3-criar-e-configurar-o-projeto)
- [4. Executar uma análise](#4-executar-uma-análise)
- [5. Conferir e registrar a evidência](#5-conferir-e-registrar-a-evidência)
- [6. Padrões de equipe](#6-padrões-de-equipe)
- [7. Checklist operacional](#7-checklist-operacional)
- [8. Referências](#8-referências)

## 1. Escolher o procedimento

| Projeto | Identificação | Estratégia | Cobertura |
|---|---|---|---|
| Java 8/11 legado (JEE, Struts, JSP) | Maven e dependências antigas | Build com JDK original e scanner com JDK 21, se necessário | JaCoCo XML |
| Java Maven moderno / Spring Boot | JDK compatível com build e scanner | Uma execução de Maven, preferencialmente wrapper | JaCoCo XML |
| WildFly / WAR com Java e web no mesmo repositório | Estrutura Maven ou legada, JSP/JS/CSS | Maven, incluindo os diretórios reais do back e front | JaCoCo + LCOV, se existir |
| Quarkus 3 | BOM Quarkus, wrapper, JUnit | Maven com JDK compatível; atenção aos classloaders | JaCoCo + extensão Quarkus |
| Front-end independente (Angular, Vue, JS/TS) | package.json, lockfile | Scanner npm/CLI, chave própria | LCOV |
| Maven multimódulo | POM agregador, módulos | Analisar da raiz do reactor | Relatórios por módulo ou agregados |

Documentação complementar:

- [Java, JEE legado, Spring Boot, WildFly e multimódulo](capitulos/01-java-maven.md)
- [Testes e cobertura com JaCoCo e Quarkus](capitulos/02-cobertura-java.md)
- [Front-end JavaScript, TypeScript, Angular e Vue](capitulos/03-frontend.md)
- [SonarQube for IDE (antigo SonarLint)](capitulos/04-ide.md)
- [API, relatório de issues e automação](capitulos/05-api-e-automacao.md)
- [Docker local e solução de problemas](capitulos/06-docker-e-diagnostico.md)

### O que cada ferramenta faz

| Ferramenta | Papel |
|---|---|
| Maven / npm | Compila, prepara dependências e executa testes conforme o projeto |
| JaCoCo / LCOV | Mede o código efetivamente executado nos testes e gera relatório |
| SonarScanner | Analisa os arquivos, importa relatórios e envia resultados |
| Servidor SonarQube | Processa a análise, mantém histórico e aplica Quality Gate |
| SonarQube for IDE | Aponta problemas durante o desenvolvimento |
| Web API | Consulta processamento, métricas e issues; não substitui o scanner |

## 2. Preparar o ambiente

### 2.1 Acesso corporativo

Servidor informado nos materiais internos: <https://sonarcelepar.globalhitss.com.br>.

PowerShell:

```powershell
$env:SONAR_HOST_URL = 'https://sonarcelepar.globalhitss.com.br'
Invoke-RestMethod "$env:SONAR_HOST_URL/api/server/version"
```

Git Bash:

```bash
export SONAR_HOST_URL=https://sonarcelepar.globalhitss.com.br
curl -fsS "$SONAR_HOST_URL/api/server/version"
```

Se não resolver o endereço, confira VPN, DNS e conectividade. O workshop informa o mapeamento interno `10.230.43.180 sonarcelepar.globalhitss.com.br` para o arquivo Windows `C:\Windows\System32\drivers\etc\hosts`. Só adicione se a equipe de infraestrutura confirmar que ainda é necessário e vigente. Não desative TLS.

![Login corporativo](images/01-login-inicial.png)

Entre com as credenciais corporativas autorizadas.

### 2.2 Identificar o projeto e o runtime

```powershell
git status
git branch -a
java -version
mvn -v
Get-ChildItem -Force
```

Se existir `mvnw.cmd`, use `.\mvnw.cmd -v` no Windows; no Git Bash, `./mvnw -v`. O wrapper resolve a versão do Maven, não a do JDK. Consulte POM, parent, CI, versões de plugins, estrutura dos diretórios e testes já existentes. Não altere o ambiente de execução do WildFly para satisfazer o scanner.

O JDK 21 é a referência operacional para o scanner Maven. A versão mínima depende do scanner, servidor e provisionamento automático de JRE; Java 17 não deve ser presumido suficiente e Java 11 pode ser aceito por versões com provisionamento. O JDK de compilação é uma decisão distinta. Fixe a versão do scanner após validar com o servidor e o time (veja [Java Maven](capitulos/01-java-maven.md)).

## 3. Criar e configurar o projeto

### 3.1 Escolher a chave e a branch antes de criar

- Projeto existente: copie a chave de **Project Information > Project Key**.
- Projeto novo: prefira o nome do repositório, conforme workshop, se disponível e aprovado.
- Não renomeie nem crie duplicata de uma chave preexistente sem acordo.
- Exemplo histórico: GARH tem a chave `br.gov.pr.celepar:garh` no guia antigo; confirme a chave atual.
- A branch principal cadastrada no Sonar deve corresponder à branch de desenvolvimento usada pelo time: `develop`, `dev`, `development`, `desenvolvimento` ou `desenv`.

No Community Build corporativo descrito no workshop, há uma única branch analisável por projeto. O scanner lê a árvore de trabalho atual, e o nome cadastrado no painel **não garante** que o checkout seja daquela branch. Não envie feature, bugfix ou master à chave oficial de desenvolvimento. Uma nova análise altera o painel do projeto, mesmo se o código estiver desatualizado.

Se um projeto ainda não tem branch de desenvolvimento, alinhe com a equipe antes de criá-la no remoto ou alterar o fluxo. O workshop propõe uma branch dedicada à análise, atualizada com a branch de entrega e integrada por MR/PR; essa branch não deve ser usada para entregar tarefas não aprovadas em master/main. Validações individuais de feature/bugfix devem ficar no IDE ou em Sonar local/projeto isolado autorizado; não substituem a evidência corporativa.

### 3.2 Criar o projeto (uma vez)

1. **Projects > Create Project > Local project**.
2. Informe nome, chave e branch de desenvolvimento.
3. **Next**; em Clean as You Code, mantenha **Use the global setting**, salvo orientação diferente.
4. **Create project**.
5. Na aba **Analysis Method**, selecione **Locally**.

![Criar projeto local](images/02-criar-projeto-local.png)

![Configuração de código novo](images/05-escolher-baseline.png)

O conceito de New Code define quais alterações são tratadas como código novo. Não altere a baseline para eliminar artificialmente problemas. Em projeto legado é importante separar dívida anterior de novas regressões.

### 3.3 Gerar token de análise

Na tela de análise local, selecione **Generate a project token**, atribua nome identificável e prazo conforme política corporativa. O workshop usa um token de projeto (prefixo `sqp_`) sem expiração como exemplo; prefira prazo definido e rotação, quando permitido. Guarde em cofre aprovado.

O token é exibido uma vez. Não grave em POM, Markdown, scripts, código, histórico de comandos, logs, prints ou Mantis. Se vazar, revogue-o. Para o plugin IDE, use token pessoal de usuário, não o de projeto.

Configurar temporariamente sem digitar o valor numa linha de comando (PowerShell):

```powershell
$segredo = Read-Host 'Token de análise' -AsSecureString
$env:SONAR_TOKEN = (New-Object System.Net.NetworkCredential('', $segredo)).Password
Remove-Variable segredo
```

Git Bash:

```bash
read -rsp 'Token de análise: ' SONAR_TOKEN; echo
export SONAR_TOKEN
```

O scanner moderno lê `SONAR_TOKEN`. Para versões antigas, valide o suporte; não persista o valor no repositório. Variáveis de ambiente também são acessíveis a processos autorizados da sessão; limpe depois.

## 4. Executar uma análise

### 4.1 Antes de rodar

O trabalho deve estar commitado, integrado na branch prevista pelo time e sincronizado. Exemplo com develop:

```powershell
git switch develop
git pull --ff-only
git status
git log -1 --oneline
git rev-parse HEAD
```

Se houver mudanças pendentes, conflito, pull falhando ou checkout incorreto, pare e resolva conforme o fluxo Git do projeto. Não descarte mudanças para liberar o Sonar. Se precisar preservar uma branch de trabalho, crie outro clone/worktree autorizado.

### 4.2 Exemplo Maven padrão (um JDK)

Troque a chave pelo valor real. Execute na raiz do POM principal. Não use este comando de build com JDK 21 se o projeto precisar do JDK 8/11: siga o guia Java.

PowerShell (aspas nos argumentos com pontos, crase sem espaço no fim da linha):

```powershell
$chave = 'br.gov.pr.celepar:garh' # exemplo; confirme antes
$env:JAVA_HOME = 'C:\Program Files\Java\jdk-21'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
mvn -v
mvn clean verify sonar:sonar `
  "-Dsonar.projectKey=$chave" `
  "-Dsonar.host.url=$env:SONAR_HOST_URL"
if ($LASTEXITCODE -ne 0) { throw 'Análise/build falhou' }
```

Git Bash:

```bash
CHAVE='br.gov.pr.celepar:garh'
export JAVA_HOME='/c/Program Files/Java/jdk-21'
export PATH="$JAVA_HOME/bin:$PATH"
mvn -v
mvn clean verify sonar:sonar \
  "-Dsonar.projectKey=$CHAVE" \
  "-Dsonar.host.url=$SONAR_HOST_URL"
```

Use wrapper quando houver. `clean verify` compila, testa e permite gerar cobertura; `sonar:sonar` publica a análise. A cobertura deve ser configurada antes, conforme [JaCoCo](capitulos/02-cobertura-java.md). Se usar scanner npm, siga o [guia front-end](capitulos/03-frontend.md).

### 4.3 Resultado técnico

- `BUILD SUCCESS` indica que o processo Maven terminou sem falha, não que o Quality Gate passou.
- O servidor processa a análise de forma assíncrona. Aguarde a nova análise ou consulte `api/ce/task` pelo ID do scanner.
- A API e o painel devem corresponder ao commit registrado. Se houver concorrência, confirme que outra análise não substituiu a sua.
- Remova as variáveis sensíveis ao terminar: `Remove-Item Env:SONAR_TOKEN` (PowerShell) ou `unset SONAR_TOKEN` (Bash).

## 5. Conferir e registrar a evidência

1. Abra o link do scanner ou o projeto no Sonar.
2. Confirme chave, data/hora, branch exibida, Quality Gate e escopo New Code / Overall Code.
3. Confira testes e importação XML/LCOV no log. Cobertura ausente não é sinônimo de teste inexistente, e 0% não prova falha do scanner.
4. Examine **Issues**, **Security Hotspots**, **Measures**, **Code** e **Activity**.
5. Capture Overview após o processamento (sem token ou dados desnecessários).

![Exemplo histórico de resultado](images/14-resultado-analise.png)

### 5.1 Interpretar o painel

| Indicador | Como interpretar |
|---|---|
| Quality Gate | Resultado das condições configuradas pelo time; veja as condições que falharam |
| Reliability | Possíveis defeitos e estabilidade |
| Security | Vulnerabilidades detectadas pelas regras de segurança |
| Maintainability | Dívida técnica e dificuldade de manutenção |
| Security Hotspots | Pontos que exigem revisão humana de segurança; não são automaticamente vulnerabilidades |
| Coverage | Indicador calculado a partir das linhas/condições executadas; não mede qualidade dos testes por si só |
| Duplications | Repetição de blocos de código |
| New Code vs Overall | Qualidade das mudanças vs situação acumulada de todo o sistema |

No modo baseado em impactos do workshop: graves = Blocker/High; warnings = Medium/Low; Info separado. Em servidores no modo clássico, os nomes podem ser Blocker/Critical/Major/Minor/Info. Não misture classificações. Issues com impactos em múltiplas qualidades podem aparecer em várias facetas: não trate a soma das facetas como contagem única sem deduplicação. A prioridade considera também a criticidade funcional, exploração de segurança e escopo da alteração.

### 5.2 Anotação Mantis (modelo)

```text
[Sonar] Análise de código — <sistema>
Chave do projeto: <chave>
Branch: <branch de desenvolvimento>
Commit: <SHA>
Responsável pela execução: <nome>
Data/hora da análise: <dd/MM/aaaa HH:mm>
Quality Gate: <Passed | Failed | pendente>
Escopo: <New Code / Overall Code>
Graves (Blocker/High): <N ou não apurado>
Warnings (Medium/Low): <N ou não apurado>
Cobertura: <N% | não disponível>
Testes: <executados / falhas / erros / ignorados>
Relatórios importados: <JaCoCo XML / LCOV / não disponível>
Condições reprovadas e justificativas: <se houver>
Painel: <URL>
Evidência: print do Overview anexado.
```

Não declare cobertura, aprovação ou ausência de issues sem confirmação. Se for análise diagnóstica isolada, identifique-a como tal. Se o gate falhou, registre causas e plano; não mude regras para obter aprovação.

## 6. Padrões de equipe

| Decisão | Padrão proposto |
|---|---|
| Chave oficial | Uma por sistema/unidade de build acordada, sem duplicar histórico |
| Projeto individual | Opcional e autorizado; sufixo com iniciais para estudo, sem substituir evidência oficial |
| Token | Token de projeto por execução/pessoa autorizada quando possível; se compartilhado, somente cofre aprovado |
| Frequência | Início/fim da sprint, antes de entrega após integração e após correções, conforme workshop |
| IDE | Connected Mode, com token pessoal |
| Escopo | Versionar configuração não secreta; excluir somente arquivos gerados/terceiros comprovados |
| Testes | Manter framework e dependências existentes; testes falhos impedem evidência de aprovação |
| Histórico Git | Clone completo, commit limpo, e-mail corporativo correto |
| Correções | Resolver por regra/risco, com testes de regressão; não suprimir falsamente nem modificar legado fora do escopo |

Autor SCM não é necessariamente o responsável pelo defeito. O último commit na linha pode decorrer de formatação ou refatoração; o assignee pode ser reatribuído. My Issues filtra atribuição, não autoria. Não some issues de painéis individuais como se fossem sistemas diferentes.

## 7. Checklist operacional

- [ ] Chave e branch oficiais confirmadas.
- [ ] Credenciais protegidas e acesso ao servidor funcional.
- [ ] JDK, Maven/wrapper, Node (quando necessário) identificados.
- [ ] Código sincronizado, árvore limpa e SHA anotado.
- [ ] Build e testes conforme procedimento do tipo de projeto.
- [ ] XML/LCOV atualizados para a mesma revisão, se aplicável.
- [ ] Scanner concluído e processamento confirmado.
- [ ] Gate, issues, cobertura, escopo e data verificados.
- [ ] Evidência lançada no Mantis; token limpo da sessão.

## 8. Referências

Materiais internos fornecidos: **SonarQubeConfiguracao.md** (guia original GARH) e **Wokshop-SonarQube-local.pdf**, Etapa 1 v3.5, dezembro/2026. As telas reaproveitadas são históricas; os fluxos e nomes de menus podem variar. As regras contratuais e padrões internos devem ser confirmados com os responsáveis.

- [SonarScanner for Maven](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/scanners/sonarscanner-for-maven)
- [Provisionamento de JRE](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/scanners/scanner-environment/managing-jre-auto-provisioning)
- [Tokens](https://docs.sonarsource.com/sonarqube-community-build/user-guide/managing-tokens)
- [Web API](https://docs.sonarsource.com/sonarqube-community-build/extension-guide/web-api)
- [Cobertura Java](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/test-coverage/java-test-coverage)
- [Cobertura JS/TS](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/test-coverage/javascript-typescript-test-coverage)
- [JaCoCo no Quarkus](https://quarkus.io/guides/tests-with-coverage)

> Exemplos revisados documentalmente; ainda precisam ser validados nos repositórios reais e na versão do servidor corporativo. Não substituem as políticas CELEPAR/HITSS.
