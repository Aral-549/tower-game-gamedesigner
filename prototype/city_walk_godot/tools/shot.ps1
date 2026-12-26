# Windowed screenshot run. Prints error/warning lines from the run.
# Usage: powershell -File tools/shot.ps1 <out.png> [extra args after --]
param([string]$out, [Parameter(ValueFromRemainingArguments = $true)] $rest)
$g = "C:\Users\h3r0\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe"
$root = Split-Path $PSScriptRoot -Parent
$log = & $g --path $root -- "--shot=$out" @rest 2>&1 | ForEach-Object { "$_" }
$log | Where-Object { $_ -match 'ERROR|WARNING|error|SHOT' } | Select-Object -First 40
