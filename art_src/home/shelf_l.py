"""모서리 선반. 딱정이의 꺾인 다리를 양 끝에 세워 두 단을 받친다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import GRAPHITE, INK, MUSTARD, OLIVE, SAND, SHELL, SHELL_D, box, export, node
from home._cargo import cargo
from home._facility import section
from home._salvage import rounded

body = node("Body")
# 빈 칸은 x < 0, z > 0. 안쪽 모서리까지 계단을 따라 한 장으로 접는다.
outline = [(-1.12, -1.02), (-1.02, -1.12), (1, -1.12), (1.12, -1),
           (1.12, 1.02), (1.02, 1.12), (.18, 1.12), (.08, 1.02),
           (.08, -.08), (-1.02, -.08), (-1.12, -.18)]
for y in (.294, 1.088):
    section(body, [[(x, y+h, z) for x, z in outline] for h in (-.139, -.08, 0)],
            [GRAPHITE, SHELL_D])
    cargo(body, -.421, y-.003, -.6, .926, SAND if y > 1 else OLIVE)
    cargo(body, .6, y-.003, .421, .926, OLIVE if y > 1 else SAND, turn=True)

# 90도로 돌린 두 쌍의 무릎. 발끝은 선반 끝보다 약간 밖에 둔다.
for turn in (False, True):
    for side in (-1, 1):
        path = [(0, 1.086, .14), (.211, 1.012, .106), (.533, 1.096, .105),
                (.779, 1.093, .163), (.898, .953, .173), (.991, .779, .121)]
        rings = []
        for y, reach, width in path:
            ring = []
            for u, v in rounded(width, .152, .033, 1):
                x, z = -reach+u, -.6+side*.43+v
                ring.append((-z, y, -x) if turn else (x, y, z))
            rings.append(ring[::-1] if turn else ring)
        section(body, rings, [GRAPHITE, SHELL_D, SHELL, SHELL, GRAPHITE])
    box(body, (.677, .105, .114) if turn else (.114, .105, .677),
        (.6, 1.112, 1.016) if turn else (-1.016, 1.112, -.6), GRAPHITE)

box(body, (.325, 1.609, .325), (.747, .8045, -.747), GRAPHITE, bevel=.051)
for y in (.121, .892, 1.504):
    box(body, (.412, .185, .412), (.747, y, -.747), SHELL_D, bevel=.036)
box(body, (.351, .091, .351), (.747, 1.616, -.747), MUSTARD)
box(body, (.173, .071, .173), (.747, 1.652, -.747), INK, bevel=.02)
export("home/shelf_l")
