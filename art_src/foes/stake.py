"""말뚝포. 거푸집 기단에 고정된 포좌와 -Z를 겨누는 단일 포신."""
import os
import sys
from math import cos, radians, sin, tau

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import (CONCRETE, CONCRETE_D, GRAPHITE, INK, IVORY, SHELL, SHELL_D,
                 TEAL, VERMILION, box, export, mat, node)


def loft(parent, at, rings, colors, rot=(0, 0, 0), glow=0):
    """아래에서 위로 단면을 잇고 양 끝을 닫는다. 마지막 색은 윗면용."""
    n = len(rings[0])
    verts = [kit._b(p) for ring in rings for p in ring]
    faces = [tuple(range(n))]
    paint = [colors[0]]
    for i in range(len(rings)-1):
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
    kit._finish(parent, obj, at, palette[0], glow, 0, rot)
    for color in palette[1:]:
        mesh.materials.append(mat(color, glow))
    for face, color in zip(mesh.polygons, paint):
        face.material_index = palette.index(color)
    return obj


def drum(at, profile, rot=(0, 0, 0), sides=20):
    angles = [i*tau/sides for i in range(sides)]
    rings = [[(r*cos(a), y, r*sin(a)) for a in angles] for y, r, _ in profile]
    loft(body, at, rings, [color for _, _, color in profile], rot)


def rounded(y, width, front, back, radius):
    ring = []
    for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(4):
            a = (i+j/3)*tau/4
            ring.append((sx*(width/2-radius)+radius*cos(a), y,
                         (back if sz > 0 else front)-sz*radius+radius*sin(a)))
    return ring


def footing():
    # 벽과 같은 사선 모따기와 이중 세로 홈. 바닥은 넓고 포좌 쪽은 좁다.
    def cast(y, r, cut, groove):
        edge = [(-r+cut, r), (-.23, r), (-.185, r-groove), (-.115, r-groove),
                (-.07, r), (.07, r), (.115, r-groove), (.185, r-groove),
                (.23, r), (r-cut, r)]
        return [(x*c-z*s, y, (z*c+x*s)*.75/.725) for c, s in ((1, 0), (0, 1), (-1, 0), (0, -1))
                for x, z in reversed(edge)]

    block = loft(body, (0, 0, 0), [
        cast(0, .725, .265, 0), cast(.085, .725, .265, 0),
        cast(.135, .685, .25, .094), cast(.387, .593, .214, .094),
        cast(.455, .539, .192, 0)
    ], [CONCRETE_D, CONCRETE_D, CONCRETE, CONCRETE, CONCRETE_D])
    # 거푸집 모서리는 외피와 달리 평면으로 남긴다.
    bm = bmesh.new()
    bm.from_mesh(block.data)
    bmesh.ops.split_edges(bm, edges=list(bm.edges))
    bm.to_mesh(block.data)
    bm.free()
    drum((0, 0, 0), [
        (.432, .499, GRAPHITE), (.52, .499, INK), (.54, .423, INK),
        (.606, .423, SHELL_D), (.651, .458, SHELL_D), (.714, .458, GRAPHITE),
        (.797, .341, GRAPHITE), (.95, .341, INK)
    ], sides=24)


def cannon():
    # 포미에서 포구 안쪽의 막음면까지 한 번에 잇는다. 레이저의 출발 높이는 1.2 m.
    drum((0, 1.2, 0), [
        (.28, .275, INK), (.405, .275, GRAPHITE), (.466, .241, SHELL_D),
        (.635, .241, SHELL_D), (.682, .208, INK), (.728, .208, INK),
        (.742, .174, GRAPHITE), (1.302, .174, INK), (1.353, .174, GRAPHITE),
        (1.414, .224, SHELL), (1.536, .224, GRAPHITE), (1.752, .224, SHELL_D),
        (1.8, .19, SHELL_D), (1.8, .138, INK), (1.63, .138, INK)
    ], (-90, 0, 0))


def cheeks():
    plates = node("Plates")
    # 두 장의 상아색 외피가 포신 좌우를 감싼다. 앞턱을 지나 윗면까지 이어지는 띠.
    for side in (-1, 1):
        rows = [
            (.87, .244, -.36, .235, .087), (.924, .332, -.45, .292, .126),
            (1.055, .371, -.536, .34, .14), (1.354, .379, -.503, .339, .145),
            (1.518, .373, -.408, .302, .142), (1.589, .323, -.326, .274, .127),
            (1.617, .239, -.249, .215, .098)
        ]
        plate = loft(plates, (side*.447, 0, 0), [rounded(*row) for row in rows],
                     [IVORY]*len(rows))
        if side == -1:
            plate.data.materials.append(mat(VERMILION))
            bm = bmesh.new()
            bm.from_mesh(plate.data)
            for x in (-.078, .078):
                bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                                       plane_co=(x, 0, 0), plane_no=(1, 0, 0))
            for face in bm.faces:
                if abs(face.calc_center_median().x) < .078:
                    face.material_index = 1
            bm.to_mesh(plate.data)
            bm.free()
    for y in (1.217, 1.32):
        box(plates, (.04, .055, .215), (.629, y, -.103), GRAPHITE, bevel=.01)


