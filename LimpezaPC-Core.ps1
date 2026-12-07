# LimpezaPC-Core.ps1
# Funções compartilhadas: avaliação (o que pode ser removido) e limpeza.
# Sem IA: só regras fixas. Usado pela janela (LimpezaPC.ps1) e pela parte de administrador (LimpezaPC-Admin.ps1).

# Pasta do próprio app: nunca é apagada nem listada.
$script:LimpezaAppDir = $PSScriptRoot

# Action = o que acontece com o que você marcar. Off = categoria vem desmarcada.
$script:LimpezaCategorias = @(
    @{ Key = 'temp-user'; Admin = $false; Off = $false; Title = 'Arquivos temporários'; Action = 'Apaga de vez'
       Description = 'Sobras que os programas deixam na pasta Temp. Itens usados nas últimas 24 horas vêm desmarcados.' }
    @{ Key = 'downloads'; Admin = $false; Off = $false; Title = 'Instaladores na pasta Downloads'; Action = 'Apaga de vez'
       Description = 'Arquivos .exe e .msi que já serviram para instalar programas. Seus outros arquivos não entram aqui.' }
    @{ Key = 'dev'; Admin = $false; Off = $false; Title = 'Caches de programação'; Action = 'Apaga de vez'
       Description = 'npm, pip, pnpm, Yarn, Gradle e NuGet. São baixados de novo quando algum projeto precisar.' }
    @{ Key = 'browser'; Admin = $false; Off = $false; Title = 'Caches dos navegadores'; Action = 'Apaga de vez'
       Description = 'Cache de páginas do Chrome, Edge e Brave e o modelo de IA local do Chrome. Feche o navegador antes de limpar.' }
    @{ Key = 'crash'; Admin = $false; Off = $false; Title = 'Relatórios de erro'; Action = 'Apaga de vez'
       Description = 'Arquivos que os programas guardam quando travam (crash dumps e relatórios do Windows).' }
    @{ Key = 'recycle'; Admin = $false; Off = $false; Title = 'Lixeira'; Action = 'Esvazia a Lixeira'
       Description = 'Arquivos que você já apagou. Depois de esvaziar não dá para recuperar.' }
    @{ Key = 'temp-win'; Admin = $true; Off = $false; Title = 'Temporários do Windows'; Action = 'Apaga de vez'
       Description = 'Pasta Temp do próprio Windows.' }
    @{ Key = 'winupdate'; Admin = $true; Off = $false; Title = 'Atualizações antigas do Windows'; Action = 'Apaga de vez'
       Description = 'Arquivos de atualizações já instaladas e componentes antigos do sistema.' }
    @{ Key = 'games'; Admin = $false; Off = $true; Title = 'Jogos'; Action = 'Desinstala pela Steam / Epic'
       Description = 'Jogos instalados pela Steam e pela Epic Games. A Steam abre a confirmação de desinstalar; na Epic, o app abre a Biblioteca para você desinstalar lá. Dá para instalar de novo depois.' }
    @{ Key = 'programs'; Admin = $false; Off = $true; Title = 'Programas instalados'; Action = 'Abre o desinstalador'
       Description = 'Programas do Windows com o tamanho que eles informam. Cada um abre o próprio desinstalador, onde você confirma (alguns pedem permissão de administrador).' }
    @{ Key = 'docs'; Admin = $false; Off = $true; Title = 'Documentos'; Action = 'Manda para a Lixeira'
       Description = 'Arquivos e pastas da pasta Documentos, do maior para o menor. Vão para a Lixeira: dá para recuperar, e o espaço só é liberado quando você esvaziar a Lixeira.' }
    @{ Key = 'desktop'; Admin = $false; Off = $true; Title = 'Área de Trabalho'; Action = 'Manda para a Lixeira'
       Description = 'Arquivos e pastas da Área de Trabalho. Vão para a Lixeira: dá para recuperar.' }
    @{ Key = 'pictures'; Admin = $false; Off = $true; Title = 'Imagens'; Action = 'Manda para a Lixeira'
       Description = 'Arquivos e pastas da pasta Imagens. Vão para a Lixeira: dá para recuperar.' }
    @{ Key = 'videos'; Admin = $false; Off = $true; Title = 'Vídeos'; Action = 'Manda para a Lixeira'
       Description = 'Arquivos e pastas da pasta Vídeos. Vão para a Lixeira: dá para recuperar.' }

    # ---- dispositivos conectados (pendrive, HD/SSD externo, cartão, pasta de rede, celular) ----
    @{ Key = 'ext-recycle'; Admin = $false; Off = $false; Device = $true; Title = 'Lixeira deste disco'; Action = 'Esvazia a Lixeira'
       Description = 'O que você já apagou neste disco externo e ainda está na Lixeira dele.' }
    @{ Key = 'ext-junk'; Admin = $false; Off = $false; Device = $true; Title = 'Arquivos inúteis'; Action = 'Apaga de vez'
       Description = 'Coisas que só ocupam espaço: miniaturas que o Windows cria (Thumbs.db), sobras do Mac (.DS_Store, ._), temporários (.tmp, ~$), fragmentos (FOUND.000, .chk) e, no celular, lixeira da galeria, miniaturas e backups antigos do WhatsApp.' }
    @{ Key = 'ext-files'; Admin = $false; Off = $true; Device = $true; Title = 'Pastas e arquivos'; Action = 'Apaga de vez'
       Description = 'Tudo o que está na raiz do dispositivo, do maior para o menor. Em pendrive, cartão, celular e pasta de rede não existe Lixeira: o que você apagar some de vez.' }
    @{ Key = 'ext-apps'; Admin = $false; Off = $true; Device = $true; Title = 'Aplicativos do celular'; Action = 'Desinstala do celular'
       Description = 'Apps que você instalou no celular, com o espaço que ocupam e a última vez que foram usados. Precisa da Depuração USB ligada no celular. Desinstalar apaga o app e os dados dele.' }
)

function Format-Size([long]$Bytes) {
    if ($Bytes -lt 0) { return '?' }
    $u = 'B', 'KB', 'MB', 'GB', 'TB'
    $v = [double]$Bytes; $i = 0
    while ($v -ge 1024 -and $i -lt 4) { $v /= 1024; $i++ }
    if ($i -eq 0) { return ('{0} B' -f [int]$v) }
    $br = [Globalization.CultureInfo]::GetCultureInfo('pt-BR')
    $fmt = if ($v -lt 10) { '0.00' } elseif ($v -lt 100) { '0.0' } else { '0' }
    return ($v.ToString($fmt, $br) + ' ' + $u[$i])
}

function Get-TreeSize([string]$Path) {
    if ([IO.File]::Exists($Path)) { return (New-Object IO.FileInfo $Path).Length }
    if (-not [IO.Directory]::Exists($Path)) { return 0L }
    $total = 0L
    $stack = New-Object System.Collections.Stack
    $stack.Push((New-Object IO.DirectoryInfo $Path))
    while ($stack.Count -gt 0) {
        $d = $stack.Pop()
        try { foreach ($f in $d.EnumerateFiles()) { $total += $f.Length } } catch {}
        try {
            foreach ($s in $d.EnumerateDirectories()) {
                if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $stack.Push($s) }
            }
        } catch {}
    }
    return $total
}

# ---------- Aplicativos do celular (pela ferramenta oficial do Google, adb; precisa da Depuração USB) ----------
$script:AdbHome = Join-Path $env:LOCALAPPDATA 'LimpezaPC\platform-tools'
function Find-Adb {
    $c = @((Join-Path $script:AdbHome 'adb.exe'),
           "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe",
           $(if ($env:ANDROID_HOME) { "$env:ANDROID_HOME\platform-tools\adb.exe" }),
           $(if ($env:ANDROID_SDK_ROOT) { "$env:ANDROID_SDK_ROOT\platform-tools\adb.exe" }))
    foreach ($p in $c) { if ($p -and [IO.File]::Exists($p)) { return $p } }
    $g = Get-Command adb.exe -ErrorAction SilentlyContinue
    if ($g) { return $g.Source }
    return $null
}

# baixa a ferramenta oficial do Google (só quando a pessoa aceita no app)
function Install-Adb {
    $zip = Join-Path $env:TEMP 'limpapc-platform-tools.zip'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    (New-Object Net.WebClient).DownloadFile('https://dl.google.com/android/repository/platform-tools-latest-windows.zip', $zip)
    $dest = Split-Path $script:AdbHome
    [void][IO.Directory]::CreateDirectory($dest)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if ([IO.Directory]::Exists($script:AdbHome)) { [IO.Directory]::Delete($script:AdbHome, $true) }
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $dest)
    Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
    return (Find-Adb)
}

function Invoke-Adb([string[]]$AdbArgs, [int]$TimeoutSec = 60) {
    $adb = Find-Adb
    if (-not $adb) { return $null }
    $psi = New-Object Diagnostics.ProcessStartInfo $adb
    $psi.Arguments = ($AdbArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $p = [Diagnostics.Process]::Start($psi)
    $outTask = $p.StandardOutput.ReadToEndAsync(); $errTask = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit($TimeoutSec * 1000)) { try { $p.Kill() } catch {}; return $null }
    return ($outTask.Result + $errTask.Result)
}

# celulares que o adb vê: Serial, State (device = liberado; unauthorized = falta aceitar no celular), Model
function Get-AdbDevices {
    $o = Invoke-Adb @('devices', '-l') 20
    if (-not $o) { return @() }
    foreach ($l in ($o -split "`r?`n")) {
        if ($l -match '^(\S+)\s+(device|unauthorized|offline)\b(.*)$') {
            $serial = $Matches[1]; $state = $Matches[2]; $rest = $Matches[3]
            $model = if ($rest -match 'model:(\S+)') { $Matches[1] -replace '_', ' ' } else { '' }
            [pscustomobject]@{ Serial = $serial; State = $state; Model = $model }
        }
    }
}

