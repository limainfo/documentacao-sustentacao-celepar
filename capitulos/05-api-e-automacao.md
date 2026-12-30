# Web API, relatório e evidências

[Voltar](../SonarQubeConfiguracao.md)

## 1. O que consultar

A API não dispara o scanner. O servidor pode continuar processando minutos após o terminal terminar. Consulte /web_api no próprio servidor para confirmar parâmetros e permissões (APIs V1/V2 e filtros evoluem).

| Endpoint | Parâmetro | Resultado |
|---|---|---|
| /api/server/version | — | Versão |
| /api/ce/task | id (ceTaskId) | PENDING, IN_PROGRESS, SUCCESS, FAILED, CANCELED |
| /api/qualitygates/project_status | analysisId | Gate da análise específica |
| /api/measures/component | component, metricKeys | Últimas medidas do projeto |
| /api/issues/search | components, resolved, facets, p, ps | Issues e filtros (compatibilidade depende da versão) |

O workshop utiliza token de projeto também nas consultas. Isso depende do endpoint e das permissões da versão instalada. Recomenda-se Bearer com token autorizado (para leitura, User Token com Browse quando necessário). Use token separado em SONAR_API_TOKEN se o token de análise não tiver permissão de consulta. Não use token de administrador. 401 = falha de autenticação; 403 = permissão insuficiente, não necessariamente token errado.

## 2. Consultas PowerShell

Com SONAR_HOST_URL e SONAR_TOKEN definidos conforme guia principal, ou SONAR_API_TOKEN para leitura:

```powershell
$chave = 'chave-real-do-projeto'
$apiToken = if ($env:SONAR_API_TOKEN) { $env:SONAR_API_TOKEN } else { $env:SONAR_TOKEN }
$h = @{ Authorization = "Bearer $apiToken" }
$hostUrl = $env:SONAR_HOST_URL.TrimEnd('/')
Invoke-RestMethod -Uri "$hostUrl/api/measures/component" -Headers $h -Method Get -Body @{
  component = $chave
  metricKeys = 'coverage,new_coverage,duplicated_lines_density'
}
```

A resposta pode não incluir uma métrica. Não converta ausência em zero. New Code pode não ter linhas mensuráveis.

### 2.1 Quality Gate da análise correta

`report-task.txt` é criado pelo scanner: Maven costuma gravar target/sonar/report-task.txt; CLI/npm .scannerwork/report-task.txt. Em vez de consultar somente projectKey, leia o ceTaskId e aguarde SUCCESS para obter analysisId. O script [sonar-resultado.ps1](../exemplos/sonar-resultado.ps1) executa esse fluxo, não lança scanner e serve a todos os tipos de projeto. Execute imediatamente após a análise; não reutilize report-task antigo.

```powershell
C:\ferramentas-sonar\sonar-resultado.ps1 -Projeto $chave -Relatorio 'target/sonar/report-task.txt'
```

Para frontend troque Relatorio por .scannerwork/report-task.txt. O script valida projeto, URL, status e limita tempo de espera. Ele consulta gate por analysisId sem fallback silencioso para resultado anterior. Medidas e issues são do estado atual do projeto; por isso não são apresentadas como se fossem histórico congelado daquela análise. Em uso compartilhado, confira a data e garanta que não houve nova publicação antes de completar a evidência. Guarde SHA antes de rodar scanner.

### 2.2 Issues por autor

```powershell
$q = @{
  components = $chave
  resolved = 'false'
  facets = 'impactSeverities'
  ps = 100
  p = 1
}
# Opcional: confirme suporte do filtro author em /web_api
# $q['author'] = 'email-do-commit@empresa'
$r = Invoke-RestMethod -Uri "$hostUrl/api/issues/search" -Headers $h -Method Get -Body $q
$r.paging
$r.facets | Where-Object property -eq 'impactSeverities' | ForEach-Object { $_.values }
$r.issues | Select-Object key, component, line, rule, message, impacts
```

My Issues e assignees são responsabilidade atribuída, não autoria SCM. O último autor de linha é apenas uma indicação; rebase/squash/formatação podem mudar atribuições. Use clone completo; se raso, `git fetch --unshallow` quando permitido. Verifique `git config user.email`.

Quando o servidor estiver em modo clássico, substitua facets/filtros por aqueles documentados nessa versão; não derive classificação MQR de campos inexistentes.

### 2.3 Paginação e contagem única

