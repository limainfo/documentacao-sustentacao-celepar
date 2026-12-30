# Java com Maven: moderno, legado, WildFly e multimódulo

[Voltar ao guia principal](../SonarQubeConfiguracao.md)

## 1. Diagnóstico e decisão

| Situação | Escolha |
|---|---|
| Build com JDK 21 compatível | Uma execução: clean verify + scanner |
| Build só funciona com Java 8/11 | Duas etapas, sem mudar o POM |
| Time quer compilar Java 8 usando Maven em JDK moderno | Toolchains, após validar compatibilidade dos plugins |
| Estrutura de código não convencional | Identificar POM efetivo e informar escopo real |
| Projeto multimódulo | Build de todo reactor; scanner na raiz |

```powershell
mvn -v
mvn help:effective-pom "-Doutput=target/effective-pom.xml"
git ls-files '*.java' '*.jsp' '*.js' '*.ts' 'pom.xml' | Select-Object -First 40
```

Consulte também configurações de build do projeto, `maven.compiler.source`, `target`, `release`, parent e plugins. Evite compartilhar POM efetivo e settings com possíveis credenciais. O JDK da IDE, do Maven, do compilador, do aplicativo e do scanner podem ser distintos.

### Fixar versão do scanner

Em conjunto com a equipe, registre uma versão homologada do scanner, evitando depender de resolução variável de prefixo. Exemplo de forma (substitua VERSION pela versão aprovada e testada):

```powershell
$scanner = 'org.sonarsource.scanner.maven:sonar-maven-plugin:VERSION:sonar'
mvn clean verify $scanner "-Dsonar.projectKey=$chave"
```

O Scanner Maven moderno pode provisionar JRE própria. Se a análise do Java usa um JDK diferente do projeto, informe `sonar.java.jdkHome` com o caminho do JDK do projeto, quando requerido para resolução da API padrão. Esse parâmetro não muda o compilador nem o runtime do Maven.

## 2. Java legado (JEE, Struts 1, Java 8/11)

### 2.1 Recomendado: dois JDKs, duas etapas

Para sistemas como PPJ-e/Flagrantes, avalie primeiro esta alternativa, pois evita introduzir dependências ou plugins só para viabilizar a análise. Mantenha o JDK do servidor da aplicação e do build existentes. Não presume novos datasources.

PowerShell, para um projeto de módulo único (ajuste os caminhos e a chave):

```powershell
$jdkProjeto = 'C:\Program Files\Java\jdk1.8.0_XXX'
$jdkScanner = 'C:\Program Files\Java\jdk-21'
$pathOriginal = $env:Path
$javaOriginal = $env:JAVA_HOME
$chave = 'chave-real-do-projeto'
try {
  $env:JAVA_HOME = $jdkProjeto
  $env:Path = "$jdkProjeto\bin;$pathOriginal"
  mvn -v
  mvn clean verify
  if ($LASTEXITCODE -ne 0) { throw 'Build/testes falharam; não publique evidência.' }

  $env:JAVA_HOME = $jdkScanner
  $env:Path = "$jdkScanner\bin;$pathOriginal"
  mvn -v
  mvn sonar:sonar `
    "-Dsonar.projectKey=$chave" `
    "-Dsonar.host.url=$env:SONAR_HOST_URL" `
    "-Dsonar.java.jdkHome=$jdkProjeto"
  if ($LASTEXITCODE -ne 0) { throw 'Scanner falhou.' }
} finally {
  $env:JAVA_HOME = $javaOriginal
  $env:Path = $pathOriginal
}
```

Git Bash:

```bash
(
  set -e
  JDK_PROJETO='/c/Program Files/Java/jdk1.8.0_XXX'
  JDK_SCANNER='/c/Program Files/Java/jdk-21'
  PATH_ORIGINAL="$PATH"
  CHAVE='chave-real-do-projeto'
  export JAVA_HOME="$JDK_PROJETO" PATH="$JDK_PROJETO/bin:$PATH_ORIGINAL"
  mvn -v
  mvn clean verify
  export JAVA_HOME="$JDK_SCANNER" PATH="$JDK_SCANNER/bin:$PATH_ORIGINAL"
  mvn -v
  mvn sonar:sonar \
    "-Dsonar.projectKey=$CHAVE" \
    "-Dsonar.host.url=$SONAR_HOST_URL" \
    "-Dsonar.java.jdkHome=$JDK_PROJETO"
)
```

O segundo comando não executa clean nem verify. Use o mesmo diretório e commit: classes compiladas e relatório JaCoCo da primeira execução são necessários. Para multimódulo, veja seção 5 e substitua verify por install quando a análise ocorrer separadamente, para resolução dos artefatos do reactor. Use wrapper se compatível com ambos os JDKs; valide com `-v`.

### 2.2 Alternativa: Maven Toolchains

Aplicável se houver acordo para alterar o POM e se os plugins respeitarem toolchains. Não resolve automaticamente plugins legados que carregam classes no próprio Maven; não force mudança de versão do Java do produto. Teste todo o ciclo, inclusive Surefire/Failsafe, plugins de geração e empacotamento.

Exemplo em `%USERPROFILE%\.m2\toolchains.xml` (arquivo local, não versionar caminho de máquina):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<toolchains>
  <toolchain>
    <type>jdk</type>
    <provides><version>1.8</version></provides>
    <configuration>
      <jdkHome>C:\Program Files\Java\jdk1.8.0_XXX</jdkHome>
    </configuration>
  </toolchain>
</toolchains>
```

Incorporar em `build/plugins` no POM, preservando plugins existentes:

```xml
<plugin>
  <groupId>org.apache.maven.plugins</groupId>
  <artifactId>maven-toolchains-plugin</artifactId>
  <version>3.1.0</version>
  <executions>
    <execution><goals><goal>toolchain</goal></goals></execution>
  </executions>
  <configuration>
    <toolchains><jdk><version>1.8</version></jdk></toolchains>
  </configuration>
</plugin>
```

Com Maven em JDK 21, execute clean verify sonar:sonar. Confirme nos logs o toolchain escolhido e qual JVM rodou os testes. Se não funcionar sem atualizar componentes do legado, retorne ao procedimento de duas etapas. A versão 3.1.0 vem do guia original; valide antes de adotar.

## 3. Java moderno e Spring Boot

Use o wrapper e JDK compatíveis com a versão do parent/BOM Spring Boot. Não atualize Spring apenas para rodar o Sonar. Se o build e scanner são compatíveis, use o procedimento padrão:

```powershell
.\mvnw.cmd clean verify sonar:sonar "-Dsonar.projectKey=$chave"
```

Git Bash: `./mvnw clean verify sonar:sonar "-Dsonar.projectKey=$CHAVE"`.

- Testes unitários JUnit/Mockito e integração conforme a arquitetura.
- Use as dependências de teste já presentes no BOM. Configure [JaCoCo](02-cobertura-java.md).
- Se testes necessitam banco, use ambiente de teste isolado autorizado e perfis. Não aponte para produção.
- Não adote `@SpringBootTest` indiscriminadamente em testes de lógica pura.

![Exemplo de estrutura Maven do GARH](../images/04-estrutura-pastas-projeto.png)

## 4. WildFly / WAR: Java e front no mesmo projeto

O WildFly não precisa estar iniciado para a análise estática e testes unitários isolados. Integrações/Arquillian podem exigir servidor e agente específico.

### Estrutura Maven convencional

```text
pom.xml
src/main/java/
src/main/webapp/     # JSP/JSF, JS, CSS, HTML
src/test/java/
frontend/src/        # opcional
target/classes/
```

```powershell
mvn clean verify sonar:sonar `
  "-Dsonar.projectKey=$chave" `
  "-Dsonar.sources=src/main/java,src/main/webapp" `
  "-Dsonar.exclusions=**/node_modules/**,**/dist/**,**/*.min.js"
```

Se existir frontend/src, adicione-o somente se objeto da mesma análise. Classifique os seus arquivos de teste separadamente para que não sejam tratados como produção (veja guia front-end). Se precisar de dois JDKs, passe os mesmos argumentos ao segundo comando, sem recompilar.

### Estrutura legada não padronizada

Exemplo ilustrativo inspirado na estrutura do PPJ-e, **não configuração homologada**:

```text
context/WEB-INF/src/   # código Java
context/               # webapp; verificar pastas reais de JSP/JS/CSS
target/                # saída Maven; conferir no POM
```

Antes de configurar, examine `build/sourceDirectory`, `testSourceDirectory`, `outputDirectory`, configuração do WAR e Git. Use raízes não sobrepostas, ou uma raiz comum controlada, com inclusões/exclusões coerentes. Não inclua as classes duas vezes, não indique pastas que não existem, nem exclua WEB-INF indiscriminadamente. Exemplo apenas quando context contém todo o código-fonte e a saída compilada confirmada fica em target/classes:

```powershell
mvn sonar:sonar `
  "-Dsonar.projectKey=$chave" `
  "-Dsonar.sources=context" `
  "-Dsonar.java.binaries=target/classes" `
  "-Dsonar.exclusions=**/WEB-INF/lib/**,**/WEB-INF/classes/**,**/node_modules/**,**/dist/**,**/*.min.js"
```

Execute após build. Ajuste `sonar.tests` e exclusões de testes se eles estiverem dentro de context; use caminhos confirmados. Se a saída não for target/classes, use a real. A análise Java requer bytecode para projetos com múltiplos arquivos; não contorne removendo Java do escopo. O Maven normalmente detecta binários e dependências; use override apenas quando necessário.

Confira aba Code e sensores no log: arquivos Java, JS/TS/HTML/CSS conforme suporte da versão e regras. JSP/JSF podem ter suporte parcial; não prometa análise integral de script embutido. Se frontend tem LCOV, acrescente `-Dsonar.javascript.lcov.reportPaths=frontend/coverage/lcov.info` após confirmar o arquivo. Sem LCOV, o front pode contribuir com linhas não cobertas na métrica global.

## 5. Maven multimódulo

- Execute do POM agregador. Se scanner estiver no mesmo comando, `mvn clean verify sonar:sonar` normalmente mantém contexto de reactor.
- Se precisar separar build e análise, execute `mvn clean install` no JDK do projeto, então scanner na raiz com JDK compatível.
- Evite `sonar.sources=src/main/java` global, pois pode perder módulos.
- Configure JaCoCo por módulo, ou módulo agregador de relatórios com dependências dos módulos medidos. Veja [cobertura](02-cobertura-java.md).
- Verifique no painel se todos os módulos e arquivos esperados aparecem.

## 6. Aceite

- [ ] Nenhuma alteração desnecessária ao build ou runtime do legado.
- [ ] Build concluído no JDK correto; scanner compatível.
- [ ] Escopo, classes compiladas, testes e relatório correspondem ao mesmo SHA.
- [ ] Arquivos do back e front presentes quando aplicável.

Referências: [Scanner Maven](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/scanners/sonarscanner-for-maven), [Maven Toolchains](https://maven.apache.org/guides/mini/guide-using-toolchains.html).