# nomes amigáveis dos apps mais comuns (o resto mostra o nome do pacote)
$script:AppNames = @{
    'com.whatsapp' = 'WhatsApp'; 'com.whatsapp.w4b' = 'WhatsApp Business'; 'com.instagram.android' = 'Instagram'; 'com.facebook.katana' = 'Facebook'
    'com.facebook.orca' = 'Messenger'; 'org.telegram.messenger' = 'Telegram'; 'com.zhiliaoapp.musically' = 'TikTok'; 'com.spotify.music' = 'Spotify'
    'com.netflix.mediaclient' = 'Netflix'; 'com.google.android.youtube' = 'YouTube'; 'com.discord' = 'Discord'; 'com.duolingo' = 'Duolingo'
    'com.HoYoverse.hkrpgsamsung' = 'Honkai: Star Rail'; 'com.HoYoverse.hkrpgoversea' = 'Honkai: Star Rail'; 'com.miHoYo.GenshinImpact' = 'Genshin Impact'
    'jp.pokemon.pokemontcgp' = 'Pokémon TCG Pocket'; 'com.mojang.minecraftpe' = 'Minecraft'; 'com.innersloth.spacemafia' = 'Among Us'
    'com.miniclip.plagueinc' = 'Plague Inc.'; 'com.ndemiccreations.rebelinc' = 'Rebel Inc.'; 'com.ndemiccreations.afterinc' = 'After Inc.'
    'com.taxis99' = '99'; 'com.ubercab' = 'Uber'; 'com.mercadolibre' = 'Mercado Livre'; 'com.shopee.br' = 'Shopee'; 'com.zzkko' = 'Shein'
    'com.alibaba.aliexpresshd' = 'AliExpress'; 'com.amazon.mShop.android.shopping' = 'Amazon'; 'org.jw.jwlibrary.mobile' = 'JW Library'
    'com.uptodown' = 'Uptodown'; 'com.jetscooters' = 'JET'; 'com.tinytouchtales.cardthief' = 'Card Thief'; 'com.shimmergames.tenants.gp' = 'The Tenants'
    'com.JindoBlu.FourPlayers' = '4 Players'; 'com.snowcorp.stickerly.android' = 'Sticker.ly'; 'com.wejoy.weplay.us' = 'WePlay'
    'br.gov.dataprev.carteiradigital' = 'Carteira de Trabalho Digital'; 'br.com.xp.carteira' = 'XP Investimentos'; 'epson.print' = 'Epson iPrint'
    'com.bigwinepot.nwdn.international' = 'Remini'; 'com.inglesdivino.changecolor' = 'Change Color'
    'br.com.bb.android' = 'Banco do Brasil'; 'br.com.brainweb.ifood' = 'iFood'; 'br.com.cea.appb2c' = 'C&A'; 'br.com.enjoei.app' = 'Enjoei'; 'br.com.gabba.Caixa' = 'Caixa'
    'br.com.gruposbf.nike' = 'Nike'; 'br.com.kabum.webviewapp' = 'KaBuM!'; 'br.com.livelo.app' = 'Livelo'; 'br.com.lojasrenner' = 'Renner'; 'br.com.meliuz' = 'Méliuz'
    'br.com.net.netapp' = 'Minha Claro'; 'br.com.netcombo.now' = 'Claro TV+'; 'br.com.numax' = 'Numax'; 'br.com.serasaexperian.consumidor' = 'Serasa'; 'br.com.vidaas.sp' = 'Vidaas'
    'br.gov.caixa.superapp' = 'Caixa Tem'; 'br.gov.meugovbr' = 'gov.br'; 'br.gov.serpro.cnhe' = 'Carteira Digital de Trânsito'; 'br.gov.sp.detran.consultas' = 'Detran SP'
    'br.jus.tse.eleitoral.etitulo' = 'e-Título'; 'burgerking.com.br.appandroid' = 'Burger King'; 'com.anthropic.claude' = 'Claude'; 'com.azure.authenticator' = 'Microsoft Authenticator'
    'com.binance.dev' = 'Binance'; 'com.canva.editor' = 'Canva'; 'com.chess' = 'Chess.com'; 'com.disney.disneyplus' = 'Disney+'; 'com.epicgames.portal' = 'Epic Games'
    'com.facebook.aura' = 'Meta Horizon'; 'com.getfitoapp.fito' = 'Fito'; 'com.github.android' = 'GitHub'; 'com.gojet.app' = 'JET'; 'com.google.android.apps.authenticator2' = 'Google Authenticator'
    'com.google.android.apps.docs' = 'Google Drive'; 'com.google.android.apps.docs.editors.docs' = 'Google Docs'; 'com.google.android.apps.labs.language.tailwind' = 'NotebookLM'
    'com.google.android.apps.translate' = 'Google Tradutor'; 'com.google.android.keep' = 'Google Keep'; 'com.google.android.play.games' = 'Google Play Games'
    'com.jwscheduler.jws' = 'JW Scheduler'; 'com.lge.media.lgxboom' = 'LG XBOOM'; 'com.linkedin.android' = 'LinkedIn'; 'com.mcdo.mcdonalds' = "McDonald's"
    'com.mercadopago.wallet' = 'Mercado Pago'; 'com.microsoft.skydrive' = 'OneDrive'; 'com.ninjakiwi.bloonstd6' = 'Bloons TD 6'; 'com.nu.production' = 'Nubank'
    'com.paypal.android.p2pmobile' = 'PayPal'; 'com.pinterest' = 'Pinterest'; 'com.samsung.android.app.notes' = 'Samsung Notes'; 'com.samsung.android.app.reminder' = 'Samsung Lembretes'
    'com.samsung.android.calendar' = 'Samsung Calendário'; 'com.samsung.android.game.gamehome' = 'Game Launcher'; 'com.samsung.android.goodlock' = 'Good Lock'
    'com.samsung.android.oneconnect' = 'SmartThings'; 'com.samsung.android.spay' = 'Samsung Wallet'; 'com.samsung.android.voc' = 'Samsung Members'; 'com.samsung.shop' = 'Samsung Shop'
    'com.sec.android.app.clockpackage' = 'Relógio'; 'com.sec.android.app.popupcalculator' = 'Calculadora'; 'com.sec.android.app.shealth' = 'Samsung Health'
    'com.sec.android.app.voicenote' = 'Gravador de voz'; 'com.schibsted.bomnegocio.androidApp' = 'OLX'; 'com.studiosol.afinadorlite' = 'Afinador Cifra Club'
    'com.studiosol.player.letras' = 'Letras.mus.br'; 'com.supercell.brawlstars' = 'Brawl Stars'; 'com.supercell.clashroyale' = 'Clash Royale'
    'com.valvesoftware.android.steam.community' = 'Steam'; 'com.vanilla.mtgcounter' = 'MTG Counter'; 'com.vsco.cam' = 'VSCO'; 'io.wallpaperengine.weclient' = 'Wallpaper Engine'
    'jp.ne.ibis.ibispaintx.app' = 'ibisPaint X'; 'net.skyscanner.android.main' = 'Skyscanner'; 'us.zoom.videomeetings' = 'Zoom'; 'com.nvt.cs' = 'NVT'
}

# nome legível para pacotes sem nome conhecido (ex.: com.samsung.android.bixby.ondevice.ptbr -> "Samsung Bixby Ondevice Ptbr")
function Get-AppNiceName([string]$Pkg) {
    if ($script:AppNames.ContainsKey($Pkg)) { return $script:AppNames[$Pkg] }
    $skip = 'com', 'br', 'org', 'net', 'us', 'jp', 'io', 'android', 'app', 'apps', 'mobile', 'gp', 'sec', 'production', 'client', 'main'
    $parts = @($Pkg -split '\.' | Where-Object { $skip -notcontains $_.ToLowerInvariant() } | ForEach-Object { $_.Substring(0, 1).ToUpper() + $_.Substring(1) })
    if ($parts.Count) { return ($parts -join ' ') } else { return $Pkg }
}

# lista os apps instalados pela pessoa, com tamanho (app + dados + cache) e último uso
function Get-PhoneApps([string]$Serial, [scriptblock]$Report = { param($t, $d) }, [string]$Title = '') {
    & $Report $Title 'Lendo os aplicativos instalados...'
    $pk = Invoke-Adb @('-s', $Serial, 'shell', 'pm', 'list', 'packages', '-3') 60
    if (-not $pk) { return @() }
    $pkgs = @($pk -split "`r?`n" | ForEach-Object { if ($_ -match '^package:(\S+)') { $Matches[1] } } | Sort-Object -Unique)
    # tamanhos de todos os apps de uma vez
    & $Report $Title 'Lendo o espaço de cada aplicativo...'
    $ds = Invoke-Adb @('-s', $Serial, 'shell', 'dumpsys', 'diskstats') 90
    $size = @{}
    if ($ds) {
        $get = { param($label) if ($ds -match ($label + ':\s*\[([^\]]*)\]')) { @($Matches[1] -split ',' | ForEach-Object { $_.Trim().Trim('"') }) } else { @() } }
        $names = & $get 'Package Names'; $app = & $get 'App Sizes'; $data = & $get 'App Data Sizes'; $cache = & $get 'Cache Sizes'
        for ($i = 0; $i -lt $names.Count; $i++) {
            $t = 0L; foreach ($arr in $app, $data, $cache) { $v = 0L; if ($i -lt $arr.Count) { [void][long]::TryParse($arr[$i], [ref]$v) }; $t += $v }
            $size[$names[$i]] = $t
        }
    }
    # último uso de cada app
    & $Report $Title 'Vendo quando cada aplicativo foi usado...'
    $us = Invoke-Adb @('-s', $Serial, 'shell', 'dumpsys', 'usagestats') 90
    $last = @{}
    if ($us) {
        foreach ($m in [regex]::Matches($us, 'package=(\S+)\s[^\r\n]*?lastTimeUsed="(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})"')) {
            $d = [DateTime]::ParseExact($m.Groups[2].Value, 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture)
            $p = $m.Groups[1].Value
            if ($d.Year -gt 2000 -and (-not $last.ContainsKey($p) -or $d -gt $last[$p])) { $last[$p] = $d }
        }
    }
    foreach ($p in $pkgs) {
        $nm = Get-AppNiceName $p
        $sz = if ($size.ContainsKey($p)) { [long]$size[$p] } else { 0L }
        $it = New-ScanItem 'ext-apps' $nm "$Serial|$p" 'adb-uninstall' ([math]::Max([long]1, $sz)) "App · $p"
        if ($last.ContainsKey($p)) { $it.Modified = $last[$p]; $it.Detail = "App · $p" } else { $it.Detail = "App · $p · sem registro de uso recente" }
        $it.Action = 'Desinstala do celular (apaga o app e os dados dele)'
        $it
    }
}

