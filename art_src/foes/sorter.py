"""제7 선별기. 전방 -Z. 고정 플랜지와 차폐실은 모두 Body에 남긴다."""
import os
import sys
from math import cos, sin, radians, tau

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import (AMBER, GRAPHITE, INK, IVORY, OLIVE, PETROL, SHELL, SHELL_D,
                 TEAL, VERMILION, ball, box, cyl, export, mat, node)


def loft(parent, center, rings, colors, rot=(0, 0, 0), glow=0):
    """아래에서 위로 단면을 잇는다. 색은 다음 단면까지의 띠와 마지막 마감면 순서."""
    n = len(rings[0])
    verts = [kit._b(v) for ring in rings for v in ring]
    faces = [tuple(range(n))]
    paint = [colors[0]]
    for i in range(len(rings) - 1):
        for j in range(n):
            a, b = i*n+j, i*n+(j+1) % n
            faces.append((a, a+n, b+n, b))
            paint.append(colors[i])
    faces.append(tuple(range(len(verts)-1, len(verts)-n-1, -1)))
    paint.append(colors[-1])
    mesh = bpy.data.meshes.new(parent)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(parent + "_skin", mesh)
    bpy.context.collection.objects.link(obj)
    palette = list(dict.fromkeys(paint))
    kit._finish(parent, obj, center, palette[0], glow, 0, rot)
    for color in palette[1:]:
        mesh.materials.append(mat(color, .75 if color == AMBER else glow))
    for face, color in zip(mesh.polygons, paint):
        face.material_index = palette.index(color)
    return obj


def drum(parent, center, profile, rot=(0, 0, 0), sides=24, front=None):
    rings = []
    for y, r, _ in profile:
        ring = []
        for i in range(sides):
            a = tau*i/sides
            z = r*sin(a)
            ring.append((r*cos(a), y, max(z, front) if front is not None else z))
        rings.append(ring)
    return loft(parent, center, rings, [p[2] for p in profile], rot)


def rounded(y, width, depth, radius, z=0):
    ring = []
    for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(4):
            a = (i+j/3)*tau/4
            ring.append((sx*(width/2-radius)+radius*cos(a), y,
                         z+sz*(depth/2-radius)+radius*sin(a)))
    return ring


def stripe(obj, left, right, slope=0):
    # 단면 전체를 잘라 도색해 꺾이는 턱에도 같은 폭의 띠가 이어진다.
    mesh = obj.data
    mesh.materials.append(mat(VERMILION))
    bm = bmesh.new()
    bm.from_mesh(mesh)
    normal = kit._b((1, -slope, 0))
    for x in (left, right):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                               plane_co=(x, 0, 0), plane_no=normal)
    for face in bm.faces:
        if left < normal.dot(face.calc_center_median()) < right:
            face.material_index = len(mesh.materials)-1
    bm.to_mesh(mesh)
    bm.free()


body = node("Body")
# 넓은 주행대, 좁아지는 콘크리트 거푸집 형태의 리브, 돌출된 관제실 처마.
drum(body, (0, 0, 0), [
    (.20, 1.19, INK), (.29, 1.32, GRAPHITE), (.50, 1.32, INK),
    (.56, 1.26, INK), (.60, 1.26, SHELL_D), (.65, 1.34, SHELL_D),
    (.76, 1.34, SHELL), (.84, 1.22, GRAPHITE), (.84, 1.10, GRAPHITE),
    (1.06, 1.03, SHELL_D), (1.88, .77, GRAPHITE), (2.06, .73, GRAPHITE)
], front=-.82)
for i in range(-4, 5):
    a = i*33
    box(body, (.25, 1.09, .18), (.932*sin(radians(a)), 1.345, .932*cos(radians(a))),
        SHELL, rot=(-17, a, 0), taper=(.71, .88), bevel=.042)
for i in range(-4, 5):
    a = i*28
    box(body, (.41, .26, .13), (1.30*sin(radians(a)), .39, 1.30*cos(radians(a))),
        GRAPHITE, rot=(0, a, 0), bevel=.03)

drum(body, (0, 0, 0), [
    (1.84, .75, SHELL_D), (1.96, .89, SHELL), (2.025, .89, GRAPHITE),
    (2.06, .79, INK), (2.28, .85, GRAPHITE), (2.315, .94, SHELL_D),
    (2.39, .94, SHELL), (2.49, .84, SHELL), (2.49, .708, GRAPHITE),
    (2.405, .682, INK), (2.405, .64, INK)
], front=-.745)
for a in (-110, -55, 0, 55, 110):
    box(body, (.087, .285, .092), (.81*sin(radians(a)), 2.17, .81*cos(radians(a))),
        SHELL_D, rot=(14, a, 0), bevel=.012)

# 파수병과 같은 경사진 가로 렌즈. 회전 익판 아래의 검은 창에 묻는다.
loft(body, (0, 2.185, -.738), [
    rounded(-.105, 1.01, .32, .133), rounded(.065, 1.04, .325, .14),
    rounded(.14, .90, .265, .114)], [GRAPHITE, INK, INK], (-64, 0, 0))