body = node("Body")
footing()
# 장갑과 별개로 닫힌 포미. 좌우의 축 덮개는 장갑을 잃은 뒤 드러난다.
loft(body, (0, 0, 0), [
    rounded(.827, .564, -.246, .41, .109), rounded(.921, .717, -.332, .532, .16),
    rounded(1.228, .762, -.376, .582, .161), rounded(1.431, .73, -.326, .531, .157),
    rounded(1.528, .634, -.225, .458, .131)
], [INK, SHELL_D, SHELL, SHELL, SHELL])
for side in (-1, 1):
    drum((0, 1.2, .027), [
        (.298, .253, GRAPHITE), (.41, .253, SHELL_D), (.45, .218, GRAPHITE),
        (.45, .14, INK), (.47, .117, SHELL)
    ], (0, 0, -90*side), sides=16)
cannon()
cheeks()

# 포신 바로 위에 매립한 거리계. 위에서 눈과 포구가 한 축으로 보인다.
scope = (0, 1.526, -.225)
tilt = (-52, 0, 0)
loft(body, scope, [
    rounded(-.185, .484, -.146, .163, .091), rounded(.041, .574, -.147, .156, .11),
    rounded(.094, .546, -.127, .143, .101), rounded(.126, .504, -.109, .122, .086)
], [SHELL, GRAPHITE, INK, INK], tilt)
eye = node("Eye", (0, 1.608, -.328))
loft(eye, scope, [rounded(.114, .419, -.068, .068, .06),
                  rounded(.147, .391, -.054, .054, .049)], [SHELL]*2, tilt)

# 두 배기창은 하나의 중심에서 맥동한다. 경사진 후방 데크 안에 확대 여백을 둔다.
angle = 12
deck = (0, 1.506, .395)
loft(body, deck, [
    rounded(-.288, .792, -.267, .298, .108), rounded(.038, .853, -.277, .284, .137),
    rounded(.085, .764, -.241, .244, .103), rounded(.085, .701, -.206, .206, .087),
    rounded(.061, .654, -.186, .186, .068)
], [SHELL_D, SHELL, GRAPHITE, INK, INK], (angle, 0, 0))
c, s = cos(radians(angle)), sin(radians(angle))
center = (0, deck[1]+.078*c, deck[2]+.078*s)
vents = node("Vents", center)
for z in (-.082, .082):
    box(vents, (.463, .059, .092), (0, center[1]-z*s, center[2]+z*c),
        TEAL, glow=1.6, bevel=.017, rot=(angle, 0, 0))
export("foes/stake")


def inspect_unarmored():
    """GLB 저장 후에만 장갑을 숨긴다. 마지막 칸은 배기구를 최대한 연 모습."""
    from mathutils import Matrix, Vector
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 6
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.render.resolution_x, scene.render.resolution_y = 1440, 360
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("Inspection")
    scene.world.use_nodes = True
    graph = scene.world.node_tree
    sky = graph.nodes.new("ShaderNodeMixRGB")
    sky.inputs[1].default_value = (.51, .63, .77, 1)
    sky.inputs[2].default_value = (.016, .023, .029, 1)
    graph.links.new(graph.nodes.new("ShaderNodeLightPath").outputs["Is Camera Ray"], sky.inputs[0])
    graph.links.new(sky.outputs[0], graph.nodes["Background"].inputs["Color"])

    pieces = list(scene.objects)
    for obj in pieces:
        obj.hide_render = True
        if obj.name == "Eye":
            obj.data.materials[0] = mat("ff4d3d", 2.2)
    bpy.ops.object.camera_add(location=(0, 0, 12))
    scene.camera = bpy.context.object
    scene.camera.data.type = "ORTHO"
    scene.camera.data.ortho_scale = 12.4
    bpy.ops.object.light_add(type="SUN")
    sun = bpy.context.object
    sun.data.energy, sun.data.angle = 3.1, .16
    sun.data.color = (1, .82, .59)
    sun.rotation_euler = Vector((.5, -.8, -1)).to_track_quat("-Z", "Y").to_euler()
    for i, (az, el) in enumerate(((180, 5), (146, 51), (90, 10), (-33, 51))):
        turn = (Matrix.Translation((3.1*i-4.65, 0, 0))
                @ Matrix.Rotation(radians(el-90), 4, "X")
                @ Matrix.Rotation(radians(az), 4, "Z")
                @ Matrix.Translation((0, -.45, -.91)))
        for obj in pieces:
            if obj.name == "Plates":
                continue
            clone = obj.copy()
            scene.collection.objects.link(clone)
            clone.hide_render = False
            clone.matrix_world = turn @ obj.matrix_world
            if i == 3 and obj.name == "Vents":
                clone.scale = (1.4,)*3
    scene.render.filepath = os.path.join(kit.ROOT, "art_src", "preview", "foes_stake_no_plates.png")
    bpy.ops.render.render(write_still=True)


inspect_unarmored()