# Data da última alteração de um arquivo ou de qualquer coisa dentro de uma pasta.
# Pastas enormes param no tempo limite (aí a data é "pelo menos" essa). Devolve $null se não deu para ler.
function Get-TreeLastWrite([string]$Path, [double]$Seconds = 1) {
    try {
        if ([IO.File]::Exists($Path)) { return (New-Object IO.FileInfo $Path).LastWriteTime }
        if (-not [IO.Directory]::Exists($Path)) { return $null }
        $until = [DateTime]::Now.AddSeconds($Seconds)
        $root = New-Object IO.DirectoryInfo $Path
        $max = $root.LastWriteTime
        $stack = New-Object System.Collections.Stack
        $stack.Push($root)
        while ($stack.Count -gt 0 -and [DateTime]::Now -lt $until) {
            $d = $stack.Pop()
            try { foreach ($f in $d.EnumerateFiles()) { if ($f.LastWriteTime -gt $max) { $max = $f.LastWriteTime } } } catch {}
            try { foreach ($s in $d.EnumerateDirectories()) { if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { if ($s.LastWriteTime -gt $max) { $max = $s.LastWriteTime }; $stack.Push($s) } } } catch {}
        }
        return $max
    } catch { return $null }
}

# Coloca em cada item a data da última alteração (para dar confiança de apagar o que não se mexe há tempo)
function Add-ItemDates($Items, [scriptblock]$Report, [string]$Title, [double]$Budget = 25) {
    $until = [DateTime]::Now.AddSeconds($Budget)
    foreach ($it in $Items) {
        if ($it.Modified -or $it.Kind -notin 'entry', 'contents', 'trash', 'multi', 'uninstall', 'steam', 'epic') { continue }
        if ([DateTime]::Now -gt $until) { break }
        $paths = @([string]$it.Path -split "`n" | Where-Object { $_.Trim() })
        if ($it.Kind -in 'uninstall', 'steam', 'epic') { if ($it.Folder) { $paths = @($it.Folder) } else { continue } }
        if ($Report) { & $Report $Title "Conferindo datas · $($it.Name)" }
        $max = $null
        foreach ($p in ($paths | Select-Object -First 200)) {
            $d = Get-TreeLastWrite $p.Trim() 1
            if ($d -and (-not $max -or $d -gt $max)) { $max = $d }
        }
        if ($max) { $it.Modified = $max }
    }
}

function Test-CanList([string]$Path) {
    try {
        $e = [IO.Directory]::EnumerateFileSystemEntries($Path).GetEnumerator()
        [void]$e.MoveNext()
        return $true
    } catch { return $false }
}

function New-ScanItem($Category, $Name, $Path, $Kind, [long]$Size, $Detail, [bool]$Recent = $false) {
    return @{ Category = $Category; Name = $Name; Path = $Path; Kind = $Kind; Size = $Size; Detail = $Detail; Recent = $Recent }
}

function Get-DownloadsPath {
    try {
        $k = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop
        $p = $k.'{374DE290-123F-4565-9164-39C4925E467B}'
        if ($p) {
            $p = [Environment]::ExpandEnvironmentVariables($p)
            if ([IO.Directory]::Exists($p)) { return $p }
        }
    } catch {}
    return (Join-Path $env:USERPROFILE 'Downloads')
}

function Get-RecycleFolders {
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    foreach ($d in [IO.DriveInfo]::GetDrives()) {
        if ($d.DriveType -ne 'Fixed' -or -not $d.IsReady) { continue }
        $p = Join-Path $d.RootDirectory.FullName ('$Recycle.Bin\' + $sid)
        if ([IO.Directory]::Exists($p)) { $p }
    }
}

function Get-RecycleSize {
    $t = 0L
    foreach ($p in Get-RecycleFolders) { $t += Get-TreeSize $p }
    return $t
}

function Get-RecycleCount {
    try {
        $sh = New-Object -ComObject Shell.Application
        return @($sh.Namespace(10).Items()).Count
    } catch { return 0 }
}

function Invoke-EmptyRecycleApi([string]$Root = $null) {
    if (-not ('LimpezaPC.Shell' -as [type])) {
        Add-Type -Namespace LimpezaPC -Name Shell -MemberDefinition '[DllImport("shell32.dll", CharSet=CharSet.Unicode)] public static extern int SHEmptyRecycleBin(IntPtr h, string root, uint flags);'
    }
    # 7 = sem confirmação, sem barra de progresso, sem som. $Root = só a Lixeira daquele disco
    [void][LimpezaPC.Shell]::SHEmptyRecycleBin([IntPtr]::Zero, $Root, 7)
}

# Mantém o computador acordado (sem entrar em suspensão) enquanto avalia ou limpa.
# Vale para a linha de execução que chamou; chame com $false no fim.
function Set-KeepAwake([bool]$On) {
    if (-not ('LimpezaPC.Power' -as [type])) {
        Add-Type -Namespace LimpezaPC -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);'
    }
    # ES_CONTINUOUS (0x80000000) + ES_SYSTEM_REQUIRED (0x1)
    $flags = if ($On) { [uint32]2147483649 } else { [uint32]2147483648 }
    [void][LimpezaPC.Power]::SetThreadExecutionState($flags)
}

