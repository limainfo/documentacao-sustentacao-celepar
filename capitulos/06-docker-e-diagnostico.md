# Docker local e diagnóstico de problemas

[Voltar](../SonarQubeConfiguracao.md)

## 1. Quando utilizar SonarQube local

Teste de configurações, análise antes de integrar feature/bugfix, estudo e comparação preliminar. O resultado local não substitui o oficial: versões, regras, perfis e baseline podem divergir. Não copie bases corporativas nem dados pessoais para o ambiente local.

## 2. Docker Compose (opcional)

Exemplo com PostgreSQL, volumes persistentes e porta vinculada somente a localhost. Defina versões compatíveis e fixadas; a versão do servidor corporativo pode ser consultada por /api/server/version. Consulte os requisitos Docker e banco correspondentes à tag escolhida. Evite latest e desativação de bootstrap checks.

Crie uma pasta de laboratório fora do repo. Copie [compose.yaml](../exemplos/compose.yaml) e [.env.example](../exemplos/.env.example); copie .env.example para .env e preencha tags reais e senha local forte (não reutilize corporativa). Não versionar .env.

```powershell
docker compose config --quiet
docker compose up -d
docker compose ps
docker compose logs --tail=100 sonarqube
Invoke-RestMethod 'http://localhost:9000/api/system/status'
```

Aguarde status UP. Abra http://localhost:9000; em instalação nova, credencial administrativa padrão admin/admin deve ser trocada imediatamente. Crie projeto e token próprios do laboratório.

```powershell
$env:SONAR_HOST_URL = 'http://localhost:9000'
# Gere SONAR_TOKEN local pelo procedimento do guia principal.
```

Não reutilize token corporativo. Após o laboratório, restaure URL corporativa e seu token autorizado. `docker compose down` para interromper e preservar volumes. **Não** use down -v salvo intenção explícita de descartar banco, histórico e dados locais.

Se Elasticsearch falhar no bootstrap, confira vm.max_map_count, file descriptors e memória na documentação da tag do servidor; em WSL/Docker Desktop, os limites pertencem ao ambiente Linux subjacente. Não desative controles por padrão.

Para teste descartável, H2 embarcado pode ser suficiente; PostgreSQL é preferível para experimentos persistentes. O Compose é exemplo não executado neste ambiente e precisa validação local.

## 3. Maven, Nexus e certificados

O guia antigo sugeria remover globalmente o maven-default-http-blocker para Docker. **Não faça isso**: usar o Sonar em http://localhost:9000 não implica liberar repositórios Maven HTTP. São conexões distintas.

- Preferir Nexus/repositórios HTTPS aprovados; verificar settings.xml local e global conforme instruções corporativas.
- Para PKIX path building failed, identifique se a falha é Nexus ou Sonar. Solicite certificado/CA oficial, valide fingerprint com infraestrutura e configure truststore confiável do JDK efetivamente utilizado (scanner pode ter truststore próprio conforme versão).
- Não usar flags para ignorar certificado, não desabilitar validação TLS, não remover o bloqueador global.
- Se legado exigir um mirror HTTP específico, buscar migração para HTTPS ou exceção restrita e autorizada pela segurança, nunca liberação geral.
- Evite compartilhar settings.xml, effective-settings e logs de debug com dados sensíveis.

## 4. Solução de problemas

| Sintoma | Diagnóstico e ação |
|---|---|
| Endereço não abre | VPN/DNS; consulte versão; confirmar hosts com infraestrutura |
| Not authorized / 401/403 | Chave, token, escopo, prazo e permissão; revogue token exposto |
| UnsupportedClassVersionError | Confira mvn -v; descreva qual plugin falha; use dois JDKs |
| javax.jws, JAXB ou APIs removidas não existem | Compile com JDK legado aprovado; não introduza dependências por suposição |
| Unknown lifecycle phase .projectKey | Aspas PowerShell em cada -D; crase no fim sem espaço |
| No bytecode / provide compiled classes | Build antes de scanner; conferir outputDirectory/sonar.java.binaries |
| Sonar não analisa JS/TS | Node suportado ou provisionamento, tsconfig, fontes, logs e exclusões |
| Coverage 0% / relatório ausente | Testes de fato executados? agente? XML/LCOV atual e importado? |
| Could not find or load main class @{argLine} | Inicializar propriedade vazia e confirmar avaliação tardia do Surefire |
| Falha de teste por banco | Corrigir perfil/testes isolados; não desviar para produção ou criar datasource presumido |
| Testes Quarkus fora do relatório | Verificar @QuarkusTest, tags/filtros, classloader, arquivo .exec e versão da extensão |
| Quality Gate falhou com BUILD SUCCESS | Normal: build e gate são diferentes; consulte condições e registre |
| Painel mostra data antiga | Verifique ceTaskId e processamento; não usar relatório antigo |
| API não mostra autor | Confira chave, filtros, modo, histórico completo e metadata SCM |
| Outro dev sobrescreveu painel | Coordenar publicação e registrar commit; não repetir sem sincronizar branch |
| PowerShell bloqueia scripts | Usar scripts autorizados/assinados ou comandos manuais; alinhar com TI |
| Sonar local não inicia | Logs de DB/ES, versões, limites, memória e portas |

## 5. Recuperação de administrador local

Não execute SQL direto na tabela users, não copie hash/salt do guia antigo. Para perda de acesso, use o procedimento oficial de recuperação para a versão instalada, com backup e autorização, ou recrie um laboratório descartável se os dados forem dispensáveis. Em servidor corporativo, solicite suporte.

Referências: [Instalação Docker](https://docs.sonarsource.com/sonarqube-community-build/server-installation/from-docker-image/installation-overview), [Requisitos Linux/Elasticsearch](https://docs.sonarsource.com/sonarqube-community-build/server-installation/pre-installation/linux), [Maven settings](https://maven.apache.org/settings.html).
