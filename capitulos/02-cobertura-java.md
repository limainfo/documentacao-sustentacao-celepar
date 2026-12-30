# Testes e cobertura Java: JaCoCo e Quarkus

[Voltar ao guia principal](../SonarQubeConfiguracao.md)

## 1. Entender a sequência

```mermaid
flowchart LR
  A[Compilar] --> B[Executar testes com agente JaCoCo]
  B --> C[Dados de execução .exec]
  C --> D[verify: converter para XML e HTML]
  D --> E[Scanner: importar XML]
  E --> F[SonarQube: calcular cobertura]
```

JaCoCo não escreve testes. SonarQube não executa testes e não lê o .exec diretamente para cobertura. A métrica de cobertura do Sonar combina linhas e condições, diferente da cobertura de instruções do HTML JaCoCo. Os números podem divergir legitimamente. Zero testes, cobertura 0% e relatório não importado são condições diferentes.

## 2. Java/JEE/Spring Boot: configuração básica

Primeiro verifique se o POM já tem JaCoCo, Surefire, Failsafe, JUnit e/ou cobertura. Reutilize o que existe. A versão 0.8.13 vem do workshop e é exemplo compatível com classfiles Java 8 e 21; valide a JVM e os bytecodes reais. Não duplique plugins nem altere o parent sem acordo.

Mescle estes blocos em properties e build/plugins:

```xml
<properties>
  <jacoco.version>0.8.13</jacoco.version>
  <argLine></argLine>
</properties>
```

```xml
<plugin>
  <groupId>org.jacoco</groupId>
  <artifactId>jacoco-maven-plugin</artifactId>
  <version>${jacoco.version}</version>
  <executions>
    <execution>
      <id>prepare-agent</id>
      <goals><goal>prepare-agent</goal></goals>
    </execution>
    <execution>
      <id>report</id>
      <phase>verify</phase>
      <goals><goal>report</goal></goals>
    </execution>
  </executions>
</plugin>
```

Se Surefire já usa argLine, preserve seus argumentos com avaliação tardia:

```xml
<configuration>
  <argLine>@{argLine} -Xmx512m</argLine>
</configuration>
```

O `-Xmx512m` é exemplo, não requisito; preserve opções existentes. Se o projeto usa outra property para o agente, adapte o nome. Evite `forkCount=0` quando depender do agente na JVM de testes. Se usar Failsafe/integração, configure instrumentação e relatórios próprios para as JVMs realmente executadas. Testes remotos no WildFly exigem instrumentação apropriada no servidor.

Em legado com JUnit 4, não migre só por causa do JaCoCo. Para JUnit 5, confirme suporte no Surefire e versão Java; use BOM/padrão do projeto. Dependências de testes devem ter escopo test.

## 3. Escrever testes úteis

Priorize regra de negócio, casos de erro, validação de limites e regressões. Nomes explícitos e AAA (Arrange, Act, Assert). Exemplo ilustrativo de JUnit 4 para legado, sem dependências extras além do JUnit:

```java
import org.junit.Test;
import static org.junit.Assert.assertTrue;
import static org.junit.Assert.assertFalse;

public class ValidadorCpfTest {
    @Test
    public void deveRejeitarValorAusente() {
        assertFalse(ValidadorCpf.isPreenchido(null));
    }

    @Test
    public void deveAceitarValorPreenchido() {
        assertTrue(ValidadorCpf.isPreenchido("12345678900"));
    }
}
```

O exemplo supõe método isPreenchido (não valida dígitos de CPF). Adapte à classe real. Em JUnit 5, exemplos parametrizados:

```java
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import static org.junit.jupiter.api.Assertions.assertEquals;

class StatusTest {
    @ParameterizedTest
    @ValueSource(strings = {"ativo", "ATIVO", "Ativo"})
    void deveReconhecerStatusAtivo(String valor) {
        assertEquals(Status.ATIVO, Status.deDescricao(valor));
    }
}
```

Classes reais devem existir; são exemplos didáticos. Para serviço, faça mock de DAO/gateway quando a regra é isolável. Para integração, escolha banco de teste ou container aprovado. Nunca use dados de produção. Teste de caracterização pode registrar comportamento atual do legado; não transforme um bug conhecido em requisito permanente.

## 4. Executar e verificar o JaCoCo

```powershell
mvn clean verify
if ($LASTEXITCODE -ne 0) { throw 'Build/testes falharam' }
Test-Path target/site/jacoco/jacoco.xml
Invoke-Item target/site/jacoco/index.html
```

Git Bash: `mvn clean verify && test -s target/site/jacoco/jacoco.xml`; no Windows abra o HTML pelo Explorer.

| Evidência | Significado |
|---|---|
| target/surefire-reports | Testes executados/falhas/erros |
| target/jacoco.exec | Dados de execução |
| target/site/jacoco/index.html | HTML por classe, linhas e branches |
| target/site/jacoco/jacoco.xml | Entrada para scanner |

Confira no log prepare-agent, Tests run, Failures, Errors, Skipped e report. O scanner costuma detectar target/site/jacoco/jacoco.xml automaticamente. Se necessário, declare explicitamente:

```powershell
mvn clean verify sonar:sonar `
  "-Dsonar.projectKey=$chave" `
  "-Dsonar.coverage.jacoco.xmlReportPaths=target/site/jacoco/jacoco.xml"
```

Para dois JDKs, execute verify com JDK original, depois scanner com o parâmetro XML. Nunca rode clean no intervalo.

> [!WARNING]
> O workshop menciona `-Dmaven.test.failure.ignore=true`. Use, se indispensável, só para diagnóstico local isolado; anote falhas e não trate o resultado como aprovação. Não use skipTests, maven.test.skip ou exclusão de testes para maquiar cobertura.

