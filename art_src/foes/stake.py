"""말뚝포. 거푸집 기단에 고정된 포좌와 -Z를 겨누는 단일 포신."""
import os
import sys
from math import cos, radians, sin, tau

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import (CONCRETE, CONCRETE_D, CONCRETE_L, GRAPHITE, INK, IVORY,
                 MUSTARD, SHELL, SHELL_D, TEAL, box, export, mat, node)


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


def drum(at, profile, rot=(0, 0, 0), sides=20, parent="Body"):
    angles = [i*tau/sides for i in range(sides)]
    rings = [[(r*cos(a), y, r*sin(a)) for a in angles] for y, r, _ in profile]
    loft(parent, at, rings, [color for _, _, color in profile], rot)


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
        return [(x*c-z*s, y, (z*c+x*s)*.90) for c, s in ((1, 0), (0, 1), (-1, 0), (0, -1))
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
    drum((0, 0, .05), [
        (.432, .499, GRAPHITE), (.52, .499, INK), (.54, .423, INK),
        (.606, .423, SHELL_D), (.651, .458, SHELL_D), (.714, .458, GRAPHITE),
        (.79, .365, GRAPHITE), (.91, .365, INK), (.974, .438, INK)
    ], sides=24)


AXIS = 1.2  # 게임의 레이저 시작 높이


def cannon():
    # 포탑을 뒤로 물려 포미부터 포구까지 한 줄로 드러낸다. 마지막 단면은 포구 안쪽.
    drum((0, AXIS, 0), [
        (-.14, .292, INK), (.105, .292, GRAPHITE), (.17, .257, INK),
        (.235, .257, INK), (.265, .219, GRAPHITE), (1.34, .219, INK),
        (1.405, .219, GRAPHITE), (1.457, .254, GRAPHITE), (1.53, .254, MUSTARD),
        (1.65, .254, GRAPHITE), (1.757, .254, CONCRETE_D), (1.8, .214, CONCRETE_L),
        (1.8, .161, INK), (1.577, .161, INK)
    ], (-90, 0, 0), sides=24)
    # 밝은 가늠대가 어두운 포신의 윗선을 따라 끊기지 않게 한다.
    box(body, (.128, .068, 1.07), (0, AXIS+.219, -.817), MUSTARD, bevel=.019)


def turret():
    # 낮고 넓은 포미와 경사진 주물 덮개. 장갑 뒤에도 닫힌 면이 이어진다.
    loft(body, (0, 0, 0), [
        rounded(.842, .88, -.065, .51, .165),
        rounded(.934, 1.18, -.074, .637, .19),
        rounded(1.19, 1.29, -.047, .68, .164),
        rounded(1.267, 1.31, -.05, .688, .163),
        rounded(1.291, 1.413, -.08, .699, .184),
        rounded(1.365, 1.413, -.08, .699, .184),
        rounded(1.483, 1.209, .035, .631, .156),
        rounded(1.508, 1.125, .076, .586, .139)
    ], [GRAPHITE, SHELL_D, INK, CONCRETE_D, MUSTARD, CONCRETE, CONCRETE_L, CONCRETE])
    plates = node("Plates")
    for side in (-1, 1):
        # 포축 양옆의 짧은 방호판만 파괴된다. 그 아래는 검은 축받이.
        drum((side*.461, 1.099, 0), [
            (-.05, .14, INK), (.073, .14, GRAPHITE), (.101, .109, INK),
            (.101, .076, CONCRETE_D), (.113, .065, CONCRETE_D)
        ], (-90, 0, 0), sides=16)
        loft(plates, (side*.488, 0, 0), [
            rounded(.932, .279, -.103, .211, .081),
            rounded(.992, .377, -.16, .291, .111),
            rounded(1.209, .427, -.173, .317, .119),
            rounded(1.259, .359, -.13, .279, .109)
        ], [IVORY]*4)


def rangefinder():
    # 포탑 한쪽 경사면에 박은 단안 거리계. 상태색은 게임이 렌즈에만 입힌다.
    at = (.441, 1.427, .041)
    tilt = (-49, 0, 0)
    drum(at, [(-.144, .151, GRAPHITE), (.053, .151, INK),
              (.08, .125, INK), (.08, .089, INK)], tilt)
    eye = node("Eye", (.441, 1.48, -.02))
    drum(at, [(.07, .097, SHELL), (.095, .09, SHELL), (.106, .073, SHELL)],
         tilt, sides=16, parent=eye)


def exhaust():
    # 하우징 안에 배기창 두 개가 함께 1.4배까지 커질 공간을 둔다.
    angle = 14
    deck = (0, 1.519, .475)
    loft(body, deck, [
        rounded(-.256, .779, -.227, .237, .098),
        rounded(.028, .866, -.239, .255, .116),
        rounded(.069, .807, -.211, .224, .096),
        rounded(.069, .728, -.185, .19, .063),
        rounded(.047, .687, -.172, .177, .054)
    ], [CONCRETE_D, GRAPHITE, GRAPHITE, INK, INK], (angle, 0, 0))
    c, s = cos(radians(angle)), sin(radians(angle))
    center = (0, deck[1]+.062*c, deck[2]+.062*s)
    vents = node("Vents", center)
    for z in (-.071, .071):
        box(vents, (.452, .059, .081), (0, center[1]-z*s, center[2]+z*c),
            TEAL, glow=1.6, bevel=.016, rot=(angle, 0, 0))


body = node("Body")
footing()
turret()
cannon()
rangefinder()
exhaust()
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
