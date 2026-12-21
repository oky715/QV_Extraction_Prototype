# 도구 위치와 작업 폴더. build.ps1과 run.ps1이 함께 쓴다.
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$env:PYTHONIOENCODING = 'utf-8'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

$godot = $env:GODOT
if (-not $godot) { $godot = "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
$blender = $env:BLENDER
if (-not $blender) { $blender = "$env:ProgramFiles\Blender Foundation\Blender 4.5\blender.exe" }
$python = $env:PYTHON
if (-not $python) { $python = "$env:LOCALAPPDATA\Programs\Python\Python313\python.exe" }
foreach ($p in $godot, $blender, $python) { if (-not (Test-Path $p)) { "없음: $p"; exit 1 } }

# Codex의 격리 환경에서는 사용자 폴더에 쓸 수 없다. 설정과 캐시를 프로젝트 안에 둔다.
# 덕분에 플레이어의 저장 파일도 건드리지 않는다.
$work = "$root\_work"
foreach ($d in 'roaming', 'local', 'blender') { New-Item -ItemType Directory -Force "$work\$d" | Out-Null }
if (-not (Test-Path "$work\.gdignore")) { New-Item -ItemType File "$work\.gdignore" | Out-Null }
$env:APPDATA = "$work\roaming"
$env:LOCALAPPDATA = "$work\local"
$env:BLENDER_USER_RESOURCES = "$work\blender"
