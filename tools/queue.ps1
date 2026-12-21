# 적어 둔 요청을 하나씩 Codex에 맡긴다.
#   queue.bat            이어서 하기
#   queue.bat 상태        지금 어디까지 했는지
#   queue.bat 취소        걸어 둔 예약 지우기
# 목록: _work\queue\list.txt   한 줄에  상태|리소스|요청   (리소스는 쉼표로 여럿을 적을 수 있다)
#   상태: 대기, 작업중, 이어하기, 완료, 확인필요, 보류(건너뛴다)
# 사용 한도에 걸리면 풀리는 시각에 Windows 작업 예약을 걸고 끝난다. 예약이 이 파일을 다시 부른다.
param([string]$Job = '')
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$dir = "$root\_work\queue"
New-Item -ItemType Directory -Force $dir | Out-Null
$file = "$dir\list.txt"
$history = "$dir\log.txt"
$taskName = if ($env:QUEUE_TASK) { $env:QUEUE_TASK } else { 'Scrapline Codex Queue' }
$utf8 = New-Object Text.UTF8Encoding $false

function Write-Note([string]$s) {
    $line = (Get-Date -Format 'MM-dd HH:mm') + "  $s"
    $line
    [IO.File]::AppendAllText($history, $line + "`r`n", $utf8)
}
function Read-List { @([IO.File]::ReadAllLines($file, $utf8) | Where-Object { $_.Split('|').Count -ge 3 }) }
function Set-State([string]$id, [string]$state) {
    $out = foreach ($l in Read-List) { $p = $l.Split('|', 3); if ($p[1] -eq $id) { "$state|$($p[1])|$($p[2])" } else { $l } }
    [IO.File]::WriteAllLines($file, [string[]]@($out), $utf8)
}
function Remove-Plan { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue }

# "try again at 2:25 PM", "at Dec 21st, 2026 2:25 PM", "in 2 hours 5 minutes"를 읽는다. 못 읽으면 30분 뒤.
function Get-ResetTime([string]$text) {
    $now = Get-Date
    $at = [datetime]::MinValue
    if ($text -match 'try again at ([^\r\n]+?)\.?\s*(\r|\n|$)') {
        $s = $Matches[1] -replace '(\d)(st|nd|rd|th)\b', '$1'
        if ([datetime]::TryParse($s, [Globalization.CultureInfo]'en-US', 'None', [ref]$at)) {
            if ($at -lt $now.AddMinutes(-5) -and $s -notmatch '[A-Za-z]{3,}') { $at = $at.AddDays(1) }
            if ($at -lt $now) { $at = $now }
            return $at.AddMinutes(2)
        }
    }
    if ($text -match 'try again in ([^\r\n]+)') {
        $s = $Matches[1]; $at = $now
        if ($s -match '(\d+)\s*d') { $at = $at.AddDays([int]$Matches[1]) }
        if ($s -match '(\d+)\s*h') { $at = $at.AddHours([int]$Matches[1]) }
        if ($s -match '(\d+)\s*m') { $at = $at.AddMinutes([int]$Matches[1]) }
        if ($at -gt $now) { return $at.AddMinutes(2) }
    }
    $now.AddMinutes(30)
}
function Add-Plan([datetime]$at) {
    $arg = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Minimized -File `"$PSCommandPath`""
    $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arg -WorkingDirectory $root
    $t = New-ScheduledTaskTrigger -Once -At $at
    $o = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 12)
    Register-ScheduledTask -TaskName $taskName -Action $a -Trigger $t -Settings $o -Description '스크랩라인 리소스 요청을 이어서 한다' -Force -ErrorAction Stop | Out-Null
}

if ($Job -eq '상태') {
    Read-List | ForEach-Object { $p = $_.Split('|', 3); '{0,-6} {1}' -f $p[0], $p[1] }
    $t = Get-ScheduledTaskInfo -TaskName $taskName -ErrorAction SilentlyContinue
    if ($t -and $t.NextRunTime) { '다음 예약: ' + $t.NextRunTime.ToString('MM-dd HH:mm') } else { '예약 없음' }
    exit 0
}
if ($Job -eq '취소') { Remove-Plan; '예약을 지웠다.'; exit 0 }

# 두 곳에서 동시에 돌지 않게 한다.
$lock = New-Object Threading.Mutex $false, "Local\$($taskName -replace '\W', '')"
$mine = $false
try { $mine = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mine = $true }
if (-not $mine) { '이미 작업 중이다.'; exit 0 }
Remove-Plan

$tried = @{}
while ($true) {
    $next = Read-List | Where-Object { $_.Split('|')[0] -in '대기', '작업중', '이어하기' } | Select-Object -First 1
    if (-not $next) { Write-Note '모두 끝났다.'; exit 0 }
    $state, $id, $ask = $next.Split('|', 3)
    if ($state -ne '대기') { $ask += ' 앞서 중간에 멈춘 작업이니 이미 만든 파일을 살펴보고 이어서 끝내 줘.' }
    Set-State $id '작업중'
    Write-Note "시작  $id"
    $name = ($id.Split(',')[0].Trim()).Replace('/', '_')
    $p = Start-Process powershell -NoNewWindow -Wait -PassThru -RedirectStandardOutput "$dir\$name.out.txt" -RedirectStandardError "$dir\$name.err.txt" `
        -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\request.ps1`" `"$ask`""
    $log = [IO.File]::ReadAllText("$dir\$name.out.txt", $utf8) + "`n" + [IO.File]::ReadAllText("$dir\$name.err.txt", $utf8)
    $tail = $log.Substring([Math]::Max(0, $log.Length - 4000))

    if ($tail -match '(?m)^\s*ERROR: .*(usage limit|rate limit)') {
        $at = Get-ResetTime $tail
        Set-State $id '이어하기'
        Add-Plan $at
        Write-Note ("사용 한도. " + $at.ToString('MM-dd HH:mm') + " 에 $id 부터 이어서 한다.")
        exit 2
    }
    $check = (& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\run.ps1" assets $id) -join "`n"
    if ($p.ExitCode -eq 0 -and $check -match '통과 [1-9]\d*, 실패 0, 없음 0') {
        Copy-Item art_src\last_report.md "$dir\$name.report.md" -Force
        Set-State $id '완료'
        Write-Note "완료  $id"
        continue
    }
    $tried[$id] = 1 + [int]$tried[$id]
    if ($tried[$id] -lt 2) { Set-State $id '이어하기'; Write-Note "다시  $id"; continue }
    Set-State $id '확인필요'
    Write-Note "확인필요  $id"
    # 로그인이나 인터넷 문제라면 다음 것도 실패하므로 멈춘다.
    if ($p.ExitCode -ne 0) { Write-Note 'Codex가 답하지 않아 멈췄다.'; exit 1 }
}
