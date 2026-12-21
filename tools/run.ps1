# 검사와 화면 캡처.
#   tools\run.ps1 test            게임 규칙 검사
#   tools\run.ps1 assets [이름]    리소스 규격 검사와 없는 목록
#   tools\run.ps1 shots           실제 게임 화면을 art_src\preview\shots에 저장
param([ValidateSet('test', 'assets', 'shots')][string]$Job = 'assets', [string]$Name = '')
. "$PSScriptRoot\env.ps1"
$hide = 'root certificate store|get_system_ca_certificates'
if ($Job -eq 'shots') {
    $dir = "$root\art_src\preview\shots"
    New-Item -ItemType Directory -Force $dir | Out-Null
    & $godot --path . --resolution 1280x720 -- --shots $dir | Select-String -NotMatch $hide | Select-String 'ERROR|실패'
    "저장: $dir"
}
elseif ($Name) { & $godot --headless --path . -- "--$Job" $Name | Select-String -NotMatch $hide }
else { & $godot --headless --path . -- "--$Job" | Select-String -NotMatch $hide }
exit $LASTEXITCODE
