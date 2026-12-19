param([string]$GameDir, [string]$CacheDir = "$env:LOCALAPPDATA\GModAfterglow\Downloads", [switch]$Yes)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Find-Game {
    $steam = Get-ItemPropertyValue 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction SilentlyContinue
    if ($steam) {
        $roots = @($steam)
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($line in Get-Content -LiteralPath $vdf -Encoding UTF8) {
                if ($line -match '^\s*"path"\s+"([^"]+)"') { $roots += $Matches[1].Replace('\\','\') }
            }
        }
        foreach ($root in ($roots | Select-Object -Unique)) {
            $dir = Join-Path $root 'steamapps\common\GarrysMod'
            if (Test-Path -LiteralPath "$dir\gmod_win64.exe") { return $dir }
        }
    }
    return (Read-Host 'Path to GarrysMod (contains gmod_win64.exe)').Trim('"')
}

function Assert-Closed {
    if (Get-Process -Name gmod,gmod_win64 -ErrorAction SilentlyContinue) { throw 'Close Garrys Mod before continuing.' }
}
function Assert-Publisher($file,$company) {
    $sig = Get-AuthenticodeSignature -LiteralPath $file
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch $company) {
        throw "Unexpected signature: $file"
    }
}
function Digest($file) { (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash }
function Get-Package($name,$url,$hash) {
    Write-Host "STEP $name"
    $path = Join-Path $CacheDir "$name-$hash.zip"
    if (!(Test-Path -LiteralPath $path)) {
        Write-Host "Downloading $name from $url"
        $part = "$path.part"
        & "$env:SystemRoot\System32\curl.exe" -fsSL --retry 3 --proto '=https' --proto-redir '=https' -o $part $url
        if ($LASTEXITCODE -ne 0) { throw "Download failed: $name" }
        if ((Digest $part) -ne $hash) { throw "Unexpected download: $name. No installation performed." }
        [IO.File]::Move($part,$path)
    } elseif ((Digest $path) -ne $hash) { throw "Bad cached file. Remove $path and retry." }
    Write-Host "Verified $name"
    return $path
}
function Expand-Selected($zipPath,$kind) {
    $zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
        foreach ($entry in $zip.Entries) {
            $n = $entry.FullName.Replace('\','/')
            if ($n.EndsWith('/')) { continue }
            $rel = $null
            if ($kind -eq 'source') {
                if ($n -eq 'x64/shaderapidx9.dll') { $rel='bin/win64/shaderapidx9.dll' }
                elseif ($n.StartsWith('openremix/')) { $rel="bin/win64/$n" }
            } elseif ($kind -eq 'opti') {
                if ($n -eq 'OptiScaler.dll') { $rel='winmm.dll' }
                elseif ($n -eq 'OptiScaler.ini' -or $n.StartsWith('OptiScaler/')) { $rel=$n }
            } elseif ($n -eq 'dlss5-wow-sidecar/runtimes/latest/nvngx_dlssnr.dll') { $rel='nvngx_dlssnr.dll' }
            if (!$rel) { continue }
            if ($rel -match '[:]|(^|/)\.{1,2}(/|$)') { throw 'Invalid archive path' }
            $dest = [IO.Path]::GetFullPath((Join-Path $stage $rel))
            if (!$dest.StartsWith("$stage\",[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid archive path' }
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$dest,$false)
        }
    } finally { $zip.Dispose() }
}

function Set-Options($path) {
    $options = @{
        'Upscalers.VulkanUpscaler'='dlss'; 'Inputs.EnableDlssInputs'='true'
        'Inputs.EnableXeSSInputs'='false'; 'Inputs.EnableFsr2Inputs'='false'
        'Inputs.EnableFsr3Inputs'='false'; 'Inputs.EnableFfxInputs'='false'
        'Spoofing.Vulkan'='false'; 'Spoofing.VulkanExtensionSpoofing'='false'
        'DlssNr.Preset'='2'; 'DlssNr.SpatialCompression'='true'
    }
    foreach ($line in Get-Content -LiteralPath "$PSScriptRoot\profiles\OptiScaler.example.ini") {
        if ($line -match '^(\w+)=(.+)$') { $options["DlssNr.$($Matches[1])"]=$Matches[2] }
    }
    $section=''
    $lines=foreach ($line in [IO.File]::ReadAllLines($path)) {
        if ($line -match '^\s*\[([^\]]+)\]') { $section=$Matches[1] }
        if ($line -match '^(\w+)\s*=') {
            $key="$section.$($Matches[1])"
            if ($options.ContainsKey($key)) {
                $line=$Matches[1]+'='+$options[$key]
                $options.Remove($key)
            }
        }
        $line
    }
    if ($options.Count) { throw "Unknown OptiScaler format: $($options.Keys -join ', ')" }
    [IO.File]::WriteAllLines($path,[string[]]$lines,(New-Object Text.UTF8Encoding($false)))
}

if (!$GameDir) { $GameDir = Find-Game }
$GameDir = (Get-Item -LiteralPath $GameDir).FullName
$CacheDir = [IO.Path]::GetFullPath($CacheDir)
if ($CacheDir.StartsWith("$GameDir\",[StringComparison]::OrdinalIgnoreCase) -or $CacheDir -eq $GameDir) {
    throw 'Keep the download cache outside the game folder.'
}
Assert-Closed
$api = 'bin\win64\shaderapidx9.dll'
$orig = 'bin\win64\shaderapidx9_orig.dll'
$items = @('bin\win64\openremix','OptiScaler','OptiScaler.ini','nvngx_dlssnr.dll','openremix','winmm.dll','Afterglow')
if (!(Test-Path -LiteralPath "$GameDir\gmod_win64.exe" -PathType Leaf)) { throw '64-bit Garrys Mod is required.' }
foreach ($name in ($items + @($orig,"$api.remix-off",'winmm.dll.optiscaler-off','OptiScaler.dll','dxgi.dll','d3d9.dll','bin\win64\d3d9.dll'))) {
    if (Test-Path -LiteralPath "$GameDir\$name") { throw "Existing file or mod: $name. Refusing to overwrite." }
}
Assert-Publisher "$GameDir\$api" 'CN=Facepunch Studios Ltd,'
$stock=Digest "$GameDir\$api"
Write-Host "GMod Afterglow - experimental RTX 50 setup for local single-player"
Write-Host "Target: $GameDir"
$gpu = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
if (!($gpu -match 'RTX 50\d\d')) {
    Write-Warning "No RTX 50 detected. This NVIDIA runtime may not work. Detected: $($gpu -join ', ')"
}
Write-Host "Downloads about 1.83 GB from GitHub: SourcePT + OpenRemix, OptiScaler NR,"
Write-Host "and the NVIDIA-signed NR runtime from a third-party WoW sidecar archive."
Write-Host "Use a compatible NVIDIA driver. Do not use on anti-cheat servers."
if (!$Yes -and (Read-Host 'Install? [y/N]') -notin @('y','yes')) { return }
[void][IO.Directory]::CreateDirectory($CacheDir)
$sourceUrl='https://github.com/sambow23/SourcePT/releases/download/nightly-bundle/sourcept.zip'
$sourceHash='a1f237d794888535adee2793f1b2991ad3c214db56fac70cf697ea6e8ee6f13e'
if (!(Test-Path -LiteralPath "$CacheDir\SourcePT-$sourceHash.zip")) {
    $release=Invoke-RestMethod 'https://api.github.com/repos/sambow23/SourcePT/releases/tags/nightly-bundle'
    $asset=$release.assets | Where-Object { $_.browser_download_url -eq $sourceUrl }
    if ($asset.digest -notmatch '^sha256:[0-9a-f]{64}$') { throw 'No SourcePT digest' }
    $latest=$asset.digest.Substring(7)
    if ($latest -ne $sourceHash) {
        Write-Warning "SourcePT nightly has changed. Untested upstream SHA256: $latest"
        if ($Yes -or (Read-Host 'Use this untested nightly? [y/N]') -notin @('y','yes')) { throw 'Nightly changed.' }
        $sourceHash=$latest
    }
}
$src=Get-Package SourcePT $sourceUrl $sourceHash
$opti=Get-Package OptiScaler 'https://github.com/wilsjo2/OptiScaler-DLSSNR-PreSR-Multipass/releases/download/v0.10.3.3/OptiScaler-NR-v0.10.3.3.zip' '20074ab0efe88ba5b4de1e87d2b70d032385a64ac60183a4dc9d2c1fe74dda99'
$nr=Get-Package Runtime 'https://github.com/xilla420/dlss5-wow-sidecar/releases/download/v0.7.0/dlss5-wow-sidecar-v0.7.0.zip' 'e788f7a199f0d51cf83b67c3caffd7e3fd0ff0b8ef33ec1d8f78877cb347ed6c'

$stage=Join-Path $GameDir ('.afterglow-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($stage)
$done=New-Object 'System.Collections.Generic.Stack[string]'
$keep=$false
try {
    Write-Host 'Preparing files...'
    Write-Host "STEP unpack-source"
    Expand-Selected $src source
    Write-Host "STEP unpack-opti"
    Expand-Selected $opti opti
    Write-Host "STEP unpack-nr"
    Expand-Selected $nr nr
    if ((Digest "$stage\nvngx_dlssnr.dll") -ne '2bc19bc09a7b89dd44f73e2ac0108fcc586e2154bdd0830f242f4f040e28789f') { throw 'Unknown NR runtime' }
    Assert-Publisher "$stage\nvngx_dlssnr.dll" 'CN=NVIDIA Corporation,'
    foreach ($file in @('bin\win64\openremix\remix.dll','bin\win64\openremix\dlss\310.9.1\nvngx_dlss.dll','bin\win64\openremix\dlss\310.9.1\nvngx_dlssd.dll')) {
        if (!(Test-Path -LiteralPath "$stage\$file" -PathType Leaf)) { throw "Missing $file" }
    }
    Write-Host "STEP configure"
    Set-Options "$stage\OptiScaler.ini"
    [void][IO.Directory]::CreateDirectory("$stage\openremix\profiles")
    [void][IO.Directory]::CreateDirectory("$stage\Afterglow")
    foreach ($p in 'Max-Base','Max-FG2') { Copy-Item -LiteralPath "$PSScriptRoot\profiles\$p.conf" -Destination "$stage\openremix\profiles" }
    'lastProfile = Max-Base' | Set-Content -LiteralPath "$stage\openremix\state.conf" -Encoding ASCII
    foreach ($f in 'Switch.ps1','GMod-Classic.cmd','GMod-RTX.cmd') { Copy-Item -LiteralPath "$PSScriptRoot\$f" -Destination "$stage\Afterglow" }
    $mod=Digest "$stage\$api"
    $opt=Digest "$stage\winmm.dll"
    @{stock=$stock;mod=$mod;opt=$opt;source=$sourceHash} | ConvertTo-Json | Set-Content -LiteralPath "$stage\Afterglow\installed.json" -Encoding ASCII
    @('[InternetShortcut]','URL=steam://run/4000//-nod3d9ex/') | Set-Content -LiteralPath "$stage\Afterglow\Play.url" -Encoding ASCII
    Assert-Closed
    if ((Digest "$GameDir\$api") -ne $stock) { throw 'Game changed during setup' }
    Write-Host "STEP apply"
    foreach ($item in $items) {
        if (Test-Path -LiteralPath "$GameDir\$item") { throw "Conflict: $item" }
        Move-Item -LiteralPath "$stage\$item" -Destination "$GameDir\$item"
        $done.Push($item)
    }
    [IO.File]::Replace("$stage\$api","$GameDir\$api","$GameDir\$orig")
} catch {
    $keep=$true
    if (!(Test-Path -LiteralPath "$GameDir\$orig") -and (Digest "$GameDir\$api") -eq $stock) {
        while ($done.Count) {
            $item=$done.Pop()
            Move-Item -LiteralPath "$GameDir\$item" -Destination "$stage\$item"
        }
        $keep=$false
    } else { Write-Warning "Check backup $GameDir\$orig and staging $stage before retrying." }
    throw
} finally {
    if (!$keep -and (Split-Path $stage -Parent) -eq $GameDir -and (Split-Path $stage -Leaf) -match '^\.afterglow-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}
Write-Host "Installed. Start from $GameDir\Afterglow\Play.url. Use GMod-Classic.cmd there to disable RTX."
