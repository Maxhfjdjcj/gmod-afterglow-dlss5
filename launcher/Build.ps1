param([string]$OutFile = "$PSScriptRoot\GMod-Afterglow.exe")
$ErrorActionPreference='Stop'
$OutFile=[IO.Path]::GetFullPath($OutFile)
$fw="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $refs=@('WindowsBase','PresentationCore','PresentationFramework') | ForEach-Object { "/r:$fw\WPF\$_.dll" }
    $embedded=@('Install.ps1','Switch.ps1','GMod-Classic.cmd','GMod-RTX.cmd','profiles/Max-Base.conf','profiles/Max-FG2.conf','profiles/OptiScaler.example.ini') | ForEach-Object { "/resource:$($_.Replace('/','\')),$_" }
    & "$fw\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/out:$OutFile" /win32icon:launcher\Afterglow.ico /resource:launcher\Main.xaml,Main.xaml /r:System.Xaml.dll /r:System.Windows.Forms.dll $refs $embedded launcher\App.cs
    if($LASTEXITCODE){throw 'Build failed'}
}finally{Pop-Location}
