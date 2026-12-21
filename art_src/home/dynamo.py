"""선별기 코어 발전기. 위를 향한 코어 소켓과 슬라이드 레일을 발전기 위에 고정했다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import cos, sin, radians
from kit import (CONCRETE, CONCRETE_D, GRAPHITE, INK, SHELL, SHELL_D, TEAL,
                 mat, box, node)
from home._facility import lathe
from home._salvage import casting, finish

body = node("Body")
casting(body, [
    (0, 2.09, 2.09, .36, CONCRETE_D), (.115, 2.09, 2.09, .36, CONCRETE),
    (.229, 1.95, 1.95, .32, GRAPHITE), (.242, 1.84, 1.84, .29, None)])
lathe(body, (0, 0, 0), [
    (.21, .868, GRAPHITE), (.352, .868, INK), (.425, .782, SHELL_D),
    (.557, .774, SHELL), (.911, .651, INK), (.992, .651, GRAPHITE),
    (1.062, .719, SHELL_D), (1.155, .719, SHELL), (1.214, .654, GRAPHITE),
    (1.214, .489, GRAPHITE), (1.301, .489, SHELL_D), (1.35, .416, SHELL),
    (1.35, .354, INK), (1.277, .32, None)], sides=20)
# 소켓에 묻힌 아래쪽을 줄이고, 보이는 반구를 촘촘하게 잇는다.
core = lathe(body, (0, 1.4, 0), [
    (.342*sin(radians(a)), .342*cos(radians(a)), TEAL)
    for a in (-29, -12, 5, 22, 39, 56, 73, 85)], sides=20)
core.data.materials[0] = mat(TEAL, glow=1.8)
for s in (-1, 1):
    box(body, (.213, .21, 1.235), (s*.531, 1.237, 0), GRAPHITE, bevel=.043)
    box(body, (.115, .077, 1.016), (s*.531, 1.344, 0), SHELL, bevel=.02)
    for t in (-1, 1):
        box(body, (.238, .17, .208), (s*.531, 1.32, .411*t), SHELL_D, bevel=.029)
    box(body, (.298, .679, .65), (s*.812, .561, .012), GRAPHITE,
        taper=(.81, .87), bevel=.057)
    for z in (-.17, 0, .17):
        box(body, (.24, .126, .081), (s*.818, .899, z), SHELL_D, bevel=0)

finish("dynamo")