eye = node("Eye", (0, 2.23, -.87))
loft(eye, (0, 2.185, -.738), [
    rounded(.113, .79, .162, .08), rounded(.164, .75, .136, .067)
], [SHELL, SHELL], (-64, 0, 0))
spin = node("Spin", (0, 2.55, 0))
drum(spin, (0, 0, 0), [
    (2.41, .17, GRAPHITE), (2.56, .24, SHELL_D), (2.63, .19, SHELL),
    (2.63, .105, GRAPHITE), (2.65, .082, SHELL_D)], sides=16)
for i in range(5):
    # 뒤로 휜 윤곽. 끝 반경 .635 m, 바닥과 슈라우드에 닿지 않는다.
    outline = [(.115,-.065), (.542,-.196), (.63,-.056), (.601,.064), (.16,.106)]
    loft(spin, (0, 2.532, 0), [[(x, h+.24*z, z) for x,z in outline]
         for h in (-.04, .04)], [SHELL_D, SHELL], (0, i*72, 0))

# 닫힌 배기구의 검은 받침은 상시 남고 빛나는 부분은 과열 때만 보인다.
vents = node("Vents", (0, 1.52, .32))
for a in (-82.5, 16.5, 82.5):
    def vent_at(r, y):
        return (r*sin(radians(a)), y, r*cos(radians(a)))
    box(body, (.415, .67, .16), vent_at(.921, 1.51), INK, rot=(-17, a, 0), bevel=.047)
    box(vents, (.304, .525, .092), vent_at(1.016, 1.51), TEAL, glow=1.6,
        rot=(-17, a, 0), bevel=.027)


# 밀폐형 코어 소켓과 양쪽 슬라이드 레일.
drum(body, (0, 1.35, 0), [
    (.71, .47, GRAPHITE), (.899, .47, SHELL_D), (.95, .416, SHELL),
    (.95, .354, INK), (.90, .325, GRAPHITE), (.90, .215, SHELL_D),
    (.94, .185, SHELL_D)], (-90, 0, 0), 20)
for side in (-1, 1):
    x = side*.50
    box(body, (.185, 1.295, .542), (x, 1.204, -.966), GRAPHITE, bevel=.05)
    box(body, (.095, 1.17, .128), (x, 1.207, -1.206), SHELL, bevel=.02)
    for y in (.787, 1.60):
        box(body, (.207, .17, .195), (x, y, -1.199), SHELL_D, bevel=.029)
core = node("Part_core", (0, 1.35, -1.0))
ball(core, .342, (0, 1.35, -1.02), TEAL, glow=1.8, detail=3)

# 세 장의 장갑. 앞판의 접힌 윗턱은 코어 위를 덮고 함께 내려간다.
shield = node("Part_shield")
plate = loft(shield, (0, 1.2, -1.36), [
    rounded(-.67, .84, .135, .055, .022), rounded(-.59, .968, .22, .061, .005),
    rounded(.537, 1.014, .24, .065, -.012), rounded(.56, 1.014, .65, .078, .193),
    rounded(.669, .991, .68, .085, .238), rounded(.744, .906, .58, .085, .234)
], [IVORY]*6)
stripe(plate, -.267, -.065, .085)
for y in (1.46, 1.59):
    box(shield, (.229, .066, .051), (.222, y, -1.473), GRAPHITE, bevel=.011)
for side in (-1, 1):
    angle = -side*39
    loft(shield, (side*.832, 1.205, -1.11), [
        rounded(-.574, .586, .146, .055), rounded(-.491, .72, .219, .071),
        rounded(.388, .785, .25, .071), rounded(.547, .769, .273, .085, .046),
        rounded(.603, .67, .221, .075, .096)
    ], [IVORY]*5, (0, angle, 0))
    box(shield, (.71, 1.052, .174), (side*.751, 1.209, -.999),
        GRAPHITE, rot=(0, angle, 0), bevel=.051)


