param([ValidateSet("Classic","RTX","Status")] [Parameter(Mandatory)][string]$Mode, [string]$GameDir)
$ErrorActionPreference="Stop"
if($Mode -ne "Status" -and (Get-Process -Name gmod,gmod_win64 -ErrorAction SilentlyContinue)){throw "Close Garry's Mod first."}
if (!$GameDir) {
    $GameDir = Split-Path $PSScriptRoot -Parent
    if (!(Test-Path -LiteralPath (Join-Path $GameDir 'gmod_win64.exe'))) {
        $GameDir = (Read-Host 'Full GarrysMod folder path').Trim('"')
    }
}
if (!(Test-Path -LiteralPath (Join-Path $GameDir 'gmod_win64.exe') -PathType Leaf)) {
    throw 'Select the GarrysMod directory containing gmod_win64.exe.'
}
Set-Location -LiteralPath $GameDir
$api="bin\win64\shaderapidx9.dll"
$orig="bin\win64\shaderapidx9_orig.dll"
$proxy="$api.remix-off"
$loader="winmm.dll"
$off="$loader.optiscaler-off"
function Confirm-FileHash($path,$expected){
 if((Get-FileHash -LiteralPath $path).Hash -ne $expected){throw "File changed: $path. Check for updates before switching."}
}
$stock="81D05BE4DBA509AD9686A279B59509326AB9EFB837792961B75D8557BBCEF373"
$mod="D8EBB7B94842778182FEFDFA572F4A33866C05087017461D55342C494E343CF5"
$opt="AB4723A80A1A96986B16185DE816DB7171DC7BE967A9E77D04FDB6E4AAE71186"
$record=Join-Path $GameDir 'Afterglow\installed.json'
if (Test-Path -LiteralPath $record) {
    $manifest=Get-Content -LiteralPath $record -Raw | ConvertFrom-Json
    foreach ($key in 'stock','mod','opt') {
        if ($manifest.$key -notmatch '^[0-9a-f]{64}$') { throw 'Invalid installation record' }
    }
    $stock=$manifest.stock
    $mod=$manifest.mod
    $opt=$manifest.opt
}
Confirm-FileHash $orig $stock
if(Test-Path $proxy){
 Confirm-FileHash $api $stock
 Confirm-FileHash $proxy $mod
 Confirm-FileHash $off $opt
 if(Test-Path $loader){throw "Unexpected loader"}
 if($Mode -eq "Status"){ Write-Output "MODE Classic"; return }
 if($Mode -eq "RTX"){
  if(Test-Path "$api.stock-copy"){throw "Unexpected stock copy"}
  Move-Item $off $loader
  try { [IO.File]::Replace((Resolve-Path $proxy).Path,(Resolve-Path $api).Path,(Join-Path $pwd "$api.stock-copy")) }
  catch {Move-Item $loader $off; throw}
  Confirm-FileHash "$api.stock-copy" $stock
  Remove-Item -LiteralPath "$api.stock-copy"
 }
}else{
 Confirm-FileHash $api $mod
 Confirm-FileHash $loader $opt
 if(Test-Path $off){throw "Unexpected backup"}
 if($Mode -eq "Status"){ Write-Output "MODE RTX"; return }
 if($Mode -eq "Classic"){
  $tmp="$api.switching"
  if(Test-Path $tmp){throw "Unexpected temp file"}
  Copy-Item $orig $tmp
  Confirm-FileHash $tmp $stock
  Move-Item $loader $off
  try { [IO.File]::Replace((Resolve-Path $tmp).Path,(Resolve-Path $api).Path,(Join-Path $pwd $proxy)) }
  catch {Move-Item $off $loader; throw}
 }
}
if($Mode -eq "Classic"){Confirm-FileHash $api $stock; Confirm-FileHash $off $opt; Confirm-FileHash $proxy $mod}
else {Confirm-FileHash $api $mod; Confirm-FileHash $loader $opt}
Write-Host "GMod $Mode ready. Launch from Steam."
