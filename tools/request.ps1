# Codex에 리소스 제작을 맡긴다. request.bat이 부른다.
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Text)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
[Console]::InputEncoding = [Text.Encoding]::UTF8
$OutputEncoding = New-Object Text.UTF8Encoding $false
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

if (-not (Get-Command codex -ErrorAction SilentlyContinue)) { 'codex 명령이 없다. Codex CLI를 먼저 설치한다.'; exit 1 }
$ask = ($Text -join ' ').Trim()
if (-not $ask) {
    '무엇을 만들까요? 예) 파수병 모델을 만들어 줘 / 산탄총 소리를 더 묵직하게 / 다음'
    $ask = (Read-Host '요청').Trim()
    if (-not $ask) { exit 0 }
}

# 되돌릴 수 있게 지금 상태를 먼저 복사해 둔다.
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$keep = "_backup\$stamp"
New-Item -ItemType Directory -Force $keep | Out-Null
if (-not (Test-Path _backup\.gdignore)) { New-Item -ItemType File _backup\.gdignore | Out-Null }
foreach ($d in 'assets', 'art_src', 'scripts', 'data', 'tools', 'tests') { Copy-Item -Recurse $d "$keep\$d" }
"백업: $keep"

$prompt = @"
CODEX_RESOURCES.md를 먼저 읽고 그 규칙대로 리소스를 만든다.

요청: $ask

끝나면 만든 파일, 규격 검사 결과, 미리보기를 보고 고친 점, 남은 문제를 한국어로 짧게 보고한다.
"@
$prompt | codex exec --skip-git-repo-check --sandbox workspace-write -C $root -o "art_src\last_report.md" -
$code = $LASTEXITCODE
''
if ($code -ne 0) {
    'Codex가 일을 끝내지 못했다. 위에 나온 이유를 확인한다. 사용 한도 문제라면 풀린 뒤 같은 요청을 다시 한다.'
    "되돌릴 때 쓸 백업: $keep"
    exit $code
}
"보고서: art_src\last_report.md"
"미리보기: art_src\preview"
"되돌릴 때 쓸 백업: $keep"
