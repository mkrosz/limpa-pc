# LimpezaPC-Admin.ps1
# Roda com permissão de administrador (o Windows pergunta antes) e limpa só os itens que a janela mandou.
param(
    [Parameter(Mandatory)] [string]$JobFile,
    [Parameter(Mandatory)] [string]$StatusFile,
    [Parameter(Mandatory)] [string]$ResultFile
)
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $Here 'LimpezaPC-Core.ps1')

$items = @(Get-Content -LiteralPath $JobFile -Raw -Encoding UTF8 | ConvertFrom-Json)
$out = New-Object System.Collections.Generic.List[object]
foreach ($it in $items) {
    try { Set-Content -LiteralPath $StatusFile -Value ("{0} · {1}" -f $it.CategoryTitle, $it.Name) -Encoding UTF8 } catch {}
    $r = Invoke-CleanItem -Kind $it.Kind -Path $it.Path -Name $it.Name
    $out.Add([pscustomobject]@{ CategoryTitle = $it.CategoryTitle; Freed = [long]$r.Freed; Trashed = [long]$r.Trashed
                                Failed = [int]$r.Failed; Error = $r.Error; Note = $r.Note })
}
ConvertTo-Json -InputObject @($out) -Depth 3 | Set-Content -LiteralPath $ResultFile -Encoding UTF8
