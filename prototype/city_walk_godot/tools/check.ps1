# Headless check: import, then run 120 frames and print every error/warning line.
# Usage (from prototype/city_walk_godot):  powershell -File tools/check.ps1
$g = "C:\Users\h3r0\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe"
$root = Split-Path $PSScriptRoot -Parent
$out = & $g --headless --path $root --quit-after 120 2>&1 | ForEach-Object { "$_" }
$bad = $out | Where-Object { $_ -match 'ERROR|WARNING|error' }
$bad | Select-Object -First 40
"error/warning lines: $(@($bad).Count)"