# Pasta da Lixeira do usuário atual num disco (ex.: E:\$Recycle.Bin\S-1-5-...)
function Get-DriveRecycleFolder([string]$Root) {
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    return (Join-Path $Root ('$Recycle.Bin\' + $sid))
}

# ---------- Dispositivos conectados ----------
# Lista o disco do sistema, pendrives, cartões, HDs/SSDs externos e unidades de rede.
function Get-CleanTargets {
    $sys = $env:SystemDrive.TrimEnd('\') + '\'
    $usb = @{}
    try {
        foreach ($p in Get-Partition -ErrorAction Stop) {
            if (-not $p.DriveLetter) { continue }
            $disk = Get-Disk -Number $p.DiskNumber -ErrorAction SilentlyContinue
            if ($disk -and [string]$disk.BusType -in 'USB', 'SD', 'MMC', '1394') { $usb["$($p.DriveLetter):\"] = $true }
        }
    } catch {}
    foreach ($d in [IO.DriveInfo]::GetDrives()) {
        $type = [string]$d.DriveType
        if ($type -notin 'Fixed', 'Removable', 'Network') { continue }
        if (-not $d.IsReady) { continue }
        $root = $d.RootDirectory.FullName
        $letter = $root.TrimEnd('\')
        if ($root -ieq $sys) { $kind = 'system'; $base = 'Disco' }
        elseif ($type -eq 'Removable') { $kind = 'removable'; $base = 'Pendrive / cartão' }
        elseif ($type -eq 'Network') { $kind = 'network'; $base = 'Unidade de rede' }
        elseif ($usb[$root]) { $kind = 'external'; $base = 'HD / SSD externo' }
        else { $kind = 'fixed'; $base = 'Outro disco' }
        $label = try { $d.VolumeLabel } catch { '' }
        $name = if ($kind -eq 'system') { "Disco $letter" } elseif ($label) { "$label ($letter)" } else { "$base ($letter)" }
        [pscustomobject]@{
            Id = $root; Root = $root; Kind = $kind; Name = $name; TypeName = $base
            Size = [long]$d.TotalSize; Free = [long]$d.AvailableFreeSpace; FileSystem = $d.DriveFormat
            HasRecycle = ($kind -in 'system', 'external', 'fixed')
        }
    }
}

# ---------- Celular / tablet (conectado em "Transferir arquivos") ----------
# O Windows mostra o celular em "Este Computador" sem letra de unidade; o acesso é pelo Shell.
function Get-PhoneShellItem([string]$Id) {
    $sh = New-Object -ComObject Shell.Application
    foreach ($i in @($sh.NameSpace(17).Items())) { if ([string]$i.Path -eq $Id) { return $i } }
    return $null
}

function Get-PhoneTargets {
    try {
        $sh = New-Object -ComObject Shell.Application
        foreach ($i in @($sh.NameSpace(17).Items())) {
            if ($i.IsFileSystem -or -not $i.IsFolder) { continue }
            $p = [string]$i.Path
            if ($p -notlike '*\\?\*') { continue }   # celulares têm caminho do tipo ::{...}\\?\usb#vid_...
            $size = 0L; $free = 0L
            try {
                foreach ($st in @($i.GetFolder.Items())) {
                    $c = $st.ExtendedProperty('System.Capacity'); $fr = $st.ExtendedProperty('System.FreeSpace')
                    if ($c) { $size += [long]$c; $free += [long]$fr }
                }
            } catch {}
            [pscustomobject]@{ Id = $p; Root = $p; Kind = 'phone'; Name = $i.Name; TypeName = 'Celular / tablet'
                               HasRecycle = $false; Size = $size; Free = $free }
        }
    } catch {}
}

function Get-ShellItemSize($Item) {
    try { $v = $Item.ExtendedProperty('System.Size'); if ($v) { return [long]$v } } catch {}
    try { return [long]$Item.Size } catch { return 0L }
}

# Soma o tamanho de uma pasta do celular; pastas .thumbnails vão para $Thumbs (podem ser apagadas)
# Percorre as pastas do celular em código compilado (bem mais rápido que fazer isso no PowerShell)
function Initialize-PhoneWalk {
    if ('LimpezaPC.PhoneWalk' -as [type]) { return $true }
    try {
        Add-Type -ReferencedAssemblies 'Microsoft.CSharp', 'System.Core' -TypeDefinition @"
using System;
using System.Collections.Generic;
namespace LimpezaPC {
    public static class PhoneWalk {
        public static long TreeSize(object folder, string where, List<string> thumbPaths, long[] thumbSize, Action<string> report) {
            long total = 0;
            Stack<KeyValuePair<object, string>> stack = new Stack<KeyValuePair<object, string>>();
            stack.Push(new KeyValuePair<object, string>(folder, where));
            DateTime last = DateTime.MinValue;
            while (stack.Count > 0) {
                KeyValuePair<object, string> cur = stack.Pop();
                if (report != null && (DateTime.Now - last).TotalMilliseconds > 200) { report(cur.Value); last = DateTime.Now; }
                dynamic items;
                try { dynamic f = cur.Key; items = f.GetFolder.Items(); } catch { continue; }
                foreach (dynamic it in items) {
                    try {
                        if ((bool)it.IsFolder) {
                            string nm = (string)it.Name;
                            if (thumbPaths != null && string.Equals(nm, ".thumbnails", StringComparison.OrdinalIgnoreCase)) {
                                long s = TreeSize((object)it, cur.Value + " › .thumbnails", null, null, report);
                                thumbPaths.Add((string)it.Path); thumbSize[0] += s; total += s;
                            } else {
                                stack.Push(new KeyValuePair<object, string>((object)it, cur.Value + " › " + nm));
                            }
                        } else {
                            long s = 0;
                            try { s = Convert.ToInt64((object)it.Size); } catch { }
                            if (s <= 0 || s >= int.MaxValue) {
                                try { object v = it.ExtendedProperty("System.Size"); if (v != null) s = Convert.ToInt64(v); } catch { }
                            }
                            total += s;
                        }
                    } catch { }
                }
            }
            return total;
        }
    }
}
"@
        return $true
    } catch { return $false }
}

# Lê de uma vez o tamanho de todas as pastas do celular pela API de dispositivos portáteis (WPD).
# É umas 10 vezes mais rápido que perguntar pasta por pasta pelo Explorer. Devolve $null se não der.
function Get-PhoneFolderSizes([string]$Name, $Report, [string]$Title) {
    try {
        if (-not ('LimpezaPC.WpdReader' -as [type])) { Add-Type -Path (Join-Path $script:LimpezaAppDir 'LimpezaPC-Wpd.cs') }
        $id = [LimpezaPC.WpdReader]::FindDevice($Name)
        if (-not $id) { return $null }
        $cb = [Action[string]] { param($w) & $Report $Title $w }.GetNewClosure()
        $dates = $null
        $sizes = [LimpezaPC.WpdReader]::FolderSizesOnMta($id, 8, $cb, [ref]$dates)
        $script:PhoneDates = $dates
        return , $sizes
    } catch { return $null }
}

function Get-ShellTreeSize($Folder, $Thumbs, $Report, [string]$Title, [string]$Where) {
    # tamanho já lido pela WPD
    if ($script:PhoneSizes -and $script:PhoneSizes.ContainsKey($Where)) { return [long]$script:PhoneSizes[$Where] }
    if (Initialize-PhoneWalk) {
        $paths = New-Object 'System.Collections.Generic.List[string]'
        $ts = New-Object 'long[]' 1
        $cb = [Action[string]] { param($w) & $Report $Title $w }.GetNewClosure()
        $tp = if ($Thumbs) { $paths } else { $null }
        $total = [LimpezaPC.PhoneWalk]::TreeSize($Folder, $Where, $tp, $ts, $cb)
        if ($Thumbs) { foreach ($p in $paths) { $Thumbs.Paths.Add($p) }; $Thumbs.Size += $ts[0] }
        return [long]$total
    }
    $total = 0L
    $stack = New-Object System.Collections.Stack
    $stack.Push(@{ F = $Folder; W = $Where })
    while ($stack.Count -gt 0) {
        $cur = $stack.Pop()
        & $Report $Title $cur.W
        try { $items = @($cur.F.GetFolder.Items()) } catch { continue }
        foreach ($i in $items) {
            if ($i.IsFolder) {
                if ($i.Name -ieq '.thumbnails' -and $Thumbs) {
                    $sz = Get-ShellTreeSize $i $null $Report $Title "$($cur.W) › .thumbnails"
                    $Thumbs.Paths.Add("$($cur.W) › .thumbnails"); $Thumbs.Size += $sz; $total += $sz
                } else { $stack.Push(@{ F = $i; W = "$($cur.W) › $($i.Name)" }) }
            } else { $total += Get-ShellItemSize $i }
        }
    }
    return $total
}

function Invoke-ScanPhone {
    param([string]$Name, [scriptblock]$Report = { param($t, $d) })
    $phone = $null
    $sh = New-Object -ComObject Shell.Application
    foreach ($i in @($sh.NameSpace(17).Items())) { if ($i.Name -eq $Name -and -not $i.IsFileSystem) { $phone = $i } }
    if (-not $phone) { throw "O celular $Name não está mais conectado (ou não está em ""Transferir arquivos"")." }
    $title = "Avaliando $Name"
    $dev = "$Name › "   # os itens guardam o caminho por nomes, começando pelo celular (é assim que a exclusão acha cada um)
    & $Report $title 'Lendo o tamanho das pastas...'
    $script:PhoneDates = $null
    $script:PhoneSizes = Get-PhoneFolderSizes $Name $Report $title
    $out = New-Object System.Collections.Generic.List[object]
    $thumbs = @{ Paths = New-Object System.Collections.Generic.List[string]; Size = 0L }
    $addFolder = {
        param($item, [string]$label, [string]$where)
        $sz = Get-ShellTreeSize $item $thumbs $Report $title $where
        if ($sz -gt 0) { $out.Add((New-ScanItem 'ext-files' $label "$dev$where" 'mtp' $sz "Pasta · $where")) }
    }
    $storages = @($phone.GetFolder.Items())
    foreach ($st in $storages) {
        $sn = if ($storages.Count -gt 1) { "$($st.Name) › " } else { '' }
        foreach ($top in @($st.GetFolder.Items())) {
            & $Report $title "$($st.Name) › $($top.Name)"
            if (-not $top.IsFolder) {
                $sz = Get-ShellItemSize $top
                if ($sz -gt 0) { $out.Add((New-ScanItem 'ext-files' "$sn$($top.Name)" "$dev$($st.Name) › $($top.Name)" 'mtp' $sz "Arquivo · $($st.Name)")) }
                continue
            }
            if ($top.Name -ieq 'Android') {
                # só dá para ver a mídia dos apps (WhatsApp, Telegram...); o resto o Android bloqueia
                foreach ($a in @($top.GetFolder.Items())) {
                    if ($a.Name -ieq '.Trash') {
                        # Lixeira da Galeria: fotos e vídeos que a pessoa já apagou e o celular ainda guarda
                        $tw = "$($st.Name) › Android › .Trash"
                        $sz = Get-ShellTreeSize $a $null $Report $title $tw
                        $kids = @($a.GetFolder.Items() | ForEach-Object { "$dev$tw › $($_.Name)" })
                        if ($sz -gt 0 -and $kids.Count) {
                            $it = New-ScanItem 'ext-junk' 'Lixeira da Galeria (fotos já apagadas)' ($kids -join "`n") 'mtp' $sz "Pasta · $tw"
                            $it.Action = 'Esvazia a Lixeira da Galeria (apaga de vez)'
                            $out.Add($it)
                        }
                        continue
                    }
                    if ($a.Name -ine 'media') { continue }
                    foreach ($app in @($a.GetFolder.Items())) {
                        $nice = switch -Wildcard ($app.Name) { 'com.whatsapp*' { 'WhatsApp' } 'org.telegram*' { 'Telegram' } default { $app.Name } }
                        if ($app.Name -like 'com.whatsapp*') {
                            # WhatsApp: fotos, vídeos e áudios ficam de fora (são conversas da pessoa);
                            # só entram os backups antigos de conversas (msgstore-AAAA-MM-DD...), o mais recente fica
                            if ($app.Name -like 'com.whatsapp.w4b*') { $nice = 'WhatsApp Business' }
                            foreach ($w in @($app.GetFolder.Items())) {
                                if (-not ($w.IsFolder -and $w.Name -like 'WhatsApp*')) { continue }
                                $wbase = "$($st.Name) › Android › media › $($app.Name) › $($w.Name)"
                                # pastas que a leitura em lote já mediu inteiras (as lentas, como Imagens e Documentos, ficam de fora por enquanto)
                                $addWa = {
                                    param($item, [string]$where, [string]$cat, [string]$label, [string]$act)
                                    if (-not ($script:PhoneSizes -and $script:PhoneSizes.ContainsKey($where))) { return }
                                    $sz = [long]$script:PhoneSizes[$where]
                                    if ($sz -le 0) { return }
                                    $it = New-ScanItem $cat $label "$dev$where" 'mtp' $sz "Pasta · $where"
                                    if ($act) { $it.Action = $act }
                                    $out.Add($it)
                                }
                                foreach ($d in @($w.GetFolder.Items())) {
                                    if (-not $d.IsFolder) { continue }
                                    switch ($d.Name) {
                                        'Backups' { & $addWa $d "$wbase › Backups" 'ext-files' "$nice › Backup de configurações e figurinhas" $null }
                                        '.StickerThumbs' { & $addWa $d "$wbase › .StickerThumbs" 'ext-junk' "Miniaturas de figurinhas do $nice" 'O WhatsApp cria de novo quando precisar' }
                                        'Media' {
                                            foreach ($m in @($d.GetFolder.Items())) {
                                                if (-not $m.IsFolder) { continue }
                                                $mw = "$wbase › Media › $($m.Name)"
                                                switch ($m.Name.Trim()) {
                                                    'WhatsApp Video' { & $addWa $m $mw 'ext-files' "$nice › Vídeos" $null }
                                                    'WhatsApp Audio' { & $addWa $m $mw 'ext-files' "$nice › Áudios e músicas" $null }
                                                    'WhatsApp Video Notes' { & $addWa $m $mw 'ext-files' "$nice › Recados em vídeo" $null }
                                                    'WhatsApp Animated Gifs' { & $addWa $m $mw 'ext-files' "$nice › GIFs" $null }
                                                    { $_ -in 'WhatsApp AI Media', 'AI Media' } { & $addWa $m $mw 'ext-files' "$nice › Imagens da IA" $null }
                                                    '.Statuses' { & $addWa $m $mw 'ext-junk' "Status já vistos no $nice" 'Apaga de vez · são cópias dos status que você viu' }
                                                }
                                            }
                                        }
                                    }
                                }
                                foreach ($d in @($w.GetFolder.Items())) {
                                    if ($d.Name -ine 'Databases') { continue }
                                    & $Report $title "$($st.Name) › Android › media › $($app.Name) › $($w.Name) › Databases"
                                    foreach ($f in @($d.GetFolder.Items())) {
                                        if ($f.IsFolder -or $f.Name -notmatch '^msgstore-(\d{4})-(\d{2})-(\d{2})') { continue }
                                        $sz = Get-ShellItemSize $f
                                        $quando = "$($Matches[3])/$($Matches[2])/$($Matches[1])"
                                        $it = New-ScanItem 'ext-junk' "Backup antigo do $nice ($quando)" "$dev$wbase › Databases › $($f.Name)" 'mtp' ([math]::Max(1, $sz)) "Arquivo · $($st.Name) › Android › media › $($app.Name) › $($w.Name) › Databases › $($f.Name)"
                                        $it.Action = 'Apaga de vez · o backup mais recente fica guardado'
                                        $out.Add($it)
                                    }
                                }
                            }
                            continue
                        }
                        & $addFolder $app $nice "$($st.Name) › Android › media › $($app.Name)"
                    }
                }
                continue
            }
            if ($top.Name -ieq 'DCIM' -or $top.Name -ieq 'Pictures') {
                # Câmera, Capturas de tela etc. separadas
                foreach ($sub in @($top.GetFolder.Items())) {
                    if ($sub.IsFolder) {
                        if ($sub.Name -ieq '.thumbnails') { $sz = Get-ShellTreeSize $sub $null $Report $title "$($st.Name) › $($top.Name) › .thumbnails"; $thumbs.Paths.Add("$($st.Name) › $($top.Name) › .thumbnails"); $thumbs.Size += $sz; continue }
                        & $addFolder $sub "$sn$($top.Name) › $($sub.Name)" "$($st.Name) › $($top.Name) › $($sub.Name)"
                    } else {
                        $sz = Get-ShellItemSize $sub
                        if ($sz -gt 0) { $out.Add((New-ScanItem 'ext-files' "$sn$($top.Name) › $($sub.Name)" "$dev$($st.Name) › $($top.Name) › $($sub.Name)" 'mtp' $sz "Arquivo · $($st.Name) › $($top.Name)")) }
                    }
                }
                continue
            }
            & $addFolder $top "$sn$($top.Name)" "$($st.Name) › $($top.Name)"
        }
    }
    if (-not (Get-PhoneTargets | Where-Object { $_.Name -eq $Name })) {
        throw "O celular $Name parou de liberar os arquivos durante a avaliação. Desbloqueie a tela, confira se o USB está em ""Transferir arquivos"" e avalie de novo."
    }
    # miniaturas em outras pastas (Movies, Music...) que a leitura achou
    if ($script:PhoneSizes) {
        foreach ($k in @($script:PhoneSizes.Keys)) {
            if ($k -like '* › .thumbnails' -and [long]$script:PhoneSizes[$k] -gt 0 -and $k -notlike '* › Android › *' -and -not $thumbs.Paths.Contains($k)) {
                $thumbs.Paths.Add($k); $thumbs.Size += [long]$script:PhoneSizes[$k]
            }
        }
    }
    if ($thumbs.Paths.Count) {
        $out.Add((New-ScanItem 'ext-junk' 'Miniaturas do Android (.thumbnails)' (($thumbs.Paths | ForEach-Object { "$dev$_" }) -join "`n") 'mtp' ([math]::Max(1, $thumbs.Size)) 'O Android cria de novo quando precisar'))
    }
    $act = 'Apaga de vez (celular não tem Lixeira)'
    foreach ($o in $out) { if ($o.Category -eq 'ext-files') { $o.Action = $act } }
    # aplicativos instalados (só se a Depuração USB estiver ligada e liberada para este PC)
    if (Find-Adb) {
        $ok = @(Get-AdbDevices | Where-Object { $_.State -eq 'device' })
        if ($ok.Count -eq 1) { foreach ($a in @(Get-PhoneApps $ok[0].Serial $Report $title)) { $out.Add($a) } }
    }
    # data da última alteração de cada item (lida junto com os tamanhos)
    if ($script:PhoneDates) {
        foreach ($o in $out) {
            $max = $null
            foreach ($p in ([string]$o.Path -split "`n")) {
                $k = ($p -split ' › ', 2)[1]; $d = [DateTime]::MinValue
                if ($k -and $script:PhoneDates.TryGetValue($k, [ref]$d) -and (-not $max -or $d -gt $max)) { $max = $d }
            }
            if ($max -and -not $o.Modified) { $o.Modified = $max }
        }
    }
    return ($out | Sort-Object { if ($_.Category -eq 'ext-junk') { [long]::MaxValue } else { [long]$_.Size } } -Descending)
}

# Quantas pastas do começo do caminho nunca são apagadas, mesmo vazias:
# o armazenamento, as pastas padrão do Android (DCIM, Download...) e Android › media › <app>
function Get-PhoneKeepDepth([string]$Inner) {
    $seg = $Inner -split ' › '
    if ($seg.Count -ge 2 -and $seg[1] -ieq 'Android') { return 4 }
    $std = 'DCIM', 'Pictures', 'Download', 'Documents', 'Music', 'Movies', 'Alarms', 'Ringtones', 'Notifications', 'Podcasts', 'Recordings', 'Audiobooks'
    if ($seg.Count -ge 2 -and $std -contains $seg[1]) { return 2 }
    return 1
}

# Apaga itens do celular direto pela API de dispositivos portáteis. Cada caminho: "Celular › Armazenamento › pasta › item".
function Remove-PhoneItems([string[]]$Paths, $R, [long]$Size) {
    if (-not ('LimpezaPC.WpdReader' -as [type])) { Add-Type -Path (Join-Path $script:LimpezaAppDir 'LimpezaPC-Wpd.cs') }
    $devName = ($Paths[0] -split ' › ')[0]
    $id = [LimpezaPC.WpdReader]::FindDevice($devName)
    if (-not $id) { $R.Failed += $Paths.Count; $R.Error = "O celular $devName não está conectado (ou não está em ""Transferir arquivos"")."; return }
    $w = New-Object LimpezaPC.WpdReader $id
    $ok = 0; $errs = @()
    try {
        foreach ($p in $Paths) {
            $inner = ($p -split ' › ', 2)[1]
            $e = $w.DeleteByPath($inner)
            if ($e) { $errs += "$(($inner -split ' › ')[-1]): $e" } else { $ok++; $w.DeleteEmptyParents($inner, (Get-PhoneKeepDepth $inner)) | Out-Null }
        }
    } finally { $w.Dispose() }
    if ($ok -gt 0) { $R.Freed += [long]($Size * $ok / $Paths.Count) }
    if ($errs.Count) { $R.Failed += $errs.Count; $R.Error = ($errs | Select-Object -First 3) -join '; ' }
}

# (antigo) Apaga itens pelo Shell, sem pedir confirmação de cada um (a confirmação já foi feita no app)
function Remove-ShellItems([string[]]$Paths, $R, [long]$Size) {
    if (-not ('LimpezaPC.ShellDelete' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace LimpezaPC {
    [ComImport, Guid("43826d1e-e718-42ee-bc55-a1e261c37bfe"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IShellItem { }
    [ComImport, Guid("947aab5f-0a5c-4c13-b4d6-4bf7836fc9f8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFileOperation {
        uint Advise(IntPtr sink); void Unadvise(uint cookie); void SetOperationFlags(uint flags);
        void SetProgressMessage([MarshalAs(UnmanagedType.LPWStr)] string msg); void SetProgressDialog(IntPtr dlg);
        void SetProperties(IntPtr props); void SetOwnerWindow(IntPtr hwnd);
        void ApplyPropertiesToItem(IntPtr item); void ApplyPropertiesToItems(IntPtr items);
        void RenameItem(IntPtr item, IntPtr name, IntPtr sink); void RenameItems(IntPtr items, IntPtr name);
        void MoveItem(IntPtr item, IntPtr dest, IntPtr name, IntPtr sink); void MoveItems(IntPtr items, IntPtr dest);
        void CopyItem(IntPtr item, IntPtr dest, IntPtr name, IntPtr sink); void CopyItems(IntPtr items, IntPtr dest);
        void DeleteItem(IShellItem item, IntPtr sink); void DeleteItems(IntPtr items);
        void NewItem(IntPtr dest, uint attr, IntPtr name, IntPtr template, IntPtr sink);
        void PerformOperations(); [return: MarshalAs(UnmanagedType.Bool)] bool GetAnyOperationsAborted();
    }
    public static class ShellDelete {
        [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
        static extern void SHCreateItemFromParsingName(string path, IntPtr pbc, [In] ref Guid riid, out IShellItem item);
        // devolve quantos itens foram enviados para apagar; lança erro se a operação falhar
        public static int Delete(string[] paths) {
            IFileOperation op = (IFileOperation)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("3ad05575-8857-4850-9277-11b85bdb8e09")));
            op.SetOperationFlags(0x0010 | 0x0004 | 0x0400 | 0x0200);   // sem confirmação, sem janela, sem erro na tela
            Guid iid = new Guid("43826d1e-e718-42ee-bc55-a1e261c37bfe"); // IShellItem
            int n = 0;
            foreach (string p in paths) {
                IShellItem it;
                try { SHCreateItemFromParsingName(p, IntPtr.Zero, ref iid, out it); } catch { continue; }
                op.DeleteItem(it, IntPtr.Zero); n++;
            }
            if (n > 0) op.PerformOperations();
            if (op.GetAnyOperationsAborted()) throw new Exception("A exclusão foi interrompida.");
            return n;
        }
    }
}
"@
    }
    try {
        $n = [LimpezaPC.ShellDelete]::Delete($Paths)
        if ($n -lt $Paths.Count) { $R.Failed += ($Paths.Count - $n) }
        if ($n -gt 0) { $R.Freed += $Size }
    } catch { $R.Failed += $Paths.Count; $R.Error = $_.Exception.Message }
}

# Avalia um dispositivo conectado: Lixeira dele, arquivos inúteis e o que está na raiz.
function Invoke-ScanDevice {
    param([string]$Root, [string]$Kind, [string]$Name = '', [scriptblock]$Report = { param($t, $d) })
    $out = New-Object System.Collections.Generic.List[object]
    if (-not [IO.Directory]::Exists($Root)) { throw "O dispositivo $Name não está mais conectado." }
    $hasRecycle = $Kind -in 'external', 'fixed'
    $isDriveRoot = $Root.TrimEnd('\').Length -le 2
    $title = "Avaliando $Name"

    # 1. Lixeira deste disco
    if ($hasRecycle -and $isDriveRoot) {
        & $Report $title 'Lixeira'
        $bin = Get-DriveRecycleFolder $Root
        $size = Get-TreeSize $bin
        if ($size -gt 0) { $out.Add((New-ScanItem 'ext-recycle' "Lixeira de $Name" $Root 'drive-recycle' $size 'Arquivos já apagados que ainda ocupam espaço neste disco')) }
    }

    # 2. Passa por tudo: tamanho de cada item da raiz + arquivos inúteis
    $skip = '$recycle.bin', 'system volume information', 'recycler', '$windows.~ws', '$windows.~bt'
    $junkDirNames = '.trashes', '.spotlight-v100', '.fseventsd', '.temporaryitems', '.documentrevisions-v100'
    $groups = [ordered]@{
        thumbs = @{ Name = 'Miniaturas do Windows (Thumbs.db)'; Paths = New-Object System.Collections.Generic.List[string]; Size = 0L }
        mac    = @{ Name = 'Sobras do Mac (.DS_Store, arquivos ._ e pastas ocultas)'; Paths = New-Object System.Collections.Generic.List[string]; Size = 0L }
        temp   = @{ Name = 'Arquivos temporários (.tmp e ~$)'; Paths = New-Object System.Collections.Generic.List[string]; Size = 0L }
        found  = @{ Name = 'Fragmentos recuperados pelo Windows (FOUND.000, .chk)'; Paths = New-Object System.Collections.Generic.List[string]; Size = 0L }
        empty  = @{ Name = 'Pastas vazias'; Paths = New-Object System.Collections.Generic.List[string]; Size = 0L }
    }
    $addJunk = { param($g, $path, $len) $groups[$g].Paths.Add($path); $groups[$g].Size += $len }
    $classify = {
        param([IO.FileInfo]$f)
        $n = $f.Name.ToLowerInvariant()
        if ($n -eq 'thumbs.db' -or $n -eq 'ehthumbs.db' -or $n -eq 'ehthumbs_vista.db') { return 'thumbs' }
        if ($n -eq '.ds_store' -or ($n.StartsWith('._') -and $f.Length -le 8192)) { return 'mac' }
        if ($n.EndsWith('.tmp') -or ($n.StartsWith('~$') -and $f.Length -le 1MB)) { return 'temp' }
        return $null
    }
    $limit = (Get-Date).AddHours(-24)
    $entries = New-Object System.Collections.Generic.List[object]
    try { $top = @((New-Object IO.DirectoryInfo $Root).EnumerateFileSystemInfos()) } catch { $top = @() }
    foreach ($e in $top) {
        if ($e.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        $lname = $e.Name.ToLowerInvariant()
        if ($skip -contains $lname) { continue }
        if (Test-ContainsApp $e.FullName) { continue }
        & $Report $title $e.Name
        $isDir = [bool]($e.Attributes -band [IO.FileAttributes]::Directory)
        if (-not $isDir) {
            $f = [IO.FileInfo]$e
            $g = & $classify $f
            if ($g) { & $addJunk $g $f.FullName $f.Length; continue }
            if ($f.Length -gt 0) { $entries.Add(@{ E = $e; Size = $f.Length; IsDir = $false }) }
            continue
        }
        if ($junkDirNames -contains $lname) { & $addJunk 'mac' $e.FullName (Get-TreeSize $e.FullName); continue }
        if ($lname -match '^found\.\d{3}$') { & $addJunk 'found' $e.FullName (Get-TreeSize $e.FullName); continue }
        # pasta normal: soma o tamanho e procura lixo dentro dela
        $total = 0L
        $stack = New-Object System.Collections.Stack
        $stack.Push([IO.DirectoryInfo]$e)
        while ($stack.Count -gt 0) {
            $d = $stack.Pop()
            $has = $false
            try {
                foreach ($f in $d.EnumerateFiles()) {
                    $has = $true
                    $total += $f.Length
                    $g = & $classify $f
                    if ($g) { & $addJunk $g $f.FullName $f.Length }
                }
            } catch {}
            try {
                foreach ($s in $d.EnumerateDirectories()) {
                    $has = $true
                    if ($s.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                    if ($junkDirNames -contains $s.Name.ToLowerInvariant()) { $sz = Get-TreeSize $s.FullName; $total += $sz; & $addJunk 'mac' $s.FullName $sz; continue }
                    $stack.Push($s)
                }
            } catch { $has = $true }
            # pasta sem nada dentro (as de cima que ficarem vazias saem junto na limpeza)
            if (-not $has) { & $addJunk 'empty' $d.FullName 0 }
        }
        if ($total -gt 0) { $entries.Add(@{ E = $e; Size = $total; IsDir = $true }) }
    }

    foreach ($g in $groups.Values) {
        if ($g.Paths.Count -eq 0) { continue }
        $it = New-ScanItem 'ext-junk' $g.Name ($g.Paths -join "`n") 'multi' ([math]::Max(1, $g.Size)) ("$($g.Paths.Count) itens · podem ser apagados sem problema")
        $out.Add($it)
    }

    # 3. Pastas e arquivos da raiz (vêm desmarcados)
    $action = if ($hasRecycle) { 'Manda para a Lixeira' } else { 'Apaga de vez (este dispositivo não tem Lixeira)' }
    $kindItem = if ($hasRecycle) { 'trash' } else { 'entry' }
    foreach ($x in ($entries | Sort-Object { $_.Size } -Descending | Select-Object -First 100)) {
        $e = $x.E
        $what = if ($x.IsDir) { 'Pasta' } else { 'Arquivo' }
        $recent = $e.LastWriteTime -gt $limit
        $detail = $what
        if ($recent) { $detail = "$what · usado nas últimas 24 horas" }
        $it = New-ScanItem 'ext-files' $e.Name $e.FullName $kindItem $x.Size $detail $recent
        $it.Action = $action
        $out.Add($it)
    }
    Add-ItemDates $out $Report $title
    return $out
}

# Adiciona como itens cada arquivo/pasta que está direto dentro de $Dir.
function Add-DirEntries($Out, $Category, [string]$Dir, $Report, $Title, [string[]]$Extensions = $null) {
    if (-not [IO.Directory]::Exists($Dir)) { return }
    $limit = (Get-Date).AddHours(-24)
    try {
        foreach ($e in (New-Object IO.DirectoryInfo $Dir).EnumerateFileSystemInfos()) {
            if ($e.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            $isFile = -not ($e.Attributes -band [IO.FileAttributes]::Directory)
            if ($Extensions) {
                if (-not $isFile) { continue }
                if ($Extensions -notcontains $e.Extension.ToLowerInvariant()) { continue }
            }
            & $Report $Title $e.Name
            $size = Get-TreeSize $e.FullName
            if ($size -le 0) { continue }
            $recent = $e.LastWriteTime -gt $limit
            $detail = if ($recent) { 'Usado nas últimas 24 horas · vem desmarcado por segurança' }
                      else { 'Modificado em ' + $e.LastWriteTime.ToString('dd''/''MM''/''yyyy') }
            $Out.Add((New-ScanItem $Category $e.Name $e.FullName 'entry' $size $detail $recent))
        }
    } catch {}
}

function Invoke-Scan {
    param([scriptblock]$Report = { param($t, $d) }, [switch]$Quick)   # Quick = só o que vem marcado (prévia)
    $out = New-Object System.Collections.Generic.List[object]
    $L = $env:LOCALAPPDATA
    $H = $env:USERPROFILE

    # 1. Temp do usuário
    $temp = [IO.Path]::GetTempPath().TrimEnd('\')
    try { $temp = (Get-Item -LiteralPath $temp -Force).FullName } catch {}
    Add-DirEntries $out 'temp-user' $temp $Report 'Avaliando arquivos temporários'

    # 2. Instaladores em Downloads
    Add-DirEntries $out 'downloads' (Get-DownloadsPath) $Report 'Avaliando a pasta Downloads' @('.exe', '.msi')

    # 3. Caches de programação
    $dev = @(
        @('Cache do npm', "$L\npm-cache"),
        @('Cache do pip', "$L\pip\cache"),
        @('Loja de pacotes do pnpm', "$L\pnpm\store"),
        @('Cache do Yarn', "$L\Yarn\Cache"),
        @('Cache do Gradle', "$H\.gradle\caches"),
        @('Versões baixadas do Gradle', "$H\.gradle\wrapper\dists"),
        @('Cache do NuGet', "$L\NuGet\v3-cache")
    )
    foreach ($d in $dev) {
        & $Report 'Avaliando caches de programação' $d[0]
        if (-not [IO.Directory]::Exists($d[1])) { continue }
        $size = Get-TreeSize $d[1]
        if ($size -gt 0) { $out.Add((New-ScanItem 'dev' $d[0] $d[1] 'contents' $size $d[1])) }
    }

    # 4. Navegadores
    $browsers = @(
        @('Chrome', "$L\Google\Chrome\User Data"),
        @('Edge', "$L\Microsoft\Edge\User Data"),
        @('Brave', "$L\BraveSoftware\Brave-Browser\User Data")
    )
    foreach ($b in $browsers) {
        if (-not [IO.Directory]::Exists($b[1])) { continue }
        & $Report 'Avaliando caches dos navegadores' $b[0]
        $profiles = Get-ChildItem -LiteralPath $b[1] -Directory -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' }
        foreach ($p in $profiles) {
            foreach ($sub in 'Cache', 'Code Cache', 'GPUCache') {
                $path = Join-Path $p.FullName $sub
                if (-not [IO.Directory]::Exists($path)) { continue }
                $size = Get-TreeSize $path
                if ($size -lt 1MB) { continue }
                $out.Add((New-ScanItem 'browser' ("{0} ({1}) · {2}" -f $b[0], $p.Name, $sub) $path 'contents' $size $path))
            }
        }
    }
    $model = "$L\Google\Chrome\User Data\OptGuideOnDeviceModel"
    if ([IO.Directory]::Exists($model)) {
        $size = Get-TreeSize $model
        if ($size -gt 0) { $out.Add((New-ScanItem 'browser' 'Modelo de IA local do Chrome' $model 'entry' $size 'O Chrome pode baixar de novo, a menos que esteja bloqueado')) }
    }

    # 5. Relatórios de erro
    & $Report 'Avaliando relatórios de erro' 'Crash dumps'
    Add-DirEntries $out 'crash' "$L\CrashDumps" $Report 'Avaliando relatórios de erro'
    foreach ($w in 'ReportArchive', 'ReportQueue') {
        $path = "$L\Microsoft\Windows\WER\$w"
        if (-not [IO.Directory]::Exists($path)) { continue }
        $size = Get-TreeSize $path
        if ($size -gt 0) { $out.Add((New-ScanItem 'crash' "Relatórios do Windows ($w)" $path 'contents' $size $path)) }
    }

    # 6. Lixeira
    & $Report 'Avaliando a Lixeira' ''
    $rbSize = Get-RecycleSize
    $rbCount = Get-RecycleCount
    if ($rbSize -gt 0 -or $rbCount -gt 0) {
        $out.Add((New-ScanItem 'recycle' ("Lixeira ({0} itens)" -f $rbCount) '' 'recycle' $rbSize 'Esvazia a Lixeira de todos os discos'))
    }

    # 7. Temp do Windows (administrador)
    $wt = Join-Path $env:SystemRoot 'Temp'
    & $Report 'Avaliando temporários do Windows' $wt
    if (Test-CanList $wt) {
        Add-DirEntries $out 'temp-win' $wt $Report 'Avaliando temporários do Windows'
    } else {
        $out.Add((New-ScanItem 'temp-win' 'Pasta Temp do Windows' $wt 'contents' -1 'O tamanho só aparece com permissão de administrador'))
    }

    # 8. Atualizações do Windows (administrador)
    & $Report 'Avaliando atualizações do Windows' ''
    $sd = Join-Path $env:SystemRoot 'SoftwareDistribution\Download'
    if ([IO.Directory]::Exists($sd)) {
        $size = if (Test-CanList $sd) { Get-TreeSize $sd } else { -1 }
        if ($size -ne 0) { $out.Add((New-ScanItem 'winupdate' 'Downloads do Windows Update' $sd 'contents' $size 'Arquivos de atualizações que já foram instaladas')) }
    }
    $out.Add((New-ScanItem 'winupdate' 'Componentes antigos do Windows (DISM)' '' 'dism' -1 'Pode levar vários minutos. O espaço liberado aparece no final'))

    if ($Quick) { return $out }

    # 9. Jogos (Steam e Epic)
    & $Report 'Avaliando jogos' 'Steam'
    foreach ($g in @(Get-SteamGames)) { $out.Add($g) }
    & $Report 'Avaliando jogos' 'Epic Games'
    foreach ($g in @(Get-EpicGames)) { $out.Add($g) }

    # 10. Programas instalados
    & $Report 'Avaliando programas instalados' ''
    foreach ($p in @(Get-InstalledPrograms)) { $out.Add($p) }

    # 11. Pastas pessoais (vão para a Lixeira)
    $personal = @(
        @('docs', [Environment]::GetFolderPath('MyDocuments'), 'Documentos'),
        @('desktop', [Environment]::GetFolderPath('Desktop'), 'Área de Trabalho'),
        @('pictures', [Environment]::GetFolderPath('MyPictures'), 'Imagens'),
        @('videos', [Environment]::GetFolderPath('MyVideos'), 'Vídeos')
    )
    foreach ($pf in $personal) {
        foreach ($it in @(Get-PersonalEntries $pf[0] $pf[1] $Report "Avaliando $($pf[2])")) { $out.Add($it) }
    }

    Add-ItemDates $out $Report 'Conferindo datas'
    return $out
}

# true se $Path for a pasta do app ou uma pasta que contém o app
function Test-ContainsApp([string]$Path) {
    if (-not $script:LimpezaAppDir) { return $false }
    $p = [IO.Path]::GetFullPath($Path).TrimEnd('\') + '\'
    $a = [IO.Path]::GetFullPath($script:LimpezaAppDir).TrimEnd('\') + '\'
    return $a.StartsWith($p, [StringComparison]::OrdinalIgnoreCase)
}

function Read-Vdf([string]$Path) {
    $h = @{}
    foreach ($m in [regex]::Matches([IO.File]::ReadAllText($Path), '"([^"]+)"\s+"([^"]*)"')) {
        $k = $m.Groups[1].Value
        if (-not $h.ContainsKey($k)) { $h[$k] = $m.Groups[2].Value.Replace('\\', '\') }
    }
    return $h
}

function Get-SteamGames {
    $steam = $null
    try { $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath } catch {}
    if (-not $steam) { $steam = Join-Path ${env:ProgramFiles(x86)} 'Steam' }
    $steam = $steam.Replace('/', '\')
    if (-not [IO.Directory]::Exists($steam)) { return }
    $libs = New-Object System.Collections.Generic.List[string]
    $libs.Add($steam)
    $lf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if ([IO.File]::Exists($lf)) {
        foreach ($m in [regex]::Matches([IO.File]::ReadAllText($lf), '"path"\s+"([^"]+)"')) {
            $p = $m.Groups[1].Value.Replace('\\', '\')
            if (-not ($libs -contains $p)) { $libs.Add($p) }
        }
    }
    foreach ($lib in $libs) {
        $apps = Join-Path $lib 'steamapps'
        if (-not [IO.Directory]::Exists($apps)) { continue }
        foreach ($mf in [IO.Directory]::GetFiles($apps, 'appmanifest_*.acf')) {
            try {
                $v = Read-Vdf $mf
                if ($v.appid -eq '228980') { continue }   # componentes comuns da Steam
                $dir = Join-Path $apps ('common\' + $v.installdir)
                $size = 0L
                if ($v.SizeOnDisk) { [void][long]::TryParse($v.SizeOnDisk, [ref]$size) }
                if ($size -le 0) { $size = Get-TreeSize $dir }
                if ($size -le 0) { continue }
                $it = New-ScanItem 'games' $v.name $v.appid 'steam' $size "Steam · $dir"; $it.Folder = $dir; $it
            } catch {}
        }
    }
}

function Get-EpicGames {
    $dir = Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
    if (-not [IO.Directory]::Exists($dir)) { return }
    foreach ($f in [IO.Directory]::GetFiles($dir, '*.item')) {
        try {
            $j = Get-Content -LiteralPath $f -Raw -Encoding UTF8 | ConvertFrom-Json
            if (-not $j.DisplayName -or -not $j.InstallLocation) { continue }
            if (-not [IO.Directory]::Exists($j.InstallLocation)) { continue }
            $size = [long]$j.InstallSize
            if ($size -le 0) { $size = Get-TreeSize $j.InstallLocation }
            $it = New-ScanItem 'games' $j.DisplayName $j.AppName 'epic' $size "Epic Games · $($j.InstallLocation)"; $it.Folder = $j.InstallLocation; $it
        } catch {}
    }
}

function Get-InstalledPrograms {
    $keys = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $seen = @{}
    foreach ($e in (Get-ItemProperty $keys -ErrorAction SilentlyContinue)) {
        $name = $e.DisplayName
        $un = $e.UninstallString
        if (-not $name -or -not $un) { continue }
        if ($e.SystemComponent -eq 1 -or $e.ParentKeyName -or $e.ReleaseType -match 'Update|Hotfix') { continue }
        if ($un -match 'steam://') { continue }            # jogos da Steam já aparecem em Jogos
        if ($seen.ContainsKey($name)) { continue }
        $seen[$name] = $true
        $size = 0L
        if ($e.EstimatedSize) { $size = [long]$e.EstimatedSize * 1KB }
        if ($size -lt 1MB) { continue }
        $parts = @()
        if ($e.Publisher) { $parts += $e.Publisher }
        if ($e.DisplayVersion) { $parts += "versão $($e.DisplayVersion)" }
        if ($name -match 'Visual C\+\+|\.NET|Runtime|Driver|Redistributable|WebView') { $parts += 'outros programas podem precisar dele' }
        $it = New-ScanItem 'programs' $name $un 'uninstall' $size ($parts -join ' · ')
        if ($e.InstallLocation -and [IO.Directory]::Exists($e.InstallLocation.Trim('"'))) { $it.Folder = $e.InstallLocation.Trim('"') }
        $it
    }
}

function Get-PersonalEntries($Category, [string]$Dir, $Report, $Title) {
    if (-not $Dir -or -not [IO.Directory]::Exists($Dir)) { return }
    $list = New-Object System.Collections.Generic.List[object]
    try {
        foreach ($e in (New-Object IO.DirectoryInfo $Dir).EnumerateFileSystemInfos()) {
            if ($e.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ($e.Attributes -band [IO.FileAttributes]::System) { continue }
            if ($e.Name -ieq 'desktop.ini') { continue }
            if (Test-ContainsApp $e.FullName) { continue }   # não lista a pasta onde o Limpa PC está
            & $Report $Title $e.Name
            $size = Get-TreeSize $e.FullName
            if ($size -le 0) { continue }
            $isDir = [bool]($e.Attributes -band [IO.FileAttributes]::Directory)
            $what = if ($isDir) { 'Pasta' } else { 'Arquivo' }
            $list.Add((New-ScanItem $Category $e.Name $e.FullName 'trash' $size ("$what · modificado em " + $e.LastWriteTime.ToString("dd'/'MM'/'yyyy"))))
        }
    } catch {}
    $list | Sort-Object { $_.Size } -Descending | Select-Object -First 80
}

# Manda um arquivo ou pasta para a Lixeira (dá para recuperar)
function Move-ToRecycleBin([string]$Path, $R) {
    if (-not (Test-SafePath $Path $false)) { $R.Error = "Caminho protegido: $Path"; return }
    Add-Type -AssemblyName Microsoft.VisualBasic
    $size = Get-TreeSize $Path
    try {
        if ([IO.Directory]::Exists($Path)) {
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($Path, 'OnlyErrorDialogs', 'SendToRecycleBin')
        } elseif ([IO.File]::Exists($Path)) {
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($Path, 'OnlyErrorDialogs', 'SendToRecycleBin')
        } else { return }
        $R.Trashed += $size
    } catch { $R.Failed++; $R.Error = $_.Exception.Message }
}

function Invoke-Uninstaller([string]$Cmd, [string]$Name, $R) {
    $before = (New-Object IO.DriveInfo $env:SystemDrive).AvailableFreeSpace
    $c = $Cmd.Trim()
    if ($c -match '(?i)msiexec(\.exe)?\s+/I\s*(\{[0-9A-F-]+\})') { $c = "MsiExec.exe /X$($Matches[2])" }
    $p = Start-Process cmd.exe -ArgumentList @('/c', "`"$c`"") -WindowStyle Hidden -PassThru
    $p.WaitForExit()
    $after = (New-Object IO.DriveInfo $env:SystemDrive).AvailableFreeSpace
    $R.Freed = [math]::Max(0, $after - $before)
    $R.Note = "Desinstalador de $Name aberto. Se ele continuar em outra janela, termine por lá."
}

# Nunca apaga a raiz de um disco nem pastas importantes inteiras.
function Test-SafePath([string]$Path, [bool]$ContentsOnly) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    if (-not [IO.Path]::IsPathRooted($Path)) { return $false }
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    if ($full.Length -le 3) { return $false }
    $protected = @(
        $env:SystemRoot, $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData,
        $env:USERPROFILE, $env:LOCALAPPDATA, $env:APPDATA,
        [Environment]::GetFolderPath('MyDocuments'), [Environment]::GetFolderPath('Desktop'),
        [Environment]::GetFolderPath('MyPictures'), [Environment]::GetFolderPath('MyVideos'),
        [Environment]::GetFolderPath('MyMusic'), (Get-DownloadsPath)
    ) | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\') }
    foreach ($p in $protected) {
        if ($full -ieq $p) { return $false }
    }
    if (Test-ContainsApp $full) { return $false }   # nunca apaga o próprio Limpa PC
    return $true
}

# Apaga arquivo por arquivo; o que estiver em uso é pulado e contado.
# Atalhos de pasta (junctions/symlinks) são removidos sem entrar neles.
function Remove-TreeSafe([string]$Path, [bool]$ContentsOnly, $R) {
    if (-not (Test-SafePath $Path $ContentsOnly)) { $R.Error = "Caminho protegido, não foi apagado: $Path"; return }
    if ([IO.File]::Exists($Path)) {
        try {
            $fi = New-Object IO.FileInfo $Path
            $len = $fi.Length
            if ($fi.IsReadOnly) { $fi.IsReadOnly = $false }
            $fi.Delete(); $R.Freed += $len
        } catch { $R.Failed++ }
        return
    }
    if (-not [IO.Directory]::Exists($Path)) { return }
    $root = New-Object IO.DirectoryInfo $Path
    if ($root.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        if (-not $ContentsOnly) { try { [IO.Directory]::Delete($Path, $false) } catch { $R.Failed++ } }
        return
    }
    $dirs = New-Object System.Collections.Generic.List[string]
    $stack = New-Object System.Collections.Stack
    $stack.Push($root)
    while ($stack.Count -gt 0) {
        $d = $stack.Pop()
        try { $files = $d.GetFiles() } catch { $R.Failed++; continue }
        foreach ($f in $files) {
            try {
                $len = $f.Length
                if ($f.IsReadOnly) { $f.IsReadOnly = $false }
                $f.Delete(); $R.Freed += $len
            } catch { $R.Failed++ }
        }
        try { $subs = $d.GetDirectories() } catch { $subs = @() }
        foreach ($s in $subs) {
            if ($s.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                try { [IO.Directory]::Delete($s.FullName, $false) } catch { $R.Failed++ }
            } else {
                $dirs.Add($s.FullName); $stack.Push($s)
            }
        }
    }
    for ($i = $dirs.Count - 1; $i -ge 0; $i--) { Remove-DirIfEmpty $dirs[$i] | Out-Null }
    if (-not $ContentsOnly) { Remove-DirIfEmpty $Path | Out-Null }
}

# Apaga a pasta se estiver vazia (tira "somente leitura"/"oculto" antes, senão o Windows recusa)
function Remove-DirIfEmpty([string]$Dir) {
    try {
        if (-not [IO.Directory]::Exists($Dir)) { return $true }
        $e = [IO.Directory]::EnumerateFileSystemEntries($Dir).GetEnumerator()
        if ($e.MoveNext()) { return $false }
        $di = New-Object IO.DirectoryInfo $Dir
        if ($di.Attributes -band ([IO.FileAttributes]::ReadOnly -bor [IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System)) { $di.Attributes = [IO.FileAttributes]::Directory }
        $di.Delete()
        return $true
    } catch { return $false }
}

# Depois de apagar algo, sobe pelas pastas de cima apagando as que ficaram vazias.
# Para na raiz do disco e nas pastas protegidas (Documentos, Downloads, Windows...).
function Remove-EmptyParents([string]$Path) {
    try { $p = [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($Path).TrimEnd('\')) } catch { return }
    while ($p -and (Test-SafePath $p $false)) {
        if (-not (Remove-DirIfEmpty $p)) { return }
        $p = [IO.Path]::GetDirectoryName($p)
    }
}

function Invoke-CleanItem([string]$Kind, [string]$Path, [string]$Name = '', [long]$Size = 0) {
    $r = @{ Freed = 0L; Trashed = 0L; Failed = 0; Error = $null; Note = $null }
    try {
        switch ($Kind) {
            'entry'     { Remove-TreeSafe $Path $false $r; Remove-EmptyParents $Path }
            'contents'  { Remove-TreeSafe $Path $true $r }
            'trash'     { Move-ToRecycleBin $Path $r; Remove-EmptyParents $Path }
            'uninstall' { Invoke-Uninstaller $Path $Name $r }
            'steam' {
                Start-Process "steam://uninstall/$Path"
                $r.Note = "Pedi para a Steam desinstalar $Name. Confirme na janela da Steam."
            }
            'epic' {
                Start-Process 'com.epicgames.launcher://store/library'
                $r.Note = "Abri a Epic Games para desinstalar $Name. Na Biblioteca, clique nos três pontinhos do jogo e em Desinstalar."
            }
            'recycle'  {
                $before = Get-RecycleSize
                try { Clear-RecycleBin -Force -Confirm:$false -ErrorAction Stop } catch { Invoke-EmptyRecycleApi }
                $r.Freed = [math]::Max(0, $before - (Get-RecycleSize))
            }
            'multi' {
                # vários arquivos/pastas de uma vez (um por linha)
                foreach ($p in ($Path -split "`n")) { if ($p.Trim()) { Remove-TreeSafe $p.Trim() $false $r; Remove-EmptyParents $p.Trim() } }
            }
            'adb-uninstall' {
                $serial, $pkg = $Path -split '\|', 2
                $o = Invoke-Adb @('-s', $serial, 'uninstall', $pkg) 120
                if ($o -match 'Success') { $r.Freed = $Size } else { $r.Failed++; $r.Error = "${Name}: " + $(if ($o) { ($o.Trim() -split "`n")[-1] } else { 'o celular não respondeu (a Depuração USB está ligada?)' }) }
            }
            'mtp' { Remove-PhoneItems @($Path -split "`n" | Where-Object { $_.Trim() }) $r $Size }
            'drive-recycle' {
                $bin = Get-DriveRecycleFolder $Path
                $before = Get-TreeSize $bin
                Invoke-EmptyRecycleApi $Path
                $r.Freed = [math]::Max(0, $before - (Get-TreeSize $bin))
            }
            'dism' {
                $before = (New-Object IO.DriveInfo $env:SystemDrive).AvailableFreeSpace
                $null = & dism.exe /Online /Cleanup-Image /StartComponentCleanup 2>&1
                if ($LASTEXITCODE -ne 0) { $r.Error = "A limpeza de componentes terminou com o código $LASTEXITCODE" }
                $after = (New-Object IO.DriveInfo $env:SystemDrive).AvailableFreeSpace
                $r.Freed = [math]::Max(0, $after - $before)
            }
            default { $r.Error = "Tipo desconhecido: $Kind" }
        }
    } catch { $r.Error = $_.Exception.Message }
    return $r
}
