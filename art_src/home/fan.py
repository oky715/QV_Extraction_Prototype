"""날개 환풍기. 솔개의 삼엽 로터와 속이 빈 덕트를 경사 받침에 끼웠다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import cos, sin, tau, radians
from mathutils import Matrix
import bpy
import kit
from kit import GRAPHITE, INK, SHELL, SHELL_D, VERMILION, box, cyl, node
from home._facility import lathe, section
from home._salvage import finish

body = node("Body")
# 덕트 바깥쪽에서 안쪽 벽으로 돌아오는 주물 단면.
profile = [(-.163, .45), (-.106, .529), (.065, .529), (.12, .486),
           (.12, .414), (.065, .405), (-.163, .405), (-.163, .45)]
section(body, [[(r*cos(tau*j/24), y, r*sin(tau*j/24)) for j in range(24)]
               for y, r in profile], [GRAPHITE, SHELL_D, SHELL, SHELL, INK, INK, GRAPHITE],
        caps=False)
lathe(body, (0, 0, 0), [(-.231, .186, GRAPHITE), (-.142, .19, GRAPHITE),
                         (.065, .119, SHELL), (.149, .119, SHELL),
                         (.19, .085, VERMILION), (.201, .08, None)])
for i in range(3):
    a = tau*i/3+.18
    blade = box(body, (.279, .054, .189), (.214*cos(a), .056, .214*sin(a)),
                SHELL, bevel=.019, rot=(14, -a*360/tau, 0))
    for vertex in blade.data.vertices:
        p = vertex.co
        p.y = p.y*(1.12 if p.x > 0 else .57) - (.056 if p.x > 0 else -.029)
    b = a + .8
    box(body, (.365, .073, .066), (.288*cos(b), -.126, .288*sin(b)), GRAPHITE,
        bevel=0, rot=(0, -b*360/tau, 0))

bpy.context.view_layer.update()
tilt = (Matrix.Translation(kit._b((0, .58, 0))) @ Matrix.Rotation(radians(38), 4, 'Z')
        @ Matrix.Rotation(radians(52), 4, 'X'))
for part in kit._nodes[body][1]:
    part.matrix_world = tilt @ part.matrix_world
cyl(body, .171, .344, (-.102, .307, -.13), GRAPHITE, sides=16)
box(body, (.88, .079, .82), (0, .0395, 0), GRAPHITE, bevel=.021)
box(body, (.886, .138, .826), (0, .133, 0), SHELL_D, bevel=.04, taper=(.86, .88))
finish("fan")
