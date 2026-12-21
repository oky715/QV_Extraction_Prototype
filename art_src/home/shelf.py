"""고철 선반. 한 칸 폭의 앵글 사이로 긴 케이스와 짧은 케이스를 번갈아 끼운다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import GRAPHITE, INK, MUSTARD, OLIVE, SAND, SHELL, SHELL_D, box, node
from home._facility import section
from home._salvage import casting, finish, rounded

body = node("Body")
for s in (-1, 1):
    for t in (-1, 1):
        box(body, (.11, 1.91, .12), (s*.46, .955, t*1.038), GRAPHITE, bevel=.018)
        box(body, (.14, .17, .15), (s*.46, .09, t*1.038), SHELL_D, bevel=0)
    box(body, (.097, 1.67, .09), (-.46, .82, s*.515), SHELL_D,
        bevel=0, rot=(s*38, 0, 0))

def cargo(y, z, length, color):
    casting(body, [
        (y, .713, length-.08, .06, color), (y+.05, .794, length, .08, color),
        (y+.292, .794, length, .08, INK), (y+.338, .779, length-.02, .08, color),
        (y+.36, .814, length+.012, .08, color), (y+.43, .814, length+.012, .08, color),
        (y+.47, .736, length-.068, .06, None)], z=z)
    for s in (-1, 1):
        # 두께가 일정한 접힌 철띠. 모서리 여덟 곳만 꺾는다.
        section(body, [[(u, y+.238-v, z+s*length*.32+dz)
                        for u, v in rounded(.847, .511, .058, 1)]
                       for dz in (-.052, .052)], [GRAPHITE])
        box(body, (.068, .126, .235), (s*.396, y+.282, z), INK, bevel=0)
    if color == SAND:
        box(body, (.64, .052, .115), (0, y+.452, z-.117), MUSTARD, bevel=0)

for i in range(3):
    y = .174 + i*.637
    box(body, (1.034, .114, 2.187), (0, y-.057, 0), SHELL_D, bevel=.024)
    box(body, (.06, .074, .29), (.509, y-.057, -.62), SHELL, bevel=0)
    if i == 1:
        cargo(y-.004, .03, 1.71, OLIVE)
    else:
        cargo(y-.004, -.444, .968, SAND if i else OLIVE)
        cargo(y-.004, .524, .78, OLIVE if i else SAND)

finish("shelf")
