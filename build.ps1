# build.ps1
# Gera os arquivos para publicar (por exemplo, numa Release do GitHub):
#   dist\LimpaPC.exe  -> um arquivo só, com o app dentro
#   dist\LimpaPC.zip  -> os scripts, para quem prefere rodar sem .exe (instalar.ps1)
# Uso: botão direito -> Executar com PowerShell, ou: powershell -ExecutionPolicy Bypass -File build.ps1
$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Dist = Join-Path $Here 'dist'
[void][IO.Directory]::CreateDirectory($Dist)

# ícone (gera se ainda não existir)
$ico = Join-Path $Here 'assets\icone.ico'
if (-not (Test-Path -LiteralPath $ico)) { & (Join-Path $Here 'instalar.ps1') -SemAtalhos }

$appFiles = @('LimpezaPC.ps1', 'LimpezaPC-Core.ps1', 'LimpezaPC-Admin.ps1', 'LimpezaPC-Wpd.cs', 'assets\icone.png', 'assets\icone.ico')

# ---------- LimpaPC.exe ----------
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
$exe = Join-Path $Dist 'LimpaPC.exe'
$cscArgs = @('/nologo', '/codepage:65001', '/target:winexe', '/optimize+', "/out:$exe", "/win32icon:$ico",
             '/reference:System.Windows.Forms.dll')
foreach ($f in $appFiles) {
    $res = 'app/' + $f.Replace('\', '/')
    $cscArgs += "/resource:$(Join-Path $Here $f),$res"
}
$cscArgs += (Join-Path $Here 'launcher\LimpaPC.cs')
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw 'Falha ao compilar o LimpaPC.exe' }
"Gerado: $exe ($([math]::Round((Get-Item $exe).Length / 1KB)) KB)"

# ---------- LimpaPC.zip ----------
$zip = Join-Path $Dist 'LimpaPC.zip'
$stage = Join-Path $Dist 'LimpaPC'
if (Test-Path -LiteralPath $stage) { [IO.Directory]::Delete($stage, $true) }
[void][IO.Directory]::CreateDirectory((Join-Path $stage 'assets'))
foreach ($f in $appFiles + @('instalar.ps1', 'README.md')) { Copy-Item -LiteralPath (Join-Path $Here $f) -Destination (Join-Path $stage $f) }
if (Test-Path -LiteralPath $zip) { [IO.File]::Delete($zip) }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip, 'Optimal', $true)
[IO.Directory]::Delete($stage, $true)
"Gerado: $zip"
