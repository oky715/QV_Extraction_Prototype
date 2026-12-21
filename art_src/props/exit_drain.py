"""콘크리트 받침에 매립한 원형 배수로. 가로 받침 위에 세로 살을 얹는다."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import sqrt
from kit import CONCRETE_D, GRAPHITE, HEAL, INK, SHELL, SHELL_D, box, cyl, export, node
from props._platform import circle, plate, rim, square

body = node("Body")
plate(body, square(2.12), 0, .04, CONCRETE_D)
plate(body, circle(1.68), .02, .047, INK)
rim(body, circle, 2.04, HEAL)

# 양 끝은 원형 테두리 아래로 들어간다.
for i in range(-3, 4):
    offset = i*.42
    span = 2*sqrt(1.71**2 - offset*offset)
    box(body, (span, .055, .12), (0, .061, offset), SHELL_D, bevel=0)
    box(body, (.145, .062, span), (offset, .079, 0), SHELL_D, bevel=.015)

for x in (-1.7, 1.7):
    for z in (-1.7, 1.7):
        cyl(body, .17, .055, (x, .055, z), GRAPHITE, sides=8, bevel=0)
        cyl(body, .095, .05, (x, .077, z), SHELL, sides=6, bevel=0)
export("props/exit_drain")