def turret(side, name):
    x = side*1.6
    # 꺾인 지지대와 축 끝의 이중 캡은 포가 떨어져도 남는다.
    box(body, (.667, .388, .495), (side*1.043, 1.427, -.254), SHELL_D,
        bevel=.077, rot=(0, 0, side*22), taper=(.81, .89))
    for offset, r, width, color in ((1.186,.254,.25,GRAPHITE), (1.298,.207,.112,SHELL),
                                    (1.356,.147,.072,INK), (1.39,.095,.062,SHELL_D)):
        cyl(body, r, width, (side*offset, 1.7, -.3), color, axis="x", bevel=0)
    gun = node("Part_gun_"+name, (x, 1.7, -.3))
    # 포탑 외피 단면 사이에 발광 띠를 끼워 축과 겹치지 않게 한다.
    loft(gun, (x, 1.7, 0), [
        rounded(-.16,.427,.505,.14), rounded(-.088,.576,.663,.177),
        rounded(.014,.634,.74,.201), rounded(.385,.634,.74,.201),
        rounded(.475,.634,.74,.201), rounded(.567,.634,.74,.201),
        rounded(.69,.561,.624,.177), rounded(.752,.421,.478,.152)
    ], [GRAPHITE, PETROL, PETROL, AMBER, PETROL, PETROL, GRAPHITE, GRAPHITE],
        (-90,0,0))
    drum(gun, (x, 1.716, 0), [
        (.66,.238,GRAPHITE), (.80,.238,GRAPHITE), (.867,.166,INK),
        (.941,.166,GRAPHITE), (.96,.136,GRAPHITE), (1.202,.136,SHELL),
        (1.23,.171,SHELL), (1.312,.171,GRAPHITE), (1.456,.171,GRAPHITE),
        (1.49,.145,GRAPHITE), (1.49,.096,INK), (1.38,.096,INK)
    ], (-90,0,0), 16)
    cyl(gun, .175, .076, (side*1.876, 1.691, -.171), GRAPHITE, axis="x", bevel=.014)
    cyl(gun, .113, .036, (side*1.901, 1.691, -.171), PETROL, axis="x", bevel=0)


turret(-1, "l")
turret(1, "r")

# 후방 왼쪽의 압착기. 포크 사이로 유압봉이 드러나는 높은 망치 형태.
press = node("Part_press", (-.75, 2.5, 1.25))
box(body, (.717,.83,.72), (-.66,.964,.873), SHELL_D, bevel=.089, taper=(.84,.9))
drum(body, (-.733,0,1.029), [
    (1.18,.326,GRAPHITE), (1.423,.326,SHELL), (1.47,.281,SHELL),
    (1.47,.199,INK), (1.512,.168,SHELL_D)], sides=16)
for side in (-1,1):
    box(press, (.147,1.18,.335), (-.75+side*.222,1.993,1.13), SHELL,
        bevel=.041, rot=(11,0,0), taper=(.94,1.29))
cyl(press,.138,.833,(-.75,1.811,1.185), GRAPHITE, rot=(14,0,0), bevel=.018)
cyl(press,.093,.575,(-.75,2.365,1.327), SHELL, rot=(14,0,0), bevel=.01)
cyl(press,.23,.729,(-.75,2.472,1.205), GRAPHITE, axis="x", bevel=.02)
for side in (-1,1):
    cyl(press,.141,.079,(-.75+side*.362,2.472,1.205), SHELL, axis="x", bevel=.015)
box(press, (.526,.363,.522), (-.75,2.657,1.19), SHELL_D, bevel=.064, taper=(1.37,1.12))
loft(press, (-.75,0,1.246), [
    rounded(2.71,1.115,.686,.082), rounded(2.812,1.171,.767,.107),
    rounded(2.875,1.171,.767,.107), rounded(2.89,1.076,.684,.094),
    rounded(3.099,.976,.602,.094), rounded(3.19,.811,.465,.083)
], [INK,GRAPHITE,GRAPHITE,VERMILION,VERMILION,SHELL_D])
for x in (-1.074,-.426):
    box(press,(.126,.125,.633),(x,3.16,1.232),SHELL,bevel=.029)
    box(press,(.159,.14,.622),(x,2.702,1.246),GRAPHITE,bevel=.023)
box(press,(.439,.09,.232),(-.75,3.164,1.246),INK,bevel=.024)

# 후방 오른쪽은 비스듬히 열린 직사각형 호퍼. 입술 안쪽으로 검은 목을 두 단계 파낸다.
hatch = node("Part_hatch", (.8, 1, 1.35))
box(body, (.877,.618,.62), (.798,.82,.868), GRAPHITE, bevel=.092)
box(body, (.72,.15,.524), (.832,1.107,.906), SHELL_D, bevel=.042)
for x in (.617,1.021):
    box(body, (.146,.109,.353), (x,1.187,.941), SHELL, bevel=.02)
loft(hatch, (1.021,1.178,1.179), [
    rounded(-.677,.694,.482,.081), rounded(-.565,.827,.61,.094),
    rounded(.116,.983,.72,.099), rounded(.274,1.122,.779,.091),
    rounded(.329,1.139,.792,.091), rounded(.485,1.139,.792,.091),
    rounded(.554,1.083,.75,.087), rounded(.554,.861,.54,.062),
    rounded(.459,.799,.491,.054), rounded(.182,.709,.377,.061)
], [GRAPHITE,OLIVE,OLIVE,INK,OLIVE,OLIVE,OLIVE,GRAPHITE,INK,INK], (14,0,0))
for x in (.766,1.276):
    box(hatch,(.127,.639,.167),(x, .966,1.475),OLIVE,rot=(19,0,0),bevel=.035)
export("foes/sorter")

# 내보낸 뒤에만 검수 카메라를 만든다. 게임 파일에는 포함되지 않는다.
from foes.sorter_preview import render_states
render_states()
