"""꺾인 배전함. 모서리의 선별기 코어에서 두 배전반으로 전력을 나눈다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import cos, sin, radians
from kit import CONCRETE, CONCRETE_D, GRAPHITE, INK, SHELL, SHELL_D, TEAL, box, export, mat, node
from home._facility import lathe
from home._salvage import casting

body = node("Body")
for x, z in ((-.6, -.6), (-.6, .6), (.6, .6)):
    casting(body, [(0, 1.1, 1.1, .15, CONCRETE_D), (.107, 1.1, 1.1, .15, CONCRETE),
                   (.21, 1.008, 1.008, .14, GRAPHITE), (.246, .948, .948, .126, None)], x, z)

# x축의 배전반을 기준으로 두 번째는 시계 반대 방향으로 돌린다.
for turn in (False, True):
    def panel(w, h, d, u, y, v, color, bevel=.02, glow=0):
        pos = (-.6+v, y, .6-u) if turn else (-.6+u, y, .6+v)
        box(body, (w, h, d), pos, color, glow, bevel, rot=(0, 90 if turn else 0, 0))

    panel(.68, .776, .549, .589, .635, 0, GRAPHITE, .071)
    panel(.917, .937, .822, 1.182, .692, 0, SHELL_D, .08)
    panel(.939, .134, .873, 1.182, 1.168, 0, GRAPHITE, .04)
    panel(.937, .153, .864, 1.182, 1.275, 0, SHELL, .045)
    for s in (-1, 1):
        panel(.691, .618, .086, 1.182, .734, s*.413, GRAPHITE, .024)
        panel(.429, .072, .057, 1.182, .904, s*.443, TEAL, 0, 1.2)
    for i in (-1, 0, 1):
        panel(.106, .109, .514, 1.303+i*.176, 1.369, 0, SHELL_D, 0)

lathe(body, (-.6, 0, .6), [
    (.218, .522, GRAPHITE), (.366, .522, INK), (.418, .48, SHELL_D),
    (.552, .48, SHELL), (.968, .402, INK), (1.059, .402, GRAPHITE),
    (1.116, .497, SHELL_D), (1.223, .497, SHELL), (1.284, .433, GRAPHITE),
    (1.284, .36, SHELL), (1.345, .334, INK), (1.295, .279, None)], sides=16)
core = lathe(body, (-.6, 1.4, .6), [
    (.299*sin(radians(a)), .299*cos(radians(a)), TEAL)
    for a in (-29, -12, 5, 22, 39, 56, 73, 85)], sides=20)
core.data.materials[0] = mat(TEAL, glow=1.8)
for s in (-1, 1):
    box(body, (.136, .178, .779), (-.6+s*.407, 1.277, .6), GRAPHITE, bevel=.032)
    box(body, (.087, .079, .651), (-.6+s*.407, 1.376, .6), SHELL, bevel=.019)
export("home/dynamo_l")
