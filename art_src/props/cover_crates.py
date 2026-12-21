"""하부 운송함에 크기가 다른 두 케이스를 실어 결속한 화물."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bpy
import kit
from kit import GRAPHITE, OLIVE, SAND, SHELL_D, box, export, node

body = node("Body")
box(body, (1.58, .14, 1.58), (0, .07, 0), GRAPHITE, bevel=0)


def case(z, width, floor, top, color):
    h = top - floor
    box(body, (1.66, h-.1, width-.04), (0, floor+(h-.1)/2, z),
        color, bevel=.065, taper=(.98, 1))
    box(body, (1.68, .155, width), (0, top-.0775, z), color, bevel=.045)
    for sign in (-1, 1):
        box(body, (.065, .135, .33), (sign*.823, top-.18, z), GRAPHITE, bevel=0)


case(0, 1.66, .09, .595, OLIVE)
case(-.34, .975, .58, 1.145, OLIVE)
case(.505, .635, .58, 1.05, SAND)
for x in (-.51, .48):
    # 두 뚜껑의 높이가 다르므로 높은 쪽 모서리부터 비스듬히 내려온다.
    profile = [(-.865, .075), (-.865, 1.12), (-.81, 1.175), (.13, 1.175),
               (.4, 1.08), (.81, 1.08), (.865, 1.025), (.865, .075),
               (.815, .075), (.815, 1.04), (.395, 1.04), (.12, 1.135),
               (-.815, 1.135), (-.815, .075)]
    n = len(profile)
    verts = [kit._b((x+offset, y, z)) for offset in (-.067, .067) for z, y in profile]
    faces = [list(reversed(range(n))), list(range(n, 2*n))]
    for j in range(n):
        k = (j+1) % n
        faces.append((j, k, k+n, j+n))
    mesh = bpy.data.meshes.new("Webbing")
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("Strap", mesh)
    bpy.context.collection.objects.link(obj)
    kit._finish(body, obj, (0, 0, 0), GRAPHITE, 0, 0, (0, 0, 0))
    box(body, (.19, .065, .22), (x, 1.166, -.43), SHELL_D, bevel=0)
export("props/cover_crates")
