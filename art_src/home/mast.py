"""포신 안테나. 말뚝포의 가늠대와 포구 띠 위로 세 단의 수신 소자를 올렸다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import (CONCRETE, CONCRETE_D, CONCRETE_L, GRAPHITE, INK, MUSTARD,
                 SHELL, SHELL_D, VERMILION, box, cyl, node)
from home._facility import lathe, move
from home._salvage import casting, finish

body = node("Body")
casting(body, [(0, .967, .967, .252, CONCRETE_D), (.094, .967, .967, .252, CONCRETE),
               (.323, .768, .768, .209, CONCRETE_L), (.37, .668, .668, .17, None)])
for s in (-1, 1):
    for side in (-1, 1):
        box(body, (.074, .24, .059), (s*.11, .202, side*.434), CONCRETE_D,
            rot=(-side*23.5, 0, 0), bevel=0)
lathe(body, (0, 0, 0), [
    (.34, .315, GRAPHITE), (.484, .315, INK), (.54, .263, INK),
    (.605, .263, GRAPHITE), (.635, .205, GRAPHITE), (1.598, .205, INK),
    (1.665, .205, GRAPHITE), (1.724, .244, GRAPHITE), (1.793, .244, MUSTARD),
    (1.913, .244, GRAPHITE), (2.023, .244, CONCRETE_D), (2.07, .209, CONCRETE_L),
    (2.07, .157, INK), (1.935, .157, None)], sides=24)
box(body, (.126, .957, .064), (0, 1.116, .203), MUSTARD, bevel=.017)
cyl(body, .087, .841, (0, 2.352, 0), SHELL_D, sides=12, bevel=0)
for i in range(3):
    y = 2.154+i*.225
    box(body, (1.022-i*.212, .071, .086), (0, y, 0), SHELL, bevel=.016)
    box(body, (.173, .128, .19), (0, y, 0), GRAPHITE, bevel=.018)
cyl(body, .12, .084, (0, 2.707, 0), INK, bevel=0)
cyl(body, .111, .15, (0, 2.811, 0), VERMILION, glow=.97, r2=.092, bevel=.027)
move(body, angle=37)
finish("mast")
