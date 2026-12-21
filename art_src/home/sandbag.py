"""모래주머니 다섯. 눌린 밑면에서 양옆 봉제선을 거쳐 불룩한 윗면으로 잇는다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import copysign, cos, sin, radians, tau
from kit import OLIVE, SAND, node
from home._facility import section
from home._salvage import finish

body = node("Body")

def sack(x, z, y, w, d, h, angle, color, phase):
    a = radians(angle)
    rings = []
    # 양쪽 봉제선은 납작하게 눌러 귀를 빼고 가운데는 모래가 내려앉게 한다.
    for t, width, height in [(-.54, .88, .095), (-.493, .843, .21),
                             (-.426, .904, .699), (-.299, .991, .941),
                             (-.103, 1, 1), (.113, .99, .982), (.316, .98, .954),
                             (.437, .907, .677), (.497, .84, .199), (.54, .882, .09)]:
        ring = []
        for j in range(14):
            u, v = cos(j*tau/14), -sin(j*tau/14)
            q = sin(phase+v*9+t*3)
            length = w*t*(1+.044*q*abs(t))
            depth = d*.5*width*copysign(abs(v)**.71, v)
            rise = .49 + .51*height*copysign(abs(u)**.69, u)
            rise += (.036*q + .075*v*v)*min(1, abs(t)*2.5)
            rise = h*max(0, rise)
            ring.append((x+length*cos(a)+depth*sin(a), y+rise, z+depth*cos(a)-length*sin(a)))
        rings.append(ring)
    section(body, rings, [color]*(len(rings)-1))

sack(-.267, -.213, 0, .52, .397, .325, -6, SAND, 0)
sack(.269, -.204, 0, .529, .394, .287, 3, SAND, 2)
sack(-.262, .197, 0, .535, .389, .281, 4, SAND, 3)
sack(.264, .211, 0, .515, .392, .262, -8, OLIVE, 4)
sack(.042, .04, .229, .756, .413, .305, 21, SAND, 6)
finish("sandbag")
