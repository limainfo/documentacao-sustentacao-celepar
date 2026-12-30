# Front-end: JavaScript, TypeScript, Angular e Vue

[Voltar](../SonarQubeConfiguracao.md)

## 1. Decidir o escopo

| Estrutura | Procedimento |
|---|---|
| Repositório front separado | Sonar próprio (ex.: sistema-front) |
| WAR que contém JS/CSS/JSP e Java | Analisar no Maven junto do back; [guia WildFly](01-java-maven.md) |
| Monorepo com app front independente | Definir chave e baseDir por aplicação ou análise única conforme acordo; não duplicar escopo |

Confira package.json, lockfile, tsconfig, scripts de testes e versões Node/npm suportadas pelo framework. O workshop usa Node 18+, mas requisitos do scanner npm, do analisador JS/TS e do IDE evoluem separadamente. Com analisadores recentes, há provisionamento automático de Node em arquiteturas suportadas; para runtime próprio, consulte a [matriz JS/TS/CSS](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/languages/javascript-typescript-css) (ex.: Node 22.11+ nas versões documentadas; IDE pode ter requisito diferente). Não atualize o Node do produto só para satisfazer scanner; se necessário, separe as etapas de testes e análise.

## 2. Preparação

```powershell
node --version
npm --version
npm run
npm ci
```

npm ci exige package-lock.json coerente. Se o projeto usa Yarn/pnpm, preserve gerenciador e lockfile. Instale versão do scanner aprovada pelo time, preferencialmente como devDependency versionada (alteração por PR/MR):

```powershell
npm install --save-dev --save-exact @sonar/scan@VERSION
```

Substitua VERSION antes da instalação. Alternativa de uso local indicada no workshop: `npm install -g @sonar/scan@VERSION`; comando `sonar`. Evite instalação global sem versão. Não introduza pacote em projeto sem aprovação.

## 3. Configuração persistente

Exemplo em sonar-project.properties na raiz (para testes ao lado do código):

```properties
sonar.projectKey=sistema-front
sonar.projectName=sistema-front
sonar.host.url=https://sonarcelepar.globalhitss.com.br
sonar.sources=src
sonar.tests=src
sonar.test.inclusions=**/*.spec.*,**/*.test.*
sonar.exclusions=**/*.spec.*,**/*.test.*,**/node_modules/**,**/dist/**,**/*.min.js
sonar.javascript.lcov.reportPaths=coverage/lcov.info
sonar.sourceEncoding=UTF-8
```

Veja [exemplo editável](../exemplos/sonar-project.properties). Não inclua SONAR_TOKEN no arquivo. Se testes estiverem em tests/ ou e2e/, declare raiz correspondente e ajuste inclusões. Não classifique o mesmo arquivo como produção e teste. Remova a configuração de LCOV enquanto não houver relatório e informe a limitação no Mantis.

## 4. Testes e LCOV

Use scripts já definidos no package.json, confirmando saída e critérios do framework:

| Ferramenta | Exemplo, adaptar ao script real |
|---|---|
| Jest | `npm test -- --coverage --watch=false` |
| Vitest | `npm run test -- --run --coverage` (provider e reporter LCOV configurados) |
| Angular CLI com Karma | `npx ng test --watch=false --code-coverage` (se versão/builder suportar) |

O relatório LCOV deve conter entradas SF: dos arquivos originais. Em Angular, pode estar em coverage/nome-do-app/lcov.info. Inspecione a saída, não adivinhe.

```powershell
Get-ChildItem coverage -Recurse -Filter lcov.info
```

Vitest: exemplo de bloco de config a mesclar com a configuração existente, se já usa coverage provider compatível:

```typescript
test: {
  coverage: {
    reporter: ['text', 'html', 'lcov'],
    reportsDirectory: './coverage'
  }
}
```

Não execute testes em modo watch na rotina de evidência. Testes falhos devem interromper a publicação oficial. Rode build/lint quando exigidos pelo fluxo real; Sonar não substitui ESLint, TypeScript compiler nem testes.

## 5. Executar scanner

Prepare branch limpa, URL e token conforme [guia principal](../SonarQubeConfiguracao.md). Se o scanner local estiver instalado como devDependency e o package expuser o binário sonar:

```powershell
npx --no-install sonar "-Dsonar.projectKey=sistema-front"
if ($LASTEXITCODE -ne 0) { throw 'Scanner falhou' }
```

Git Bash:

```bash
npx --no-install sonar "-Dsonar.projectKey=sistema-front"
```

Se instalado globalmente, use `sonar` em vez de npx. O scanner lê sonar-project.properties; confirme o comando da versão instalada. Sem arquivo persistente, passe os parâmetros de fontes, testes, exclusões, LCOV e host explicitamente conforme exemplo. Certifique-se de que SONAR_TOKEN é lido.

Após envio, procure `.scannerwork/report-task.txt` (localização pode variar por scanner/configuração). Confirme Code, cobertura e issues no painel.

## 6. Diagnóstico

- Angular/Vue: não analisar somente dist; use src original.
- JS não aparece: confira suporte Node, tsconfig, tamanho de arquivos e filtros; confira sensor JS/TS.
- Cobertura ausente: LCOV inexistente/arquivo errado, caminhos não resolvidos, teste não executado ou fonte excluída.
- Conteúdo duplicado: identifique bundles gerados/terceiros; exclua-os do escopo com evidência.
- Em monorepo, ajuste caminhos ao working directory real.

Referências: [Scanner npm](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/scanners/npm), [Cobertura JS/TS](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/test-coverage/javascript-typescript-test-coverage).
