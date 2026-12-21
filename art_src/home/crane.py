"""정비 크레인. 수리공의 양쪽 용접 팔을 안으로 모아 매달았다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import (CONCRETE, CONCRETE_D, GRAPHITE, HEAL, INK, MUSTARD,
                 SHELL, SHELL_D, box, cyl, node)
from home._facility import lathe, section
from home._salvage import casting, finish, rounded

body = node("Body")
# 주물 밑판에서 두 발을 내밀어 가운데에 정비 공간을 남긴다.
casting(body, [(0, 1.02, 2.06, .21, CONCRETE_D), (.14, 1.02, 2.06, .21, CONCRETE),
               (.29, .84, 1.84, .18, None)], x=-.59)
for s in (-1, 1):
    box(body, (1.86, .18, .257), (.186, .09, s*.78), GRAPHITE, bevel=.04)
    box(body, (.27, .201, .274), (.95, .102, s*.78), MUSTARD, bevel=.033)

axis = (-.61, 0, -.28)
lathe(body, axis, [
    (.26, .38, GRAPHITE), (.44, .38, SHELL_D), (.54, .29, INK),
    (.64, .29, MUSTARD), (.71, .245, MUSTARD), (2.23, .208, GRAPHITE),
    (2.32, .265, GRAPHITE), (2.59, .265, SHELL_D), (2.69, .194, None)])
box(body, (2.102, .311, .371), (.06, 2.595, -.28), MUSTARD, bevel=.065)
box(body, (.178, .918, .173), (-.32, 2.124, -.28), GRAPHITE, rot=(0, 0, -45))
box(body, (.342, .383, .437), (.824, 2.56, -.28), GRAPHITE, bevel=.065)
cyl(body, .135, .49, (.824, 2.56, -.28), SHELL, axis="z", sides=12, bevel=0)
for s in (-1, 1):
    cyl(body, .041, .683, (.824+s*.088, 2.075, -.28), INK, sides=8, bevel=0)

# 수리공의 원형 어깨와 잘록한 검정 손목, 녹색 용접 팁.
box(body, (.509, .24, .27), (.824, 1.723, -.28), SHELL_D, bevel=.055)
for s in (-1, 1):
    cyl(body, .142, .333, (.824+s*.199, 1.71, -.28), GRAPHITE, axis="z", sides=16, bevel=0)
    cyl(body, .076, .364, (.824+s*.199, 1.71, -.28), SHELL_D, axis="z", sides=12, bevel=0)
    path = [(1.72, .19, .16, .21), (1.57, .27, .175, .228),
            (1.39, .293, .145, .189), (1.33, .276, .129, .15),
            (1.2, .23, .115, .134), (1.15, .211, .171, .209),
            (1.06, .201, .187, .201), (1.01, .187, .165, .17)]
    section(body, [[(.824+s*dx+u, y, -.28+v) for u, v in rounded(w, d, .039, 1)]
                   for y, dx, w, d in reversed(path)],
            [GRAPHITE, SHELL, GRAPHITE, INK, SHELL_D, SHELL, SHELL])
    box(body, (.149, .133, .164), (.824+s*.159, .984, -.28), HEAL,
        glow=.65, bevel=.037, rot=(0, 0, -s*27))

finish("crane")
