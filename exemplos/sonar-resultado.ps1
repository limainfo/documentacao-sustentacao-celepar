# Consulta o gate de UMA analise concluida; nao executa o scanner.
param(
    [Parameter(Mandatory=$true)][string]$Projeto,
    [string]$Relatorio = 'target/sonar/report-task.txt',
    [ValidateRange(1,3600)][int]$TimeoutSegundos = 300
)
$ErrorActionPreference = 'Stop'
if (-not $env:SONAR_HOST_URL) { throw 'Defina SONAR_HOST_URL.' }
$hostUrl = $env:SONAR_HOST_URL.TrimEnd('/')
$token = if ($env:SONAR_API_TOKEN) { $env:SONAR_API_TOKEN } else { $env:SONAR_TOKEN }
if (-not $token) { throw 'Defina SONAR_TOKEN ou SONAR_API_TOKEN.' }
$h = @{ Authorization = "Bearer $token" }
if (-not (Test-Path -LiteralPath $Relatorio -PathType Leaf)) { throw "Relatorio inexistente: $Relatorio" }
$props = @{}
Get-Content -LiteralPath $Relatorio | ForEach-Object {
    $i = $_.IndexOf('=')
    if ($i -gt 0) { $props[$_.Substring(0,$i)] = $_.Substring($i+1).Trim() }
}
if ($props['projectKey'] -cne $Projeto) { throw 'Chave incorreta no relatorio.' }
if (-not $props['serverUrl'] -or $props['serverUrl'].TrimEnd('/') -ne $hostUrl) { throw 'URL do relatorio difere de SONAR_HOST_URL.' }
if (-not $props['ceTaskId']) { throw 'ceTaskId ausente.' }
$limit = (Get-Date).AddSeconds($TimeoutSegundos)
$analysisId = $null
while ((Get-Date) -lt $limit) {
    $task = (Invoke-RestMethod -Method Get -Uri "$hostUrl/api/ce/task" -Headers $h -Body @{id=$props['ceTaskId']} -TimeoutSec 15).task
    if ($task.status -eq 'SUCCESS') {
        $analysisId = $task.analysisId
        break
    }
    if ($task.status -in 'FAILED','CANCELED') { throw "Processamento: $($task.status)" }
    if ($task.status -notin 'PENDING','IN_PROGRESS') { throw "Status desconhecido: $($task.status)" }
    Start-Sleep -Seconds 3
}
if (-not $analysisId) { throw 'Analise nao confirmada; aguarde e consulte novamente o mesmo relatorio.' }
$g = (Invoke-RestMethod -Method Get -Uri "$hostUrl/api/qualitygates/project_status" -Headers $h -Body @{analysisId=$analysisId} -TimeoutSec 15).projectStatus
if (-not $g.status) { throw 'API nao retornou o status do gate.' }
[pscustomobject]@{
    Projeto = $Projeto
    CeTaskId = $props['ceTaskId']
    AnalysisId = $analysisId
    ProcessadaEm = $task.executedAt
    QualityGate = $g.status
    Painel = $props['dashboardUrl']
}
$g.conditions | Where-Object status -eq 'ERROR' | Select-Object metricKey, actualValue, errorThreshold, comparator
if ($g.status -ne 'OK') { Write-Warning 'Gate nao aprovado ou indefinido. Confira condicoes no painel.' }
