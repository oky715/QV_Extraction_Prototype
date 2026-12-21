"""쌍날개 통풍구. 낮은 덕트에 솔개의 삼엽 로터를 나란히 넣는다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import cos, sin, tau, degrees
from kit import GRAPHITE, INK, SHELL, SHELL_D, VERMILION, box, export, node
from home._facility import lathe, section
from home._salvage import casting

body = node("Body")
casting(body, [(0, 2.216, .951, .149, GRAPHITE), (.106, 2.216, .951, .149, SHELL_D),
               (.267, 2.304, 1.071, .197, GRAPHITE), (.335, 2.304, 1.071, .197, INK),
               (.354, 2.222, 1.017, .168, None)])
for s in (-1, 1):
    x = s*.578
    profile = [(.301, .526), (.474, .526), (.544, .478), (.544, .419),
               (.487, .409), (.312, .409)]
    section(body, [[(x+r*cos(tau*j/24), y, r*sin(tau*j/24)) for j in range(24)]
                   for y, r in profile], [SHELL_D, SHELL, SHELL, INK, INK], caps=False)
    lathe(body, (x, 0, 0), [(.336, .174, GRAPHITE), (.495, .119, SHELL),
                             (.563, .119, SHELL), (.603, .086, VERMILION),
                             (.618, .079, None)])
    for i in range(3):
        a = tau*i/3+.21*s
        blade = box(body, (.301, .06, .215), (x+.219*cos(a), .485, .219*sin(a)),
                    SHELL, bevel=.018, rot=(14, -degrees(a), 0))
        for vertex in blade.data.vertices:
            p = vertex.co
            p.y = p.y*(1.12 if p.x > 0 else .57) - (.056 if p.x > 0 else -.029)
        b = a+.8
        box(body, (.328, .058, .058), (x+.286*cos(b), .362, .286*sin(b)),
            GRAPHITE, bevel=0, rot=(0, -degrees(b), 0))
    # 가운데의 걸쇠가 두 덕트를 묶고 길게 드러난 이음매를 잡는다.
    box(body, (.245, .168, .241), (0, .382, s*.356), SHELL_D, bevel=.034)
    box(body, (.118, .063, .14), (0, .452, s*.356), GRAPHITE, bevel=.015)
export("home/fan_i")