## 5. Quarkus 3

Identifique versão do BOM e JDK real (17 ou 21, conforme projeto e scanner). Para testes @QuarkusTest, a extensão quarkus-jacoco instrumenta classes carregadas pelo Quarkus; o agente Maven pode complementar JUnit puro. Evite dupla instrumentação. Consulte o [guia da versão Quarkus](https://quarkus.io/guides/tests-with-coverage).

### 5.1 Configuração de relatório unificado

Incorpore a dependência de teste no BOM existente:

```xml
<dependency>
  <groupId>io.quarkus</groupId>
  <artifactId>quarkus-jacoco</artifactId>
  <scope>test</scope>
</dependency>
```

Em properties, preserve argLine e a versão JaCoCo compatível com a extensão (0.8.13 do workshop como ponto de partida). Declare somente um plugin JaCoCo:

```xml
<plugin>
  <groupId>org.jacoco</groupId>
  <artifactId>jacoco-maven-plugin</artifactId>
  <version>${jacoco.version}</version>
  <executions>
    <execution>
      <id>prepare-agent</id>
      <goals><goal>prepare-agent</goal></goals>
      <configuration>
        <exclClassLoaders>*QuarkusClassLoader</exclClassLoaders>
        <destFile>${project.build.directory}/jacoco-quarkus.exec</destFile>
        <append>true</append>
      </configuration>
    </execution>
    <execution>
      <id>report</id>
      <phase>verify</phase>
      <goals><goal>report</goal></goals>
      <configuration>
        <dataFile>${project.build.directory}/jacoco-quarkus.exec</dataFile>
        <outputDirectory>${project.build.directory}/jacoco-report</outputDirectory>
      </configuration>
    </execution>
  </executions>
</plugin>
```

Em application.properties (ou configuração de teste específica, conforme versão):

```properties
quarkus.jacoco.data-file=target/jacoco-quarkus.exec
quarkus.jacoco.reuse-data-file=true
quarkus.jacoco.report-location=target/jacoco-report
```

Confira nos logs que a extensão usa o mesmo .exec e o XML final contém os testes esperados. Caminhos e lógica de geração da extensão variam conforme versão. Se houver conflito de geração, siga a configuração homologada do Quarkus e mantenha um único relatório final confirmado.

### 5.2 Banco de teste: não padronize H2 à força

O workshop exemplifica H2 com perfil %test. Isso requer extensão/driver H2 e compatibilidade com a persistência. H2 em modo PostgreSQL não replica toda a semântica de PostgreSQL.

Somente em projeto que já dispõe de H2 ou com aprovação para introduzi-lo:

```properties
%test.quarkus.datasource.db-kind=h2
%test.quarkus.datasource.jdbc.url=jdbc:h2:mem:db_principal_teste;MODE=PostgreSQL;DB_CLOSE_DELAY=-1
```

Se houver datasource nomeado, transações, SQL específico, migrations ou banco legado, valide o perfil real. Alternativas: PostgreSQL de testes isolado, Testcontainers/Dev Services autorizados, mock dos gateways para unitários. Nunca acrescente datasource presumido ou altere produção.

### 5.3 Executar

```powershell
.\mvnw.cmd clean verify
if ($LASTEXITCODE -ne 0) { throw 'Falha nos testes' }
Get-ChildItem target -Recurse -Filter jacoco.xml
.\mvnw.cmd sonar:sonar `
  "-Dsonar.projectKey=$chave" `
  "-Dsonar.coverage.jacoco.xmlReportPaths=target/jacoco-report/jacoco.xml"
```

Git Bash: use ./mvnw, barras / e continuação com barra invertida.

Se o projeto mantém relatórios separados, importe ambos os XML realmente presentes com lista separada por vírgula, por exemplo `target/site/jacoco/jacoco.xml,target/jacoco-report/jacoco.xml`. O Sonar combina dados relativos às mesmas linhas; não soma percentuais. O modo quarkus:dev não substitui execução verificável dos testes.

## 6. Multimódulo

Se cada módulo tem testes, use JaCoCo por módulo e detecção dos respectivos XML. Quando um módulo de integração testa classes de outro, considere módulo agregador com goal report-aggregate no verify e dependências dos módulos medidos. Configure caminho absoluto/relativo correto em cada análise conforme versão do scanner; exemplo usual:

```xml
<properties>
  <sonar.coverage.jacoco.xmlReportPaths>${maven.multiModuleProjectDirectory}/coverage-aggregate/target/site/jacoco-aggregate/jacoco.xml</sonar.coverage.jacoco.xmlReportPaths>
</properties>
```

Não copie arquivo .exec para módulos sem garantir que os classfiles são exatamente os mesmos. Verifique no log o importador JaCoCo de cada módulo.

## 7. Cobertura baixa: como agir

1. Confirme se os testes rodaram de fato; Surefire pode filtrar padrões e tags.
2. Confirme agente, arquivos .exec e XML atualizados, correspondência de módulos.
3. Confira Sensor JaCoCo XML Report Importer no scanner.
4. Separe regra de negócio de infraestrutura e escreva testes relevantes.
5. Exclua só artefatos gerados/terceiros ou itens formalmente justificados; excluir DTOs inteiros por padrão não é boa prática.

Referências: [JaCoCo Maven](https://www.jacoco.org/jacoco/trunk/doc/maven.html), [Surefire](https://maven.apache.org/surefire/maven-surefire-plugin/), [Sonar e cobertura Java](https://docs.sonarsource.com/sonarqube-community-build/analyzing-source-code/test-coverage/java-test-coverage).
