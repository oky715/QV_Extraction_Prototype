"""수리공. 한 바퀴 위의 정비 드럼과 양쪽으로 접히는 용접 팔. 전방은 -Z."""
import os
import sys
from math import cos, sin, radians, tau

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bpy
import kit
from kit import GRAPHITE, HEAL, INK, SHELL, SHELL_D, TEAL, box, cyl, export, mat, node


def shell(parent, rings, bands, at=(0, 0, 0), angle=0, glow=0):
    """첫 단면의 바깥에서 반시계 방향으로 돌며 단면 사이를 띠로 잇는다."""
    n = len(rings[0])
    verts = [kit._b(p) for ring in rings for p in ring]
    faces = [tuple(range(n))]
    colors = [bands[0]]
    for i in range(len(rings) - 1):
        for j in range(n):
            a, b = n*i+j, n*i+(j+1) % n
            faces.append((a, a+n, b+n, b))
            colors.append(bands[i])
    faces.append(tuple(reversed(range(len(verts)-n, len(verts)))))
    colors.append(bands[-1])
    mesh = bpy.data.meshes.new(parent)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(parent + "_skin", mesh)
    bpy.context.collection.objects.link(obj)
    palette = list(dict.fromkeys(colors))
    kit._finish(parent, obj, at, palette[0], glow, 0, (angle, 0, 0))
    for color in palette[1:]:
        mesh.materials.append(mat(color, glow))
    for face, color in zip(mesh.polygons, colors):
        face.material_index = palette.index(color)


def rounded(width, height, radius, steps=2):
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(steps+1):
            a = (i+j/steps)*tau/4
            yield (sx*(width/2-radius)+radius*cos(a), sy*(height/2-radius)+radius*sin(a))


def window(w, h, r, z):
    return [(x, y, z) for x, y in rounded(w, h, r)]


body = node("Body")
# 주행 롤러의 양옆에 깊은 축받이를 두고, 윗부분은 몸통 아랫단으로 덮는다.
hub = [(.267, .115), (.267, .193), (.226, .237), (.151, .25)]
wheel = hub + [(-x, r) for x, r in reversed(hub)]
shell(body, [[(x, .29+r*cos(tau*j/20), .06+r*sin(tau*j/20)) for j in range(20)]
             for x, r in wheel],
      [GRAPHITE, INK, INK, INK, INK, INK, GRAPHITE])
for s in (-1, 1):
    cyl(body, .127, .059, (s*.273, .29, .06), SHELL_D, axis="x", sides=12, bevel=0)
    cyl(body, .073, .05, (s*.295, .29, .06), INK, axis="x", sides=8, bevel=0)

# 원통의 말아 올린 하단과 뚜껑 사이에 한 줄의 검은 패킹이 돈다.
profile = [
    (.348, .242, GRAPHITE), (.409, .318, SHELL_D), (.470, .353, SHELL_D),
    (.524, .353, INK), (.551, .339, INK), (.583, .339, SHELL),
    (.608, .367, SHELL), (.680, .375, SHELL), (.975, .356, SHELL),
    (1.076, .344, SHELL), (1.135, .311, SHELL), (1.166, .252, SHELL),
]
# 상태창 자리만 뒤로 물려서 바로 위에서 보아도 십자의 윗획이 남는다.
shell(body, [[(r*cos(tau*j/24), y, max(.082+r*sin(tau*j/24), -.25+.65*(y-.975)))
              for j in range(24)]
             for y, r, _ in profile], [c for _, _, c in profile])
for s in (-1, 1):
    box(body, (.076, .303, .065), (s*.110, .848, .414), SHELL_D,
        bevel=.019, rot=(-4, 0, 0))
    box(body, (.054, .232, .051), (s*.110, .856, .426), INK,
        bevel=.012, rot=(-4, 0, 0))

# 앞쪽이 낮아진 경사면에 십자 하나를 통째로 끼운다.
badge = (0, .764, -.406)
shell(body, [window(.435, .395, .095, .323), window(.517, .510, .120, .074),
             window(.504, .490, .106, .030), window(.448, .441, .082, 0)],
      [SHELL, SHELL_D, GRAPHITE, INK], badge, 36)
a, b = .179, .060
cross = [(b, b), (b, a), (-b, a), (-b, b), (-a, b), (-a, -b),
         (-b, -b), (-b, -a), (b, -a), (b, -b), (a, -b), (a, b)]
shell(body, [[(x, y, z) for x, y in cross] for z in (.012, -.019)],
      [HEAL], badge, 36, glow=.65)

# 머리를 따로 올리지 않고 원통 상단의 전방 테두리에 얕은 상태창을 묻는다.
brow = (0, 1.116, -.190)
shell(body, [window(.344, .179, .074, .170), window(.438, .190, .077, .066),
             window(.412, .166, .070, .016), window(.371, .136, .064, -.023)],
      [SHELL, GRAPHITE, INK], brow, 39)
eye = node("Eye", (0, 1.135, -.212))
shell(eye, [window(.303, .084, .041, -.017), window(.287, .073, .036, -.040)],
      [SHELL], brow, 39)

# 후방 냉각구는 덮개 위에 두어 앞 위에서도 두 슬롯이 함께 드러난다.
box(body, (.48, .12, .31), (0, 1.130, .161), GRAPHITE, bevel=.036, rot=(10, 0, 0))
box(body, (.428, .070, .270), (0, 1.167, .167), INK, bevel=.020, rot=(10, 0, 0))
vent = node("Vents", (0, 1.203, .174))
for s in (-1, 1):
    box(vent, (.328, .045, .073), (0, 1.203-s*.009, .174+s*.052), TEAL,
        glow=1.6, bevel=.012, rot=(10, 0, 0))


def arm(index, side):
    joint = node("Leg_" + str(index), (side*.42, 1, 0))
    cyl(body, .116, .147, (side*.347, 1, 0), GRAPHITE, axis="x", sides=16, bevel=0)
    cyl(joint, .130, .133, (side*.420, 1, 0), SHELL_D, axis="x", sides=16, bevel=.016)
    cyl(joint, .076, .042, (side*.479, 1, 0), INK, axis="x", sides=12, bevel=0)
    # 앞으로 내린 팔의 손목만 안으로 모은다. 단면 순서는 어깨에서 집게 쪽.
    path = [
        (.420, 1.00,  .035, .125, .170, SHELL),
        (.432, .993, -.114, .135, .194, SHELL),
        (.437, .945, -.265, .120, .158, SHELL_D),
        (.437, .923, -.301, .109, .125, INK),
        (.436, .865, -.403, .096, .113, GRAPHITE),
        (.427, .848, -.435, .146, .181, SHELL),
        (.420, .843, -.526, .159, .177, GRAPHITE),
        (.408, .842, -.567, .147, .139, INK),
    ]
    shell(joint, [[(side*x+u, y+v, z) for u, v in rounded(w, h, .032, 1)]
                  for x, y, z, w, h, _ in path], [p[-1] for p in path])
    box(joint, (.149, .142, .154), (side*.392, .843, -.597), HEAL,
        bevel=.040, glow=.9, rot=(0, side*10, 0))


arm(0, -1)
arm(1, 1)
export("foes/mender")
