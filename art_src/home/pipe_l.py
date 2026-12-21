"""꺾인 배관. ㄴ자 굽힘부 위에 세 살짜리 차단 밸브를 얹는다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import cos, sin, tau, degrees
from kit import GRAPHITE, INK, MUSTARD, SHELL_D, box, cyl, export, node
from home._facility import lathe, section
from home._pipe import run

body = node("Body")
run(body, (-.6, .6), bend=.39)
# 곡선의 중간 단면에 밸브 축을 박아 빈 칸 쪽으로 치우치지 않게 한다.
x, z = -.486, .486
lathe(body, (x, 0, z), [(.46, .195, GRAPHITE), (.621, .195, SHELL_D),
                         (.694, .146, INK), (.694, .078, GRAPHITE), (.865, .078, None)])
profile = [(.763, .338), (.843, .338), (.865, .313), (.865, .247),
           (.763, .247), (.763, .338)]
section(body, [[(x+r*cos(tau*j/20), y, z+r*sin(tau*j/20)) for j in range(20)]
               for y, r in profile], [MUSTARD]*5, caps=False)
for i in range(3):
    a = tau*i/3+.15
    box(body, (.242, .067, .082), (x+.166*cos(a), .812, z+.166*sin(a)),
        MUSTARD, bevel=0, rot=(0, -degrees(a), 0))
cyl(body, .086, .069, (x, .854, z), SHELL_D, sides=8, bevel=0)
export("home/pipe_l")
