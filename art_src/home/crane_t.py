"""차체 크레인. 방패차의 궤도 사이로 정비 팔을 내린다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import cos, sin, tau
from kit import (CONCRETE, CONCRETE_D, GRAPHITE, HEAL, INK, MUSTARD,
                 SHELL, SHELL_D, box, cyl, export, node)
from home._facility import lathe, section
from home._salvage import casting, rounded

body = node("Body")
# 가로 세 칸은 궤도 차체, 위로 뻗은 한 칸은 회전축의 기초.
casting(body, [(0, 1.027, 1.466, .17, CONCRETE_D), (.153, 1.027, 1.466, .17, CONCRETE),
               (.29, .899, 1.332, .15, None)], z=-.403)
box(body, (3.245, .321, .82), (0, .312, .6), GRAPHITE, bevel=.073)
box(body, (1.235, .168, 1.04), (0, .504, .6), SHELL_D, bevel=.046)
for s in (-1, 1):
    x = s*1.155
    # 타원형 궤도 단면과 두 구동륜.
    belt = [(dx+.221*cos(tau*i/16), .221+.221*sin(tau*i/16))
            for dx, start in ((.334, -4), (-.334, 4)) for i in range(start, start+9)]
    section(body, [[(x+u, y, z) for u, y in reversed(belt)] for z in (.109, 1.084)], [INK])
    for t in (-1, 1):
        axle = (x+t*.334, .221, .6)
        cyl(body, .151, 1.028, axle, SHELL_D, axis="z", sides=10, bevel=0)
        cyl(body, .078, 1.087, axle, SHELL, axis="z", sides=8, bevel=0)
    box(body, (1.116, .247, 1.024), (x, .511, .6), MUSTARD, taper=(.91, .86), bevel=.071)
    for i in (-1, 0, 1):
        box(body, (.3, .067, .068), (x+.21*s, .617, .6+i*.128), GRAPHITE, bevel=0)

lathe(body, (0, 0, -.628), [
    (.26, .385, GRAPHITE), (.44, .385, SHELL_D), (.54, .29, INK),
    (.64, .29, MUSTARD), (.71, .245, MUSTARD), (2.23, .208, GRAPHITE),
    (2.32, .265, GRAPHITE), (2.59, .265, SHELL_D), (2.69, .194, None)])
box(body, (.371, .311, 2.084), (0, 2.595, -.028), MUSTARD, bevel=.065)
box(body, (.173, .906, .178), (0, 2.124, -.338), GRAPHITE, rot=(45, 0, 0))
box(body, (.437, .383, .344), (0, 2.56, .724), GRAPHITE, bevel=.062)
cyl(body, .135, .49, (0, 2.56, .724), SHELL, axis="x", sides=12, bevel=0)

# 수리공 손목의 두 축은 긴 보와 직교해 위에서 집게 양쪽이 다 보인다.
box(body, (.509, .24, .27), (0, 1.723, .724), SHELL_D, bevel=.055)
for s in (-1, 1):
    cyl(body, .041, .683, (s*.088, 2.075, .724), INK, sides=8, bevel=0)
    cyl(body, .142, .333, (s*.199, 1.71, .724), GRAPHITE, axis="z", bevel=0)
    cyl(body, .076, .364, (s*.199, 1.71, .724), SHELL_D, axis="z", sides=8, bevel=0)
    path = [(1.72, .19, .16, .21), (1.57, .27, .175, .228),
            (1.39, .293, .145, .189), (1.33, .276, .129, .15),
            (1.2, .23, .115, .134), (1.15, .211, .171, .209),
            (1.06, .201, .187, .201), (1.01, .187, .165, .17)]
    section(body, [[(s*dx+u, y, .724+v) for u, v in rounded(w, d, .039, 1)]
                   for y, dx, w, d in reversed(path)],
            [GRAPHITE, SHELL, GRAPHITE, INK, SHELL_D, SHELL, SHELL])
    box(body, (.149, .133, .164), (s*.159, .984, .724), HEAL,
        glow=.65, bevel=.037, rot=(0, 0, -s*27))
export("home/crane_t")
