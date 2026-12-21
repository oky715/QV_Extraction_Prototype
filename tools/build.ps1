# 리소스 하나를 만들고, 게임에 넣고, 규격 검사와 미리보기까지 한다.
#   powershell -ExecutionPolicy Bypass -File tools\build.ps1 foes/sentry
#   powershell -ExecutionPolicy Bypass -File tools\build.ps1 audio/hammer
#   powershell -ExecutionPolicy Bypass -File tools\build.ps1 ui/btn_dash
param([Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Id)
$ErrorActionPreference = 'Continue'
. "$PSScriptRoot\env.ps1"

$fail = 0
foreach ($i in $Id) {
    $i = $i.Replace('\', '/') -replace '^models/', ''
    $src = "art_src/$i.py"
    if ($i -like 'ui/*') { continue }
    if (-not (Test-Path $src)) { "원본이 없다: $src"; $fail = 1; continue }
    if ($i -like 'audio/*') { & $python $src }
    else { & $blender --background --factory-startup --python-exit-code 1 --python $src | Select-String -Pattern '저장:|Error|Traceback|File "' }
    if ($LASTEXITCODE -ne 0) { "만들기 실패: $i"; $fail = 1 }
}
& $godot --headless --path . --import | Select-String -Pattern 'ERROR' | Select-String -NotMatch 'root certificate store' | Select-Object -First 5
New-Item -ItemType Directory -Force art_src\preview | Out-Null
foreach ($i in $Id) {
    $i = $i.Replace('\', '/') -replace '^models/', ''
    $full = if ($i -match '^(audio|ui)/') { $i } else { "models/$i" }
    & $godot --headless --path . -- --assets $full | Select-String -Pattern '통과  |실패  |^ {6}'
    if ($LASTEXITCODE -ne 0) { $fail = 1 }
    if ($full -like 'models/*') {
        & $godot --path . --position 20,20 --resolution 320x180 -- --preview $full "$root\art_src\preview\$($i.Replace('/', '_')).png" | Select-String -Pattern '저장:|못했다|없다|실행한다'
    }
}
exit $fail