A API limita page size e quantidade total pesquisável. Percorra as páginas e reporte se houver truncamento; não trate primeira página como universo. O exemplo a seguir usa o modo MQR: soma **uma vez por issue**, pela maior severidade de impacto. Para modo clássico, adapte o campo e a classificação.

```powershell
$ord = @{ INFO=0; LOW=1; MEDIUM=2; HIGH=3; BLOCKER=4 }
$vistos = @{}
do {
  $r = Invoke-RestMethod -Uri "$hostUrl/api/issues/search" -Headers $h -Method Get -Body $q
  foreach ($i in $r.issues) {
    $sevs = @($i.impacts | ForEach-Object { $_.severity })
    if (-not $sevs -or @($sevs | Where-Object { -not $ord.ContainsKey($_) }).Count) {
      throw "Impacto ausente ou desconhecido no issue $($i.key); confira o modo do servidor."
    }
    $max = ($sevs | ForEach-Object { $ord[$_] } | Measure-Object -Maximum).Maximum
    $vistos[$i.key] = [pscustomobject]@{
      Gravidade = $max; Arquivo = $i.component; Linha = $i.line; Regra = $i.rule; Mensagem = $i.message
    }
  }
  $q.p++
} while ($r.issues.Count -gt 0 -and $vistos.Count -lt $r.paging.total)
$vistos.Values | Sort-Object Gravidade -Descending
"Únicos retornados: $($vistos.Count); total informado: $($r.paging.total)"
"Graves: $(@($vistos.Values | Where-Object Gravidade -ge 3).Count)"
"Warnings: $(@($vistos.Values | Where-Object { $_.Gravidade -in 1,2 }).Count)"
```

Se o limite de pesquisa for atingido ou o endpoint retornar erro, divida por componentes/escopo conforme API ou confira no painel. A lista pode mudar entre páginas se outro scanner publicar resultado. Não declare contagem integral se o total retornado não corresponder.

## 3. Git Bash: consultas equivalentes

```bash
CHAVE='chave-real-do-projeto'
API_TOKEN="${SONAR_API_TOKEN:-$SONAR_TOKEN}"
curl -fsSG -H "Authorization: Bearer $API_TOKEN" \
  "$SONAR_HOST_URL/api/issues/search" \
  --data-urlencode "components=$CHAVE" \
  --data-urlencode 'resolved=false' \
  --data-urlencode 'facets=impactSeverities' \
  --data-urlencode 'ps=100' \
  --data-urlencode 'p=1'

curl -fsSG -H "Authorization: Bearer $API_TOKEN" \
  "$SONAR_HOST_URL/api/measures/component" \
  --data-urlencode "component=$CHAVE" \
  --data-urlencode 'metricKeys=coverage,new_coverage'
unset API_TOKEN
```

Para gate, obtenha analysisId com curl no endpoint ce/task e consulte qualitygates/project_status com --data-urlencode "analysisId=...". Não use comandos com histórico contendo token literal e não ative xtrace/set -x.

## 4. Automatizar com segurança

O kit descrito no workshop inclui sonar-analisar e sonar-relatorio para Git Bash/PowerShell. Podem ser usados se disponíveis no material interno, após revisão; os scripts Maven genéricos não contemplam automaticamente Java 8 em duas etapas nem frontend npm. Este pacote entrega um exemplo de consulta pós-scanner em PowerShell, independente do build, e um guard de branch em ambos terminais.

Antes da análise, execute [guard PowerShell](../exemplos/sonar-preflight.ps1) ou [guard Bash](../exemplos/sonar-preflight.sh) na raiz. Eles não fazem checkout, merge, pull ou commit em seu nome; compare o remote antes de prosseguir. Não altere política de execução corporativa para contornar segurança.

Para CI futuro, alinhe com a equipe e use secrets protegidos, scanner com versão fixada, clone suficiente para SCM, relatórios publicados e gate da análise exata. Não publique features na chave oficial Community Build.

## 5. Encerramento

- Limpe SONAR_API_TOKEN e SONAR_TOKEN ao fim.
- Nunca salve respostas completas se contiverem dados de código/metadados sigilosos fora do canal autorizado.
- Evidência no Mantis: confira painel, data, SHA e resultado antes de anexar.

Referência: [Web API SonarQube](https://docs.sonarsource.com/sonarqube-community-build/extension-guide/web-api). A documentação do servidor em /web_api é a autoridade sobre endpoints instalados.
