# instalar.ps1 - prepara o Limpa PC como aplicativo:
#  1. gera o ícone (assets\icone.png e assets\icone.ico)
#  2. cria o atalho que abre o app sem janela de console
#     (na Área de Trabalho; o do Menu Iniciar o app cria ao abrir)
# Pode rodar de novo quando quiser (ex.: se mover a pasta).
param([switch]$SemAtalhos)

$Here   = Split-Path -Parent $MyInvocation.MyCommand.Path
$Assets = Join-Path $Here 'assets'
[void][IO.Directory]::CreateDirectory($Assets)
Add-Type -AssemblyName PresentationCore, WindowsBase

# ---------- 1. Ícone ----------
function New-IconPng([int]$Size) {
    $dv = New-Object Windows.Media.DrawingVisual
    $dc = $dv.RenderOpen()
    $s = $Size / 256.0
    $dc.PushTransform((New-Object Windows.Media.ScaleTransform $s, $s))
    $ink = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(0x16, 0x16, 0x1D))
    $dc.DrawRoundedRectangle($ink, $null, (New-Object Windows.Rect 0, 0, 256, 256), 58, 58)
    $pen = New-Object Windows.Media.Pen ([Windows.Media.Brushes]::White), 15
    $pen.StartLineCap = 'Round'; $pen.EndLineCap = 'Round'; $pen.LineJoin = 'Round'
    foreach ($d in 'M66,82 L190,82',
                   'M106,82 L106,64 Q106,56 114,56 L142,56 Q150,56 150,64 L150,82',
                   'M80,100 L90,194 Q91,204 101,204 L155,204 Q165,204 166,194 L176,100',
                   'M114,124 L116,176 M142,124 L140,176') {
        $dc.DrawGeometry($null, $pen, [Windows.Media.Geometry]::Parse($d))
    }
    $dc.DrawGeometry([Windows.Media.Brushes]::White, $null,
        [Windows.Media.Geometry]::Parse('M204,30 Q206,48 224,50 Q206,52 204,70 Q202,52 184,50 Q202,48 204,30 Z'))
    $dc.Pop(); $dc.Close()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap $Size, $Size, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($dv)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $ms = New-Object IO.MemoryStream
    $enc.Save($ms)
    return , $ms.ToArray()
}

$sizes = 256, 64, 48, 32, 24, 16
$pngs = @{}
foreach ($sz in $sizes) { $pngs[$sz] = New-IconPng $sz }
[IO.File]::WriteAllBytes((Join-Path $Assets 'icone.png'), $pngs[256])

# .ico com imagens PNG dentro (aceito pelo Windows Vista em diante)
$ico = New-Object IO.MemoryStream
$w = New-Object IO.BinaryWriter $ico
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
foreach ($sz in $sizes) {
    $b = if ($sz -ge 256) { 0 } else { $sz }
    $w.Write([byte]$b); $w.Write([byte]$b); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32)
    $w.Write([uint32]$pngs[$sz].Length); $w.Write([uint32]$offset)
    $offset += $pngs[$sz].Length
}
foreach ($sz in $sizes) { $w.Write($pngs[$sz]) }
$w.Flush()
$IcoPath = Join-Path $Assets 'icone.ico'
[IO.File]::WriteAllBytes($IcoPath, $ico.ToArray())
"Ícone criado: $IcoPath"

# ---------- 2. Atalho ----------
# O atalho abre o PowerShell do Windows (assinado pela Microsoft) escondido, via conhost --headless,
# então não aparece janela preta e o Controle Inteligente de Aplicativos não bloqueia.
$Ps1 = Join-Path $Here 'LimpezaPC.ps1'
$Conhost = Join-Path $env:WINDIR 'System32\conhost.exe'
$PsExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
$Args = "--headless `"$PsExe`" -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$Ps1`""
if (-not $SemAtalhos) {
    $sh = New-Object -ComObject WScript.Shell
    # O atalho do Menu Iniciar é criado pelo próprio app quando ele abre.
    $lnkPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Limpa PC.lnk'
    $lnk = $sh.CreateShortcut($lnkPath)
    $lnk.TargetPath = $Conhost
    $lnk.Arguments = $Args
    $lnk.WorkingDirectory = $Here
    $lnk.IconLocation = "$IcoPath,0"
    $lnk.Description = 'Limpa PC - libera espaço no disco'
    $lnk.Save()
    "Atalho criado: $lnkPath"
}