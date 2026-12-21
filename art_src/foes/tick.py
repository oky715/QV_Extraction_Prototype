"""딱정이. -Z를 보는 경사창과 양쪽 무릎 사이에 가로로 실린 폭약통."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bpy
import kit
from kit import GRAPHITE, INK, SHELL, SHELL_D, VERMILION, box, export, mat, node


def loft(parent, rings, colors, reverse=False, cap=None):
    """한 덩어리로 이어지는 단면에 띠별로 색을 입힌다. 양 끝은 막는다."""
    n = len(rings[0])
    verts = [kit._b(p) for ring in rings for p in ring]
    faces = [tuple(reversed(range(n)))]
    paint = [cap or colors[0]]
    for i, color in enumerate(colors):
        for j in range(n):
            a, b = i*n+j, i*n+(j+1) % n
            faces.append((a, b, b+n, a+n))
            paint.append(color)
    faces.append(tuple(range(len(verts)-n, len(verts))))
    paint.append(cap or colors[-1])
    if reverse:
        faces = [f[::-1] for f in faces]
    mesh = bpy.data.meshes.new(parent)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(parent + "_skin", mesh)
    bpy.context.collection.objects.link(obj)
    palette = list(dict.fromkeys(paint))
    kit._finish(parent, obj, (0, 0, 0), palette[0], 0, 0, (0, 0, 0))
    for color in palette[1:]:
        mesh.materials.append(mat(color))
    for face, color in zip(mesh.polygons, paint):
        face.material_index = palette.index(color)


def outline(w, h, r, steps):
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(steps+1):
            a = (i + j/steps) * math.pi/2
            yield (sx*(w/2-r) + r*math.cos(a), sy*(h/2-r) + r*math.sin(a))


body = node("Body")
# 윗면보다 배를 좁게 접고, 앞턱만 앞으로 내민다.
hull = [
    (.184, .430, -.240, .300, .115),
    (.255, .595, -.327, .375, .141),
    (.345, .650, -.360, .405, .155),
    (.445, .634, -.343, .387, .152),
    (.512, .530, -.241, .330, .110),
]
loft(body, [[(x, y, z+(rear+front)/2) for x, z in outline(w, rear-front, r, 2)]
            for y, w, front, rear, r in hull], [INK, GRAPHITE, SHELL_D, SHELL], reverse=True)

# 폭약통은 주홍색을 가로지르는 이음매 없이 양 끝만 압착한다.
end = [(.219, .195), (.270, .195), (.298, .162)]
drum = [(-x, r) for x, r in reversed(end)] + end
angles = [math.tau*i/16 for i in range(16)]
loft(body, [[(x, .542+r*math.cos(a), .114+r*math.sin(a)) for a in angles]
            for x, r in drum],
     [SHELL_D, INK, VERMILION, INK, SHELL_D], cap=INK)
for side in (-1, 1):
    # 검은 단면에 박힌 육각 점화 마개. 뒤쪽 턱에는 한 쌍의 잠금 홈.
    plug = [(.287, .097), (.317, .097), (.332, .076)]
    loft(body, [[(side*x, .542+r*math.cos(a), .114+r*math.sin(a))
                 for a in (math.tau*j/6 for j in range(6))] for x, r in plug],
         [GRAPHITE, SHELL_D], reverse=side < 0, cap=SHELL)
    box(body, (.159, .052, .021), (side*.109, .477, .356),
        INK, bevel=0, rot=(-40.4, 0, 0))


def window(w, h, r, depth):
    # 광학창의 법선을 앞과 위 사이로 기울여 정면과 수직 시점에서도 보이게 한다.
    return [(x, .470+.68*y-.733*depth, -.334+.733*y+.68*depth)
            for x, y in outline(w, h, r, 1)]


loft(body, [window(.422, .180, .054, .095), window(.513, .217, .061, .035),
            window(.474, .198, .056, -.016), window(.432, .163, .046, -.047)],
     [SHELL, GRAPHITE, INK], reverse=True)
eye = node("Eye", (0, .511, -.372))
loft(eye, [window(.365, .109, .035, -.040), window(.351, .094, .031, -.066)],
     [SHELL], reverse=True)


def leg(index, side, row):
    joint = node("Leg_" + str(index), (.28*side, .4, row*.26))
    # 가운데 발은 바깥 궤도로, 앞뒤 발은 안쪽 궤도로 번갈아 내딛는다.
    reach = .113 if row == 0 else 0
    # x, 높이, 앞뒤 벌림, 단면 기울기, 두께와 폭의 절반
    path = [
        (.225, .368, .231, -18, .047, .059),
        (.362+reach, .420, .294, -18, .061, .073),
        (.441+reach, .446, .319,  24, .080, .085),
        (.493+reach, .357, .334,  73, .062, .072),
        (.466+reach, .173, .350,  90, .043, .050),
        (.512+reach, .040, .355,  90, .045, .050),
    ]
    section = [(1, -.60), (1, .60), (.52, 1), (-1, 1), (-1, -1), (.52, -1)]
    rings = []
    for x, y, z, angle, t, w in path:
        a = math.radians(angle)
        rings.append([(side*(x+u*t*math.sin(a)), y+u*t*math.cos(a), row*z+v*w)
                      for u, v in section])
    loft(joint, rings, [GRAPHITE, SHELL, SHELL, SHELL, GRAPHITE], reverse=side < 0)


for i in range(6):
    leg(i, 1 if i < 3 else -1, i % 3 - 1)
export("foes/tick")
