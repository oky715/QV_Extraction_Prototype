"""화물 승강기. 양쪽 가이드 레일 사이에 상승 방향을 칠했다."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import sqrt
from kit import AMBER, GRAPHITE, INK, SHELL, SHELL_D, box, export, node
from props._platform import plate, rim, square

body = node("Body")
plate(body, square(2.12), 0, .04, INK)
rim(body, square, 2.12, AMBER)
box(body, (2.5, .075, 3.5), (0, .0575, 0), SHELL_D, bevel=.02)
for s in (-1, 1):
    x = s*1.48
    box(body, (.38, .067, 2.95), (x, .055, 0), GRAPHITE, bevel=.018)
    box(body, (.14, .05, 2.44), (x, .07, 0), INK, bevel=.012)
    for z in (-1.26, 1.26):
        box(body, (.32, .065, .34), (x, .0875, z), SHELL, bevel=.018)
        box(body, (.55, .045, .095), (s*.82, .078, z), GRAPHITE, bevel=0)

# 지도에서 화면 위쪽은 -x, -z 방향이다. 중앙에는 게임이 안내등을 세운다.
for z in (-.75, .42):
    mark = [(-.73, z+.18), (-.73, z+.46), (0, z), (.73, z+.46), (.73, z+.18), (0, z-.28)]
    plate(body, [((u+v)/sqrt(2), (v-u)/sqrt(2)) for u, v in mark], .08, .101, AMBER)
export("props/exit_lift")
