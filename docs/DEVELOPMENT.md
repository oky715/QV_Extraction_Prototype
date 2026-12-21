# 개발 노트

소스에서 실행하고, 수치를 바꾸고, 검사와 리소스 제작을 돌리는 방법이다.

## 실행

- `run.bat`을 더블클릭한다. Godot 위치가 다르면 환경 변수 `GODOT`에 exe 경로를 넣는다.
- 또는 Godot에서 이 폴더의 `project.godot`을 열고 F5를 누른다.

## PC 실행 파일 만들기

Godot 에디터의 `프로젝트 > 내보내기`에서 "Windows Desktop" 설정을 만들고 공식 4.7.2 내보내기 템플릿을 설치한다. `export_presets.cfg`는 PC마다 경로가 달라 저장소에 넣지 않는다.

```
godot --headless --path . --export-release "Windows Desktop" build/windows/QV_Extraction_Prototype.exe
build/windows/QV_Extraction_Prototype.exe --headless -- --test    내보낸 파일로 규칙 검사
```

`build/`는 Godot가 읽지 않는 폴더이고, 배포용 zip도 여기에 둔다.

## 조작

| 동작 | 터치 | PC |
|---|---|---|
| 이동 | 왼쪽 스틱 (살짝 밀면 조용히 걷기) | WASD (Shift 걷기) |
| 조준, 발사 | 오른쪽 스틱 (살짝 밀면 조준, 끝까지 밀면 발사) | 마우스, 왼쪽 버튼 |
| 구르기 | 구르기 | Space |
| 장전, 치료, 교체 | 버튼 | R, F, Q |
| 일시정지 | 위쪽 버튼 | Esc |

레일건은 누르고 있으면 충전되고, 손을 떼면 발사된다.
상자는 가까이 서 있으면 열린다.

## 거점 꾸미기

거점 마당은 12 × 12칸 격자다(한 칸 1.2 m). 왼쪽 위 `거점 꾸미기`를 누르면 격자가 보인다.

- 아래 목록에서 물건을 고르면 손에 들린다. 바닥을 누르면 그 자리에 놓이고, 이때 재료가 빠진다.
- 놓인 물건을 누르면 다시 집는다. `돌리기`는 90도 회전, `보관`은 창고에 넣기, `취소`는 제자리로.
- 시설 넷(작업대, 정비소, 약초밭, 창고)도 옮길 수 있지만 보관은 안 된다. 가운데 난로는 고정이다.
- 재료는 고철, 회로, 코어와 **해체한 기계의 부품**이다. 부품은 탈출해야 거점에 쌓이고, 죽으면 잃는다.
- 일부 물건은 맞는 시설에 변을 맞대 붙이면 효과가 난다. 선반은 창고(가방 +2, 세 개까지), 크레인은 정비소(최대 체력 +10),
  환풍기는 약초밭(구급낭 회복 +10), 발전기는 붙은 시설의 올리기 고철 -25%. 나머지는 장식이다.

PC에서는 마우스로 놓고, R로 돌리고, 오른쪽 버튼이나 Esc로 취소한다.

## 부위 조준

보스는 부위로 나뉘어 있다. 마우스 커서를 부위 위에 올리거나 스틱을 그 방향으로 기울이면 그 부위만 깎인다.
부위를 부수면 그 부위가 하던 공격이 사라진다. 산탄총은 부위를 고르지 못하는 대신 정면 방패를 가장 빨리 부순다.
다른 적에게 부위를 붙이려면 `data/enemies.json`에서 그 적에게 `parts` 목록을 넣는다. 모델과 공격 차단은 `scripts/enemy.gd`에서 이어 준다.

## 리소스 만들기 (Codex)

`request.bat`을 더블클릭하고 원하는 것을 적는다. 명령줄에서는 한 줄로 쓴다.

```
request.bat 파수병 모델을 만들어 줘
request.bat 산탄총 소리를 더 묵직하게
request.bat 다음
```

"다음"은 아직 없는 리소스 중 우선순위가 가장 높은 것을 만든다. 시작하기 전에 `_backup` 폴더에 지금 상태를 복사해 둔다.
여러 개를 차례로 맡길 때는 `_work\queue\list.txt`에 한 줄씩 `대기|리소스|요청`으로 적고 `queue.bat`을 실행한다.
사용 한도에 걸리면 풀리는 시각에 Windows 작업 예약을 걸고, 멈춘 것부터 스스로 이어서 한다.

```
queue.bat          시작하거나 이어서 하기
queue.bat 상태      어디까지 했는지와 다음 예약
queue.bat 취소      예약 지우기
```

줄 맨 앞을 `보류`로 바꾸면 건너뛰고, `대기`로 되돌리면 다시 만든다.

규격과 연결 방법은 `CODEX_RESOURCES.md`에 있다.

## 수치 바꾸기

코드를 고치지 않고 아래 파일만 바꾸면 된다.

- `data/weapons.json` 총기 6종
- `data/enemies.json` 기계 7종
- `data/rules.json` 레이드 규칙, 탈출구, 거점 비용
- `data/housing.json` 거점 격자, 시작 배치, 꾸미기 물건의 크기와 재료와 효과
- `data/map_yard.txt` 레이드 맵 (글자 한 칸이 2 m). 적 무리 사이는 소총 소리 24 m보다 벌리거나 벽을 둔다

## 검사

```
godot --headless --path . -- --test     규칙 검사
godot --headless --path . -- --ttk      총기별 처치 시간
godot --headless --path . -- --bot 10   봇 레이드
godot --headless --path . -- --pace 24  싸움 간격과 몰림 측정 (뒤에 novice를 붙이면 초보 봇)
godot --headless --path . -- --assets   리소스 규격 검사와 없는 목록
godot --path . --resolution 1280x720 -- --touch        터치 입력 검사
godot --path . --resolution 1280x720 -- --shots 폴더   화면 캡처
godot --path . --resolution 1280x720 -- --models 폴더  기획서용 적 모델 그림과 대표 행동 화면
```
