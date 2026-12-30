# Execute na raiz do repositorio antes do scanner oficial.
param([string[]]$Branches = @('develop','dev','development','desenvolvimento','desenv'))
$ErrorActionPreference = 'Stop'
$branch = git branch --show-current
if ($LASTEXITCODE -ne 0 -or $branch -notin $Branches) {
    throw "Branch nao autorizada: '$branch'. Confirme o fluxo do projeto."
}
$pendencias = git status --porcelain --untracked-files=all
if ($LASTEXITCODE -ne 0 -or $pendencias) { throw 'Arvore suja ou Git falhou. Resolva antes da analise.' }
$sha = git rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'Nao foi possivel identificar o commit.' }
$upstream = git rev-parse '@{u}' 2>$null
if ($LASTEXITCODE -ne 0) { throw 'Branch sem upstream. Confirme com a equipe.' }
if ($sha -ne $upstream) { throw 'HEAD difere do upstream local. Atualize conforme o fluxo.' }
Write-Host "Branch: $branch | Commit: $sha"
Write-Host 'OK local. Confirme que git fetch/pull foi realizado e o remoto nao mudou.'
