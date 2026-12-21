"""방패차. 앞(-Z)의 일체형 충각만 떨어지고 차대와 광학창은 남는다."""
import os
import sys
from math import cos, sin, radians, tau

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import (GRAPHITE, INK, IVORY, SHELL, SHELL_D, TEAL, VERMILION,
                 box, export, mat, node)


def casing(parent, at, rings, colors, rot=(0, 0, 0), glow=0, loop=False):
    """아래에서 위로 단면을 잇는다. 고리는 안쪽 벽까지 돌아 첫 단면에 닫는다."""
    n = len(rings[0])
    verts = [kit._b(v) for ring in rings for v in ring]
    faces, paint = [], []
    for i in range(len(rings) if loop else len(rings) - 1):
        for j in range(n):
            a, b = i*n+j, i*n+(j+1) % n
            faces.append((a, (a+n) % len(verts), (b+n) % len(verts), b))
            paint.append(colors[i])
    if not loop:
        faces.extend([tuple(range(n)), tuple(range(len(verts)-1, len(verts)-n-1, -1))])
        paint.extend([colors[0], colors[-1]])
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


def rounded(y, width, near, far, radius):
    ring = []
    for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(4):
            a = (i+j/3)*tau/4
            ring.append((sx*(width/2-radius)+radius*cos(a), y,
                         (far if sz > 0 else near)-sz*radius+radius*sin(a)))
    return ring


def radial(parent, at, profile, rot, sides=24, **opts):
    angles = [tau*i/sides for i in range(sides)]
    rings = [[(r*cos(a), y, r*sin(a)) for a in angles] for y, r, _ in profile]
    return casing(parent, at, rings, [p[2] for p in profile], rot, **opts)


def shield():
    # 면을 두 번 잘라 도장한다. 앞에서 윗턱까지 이어지는 사선에 덧댄 면이 없다.
    plates = node("Plates")
    rows = [
        (.125, 2.00, -.961, -.74, .086), (.181, 2.16, -1.031, -.678, .136),
        (.272, 2.23, -1.04, -.647, .157), (1.088, 2.30, -.916, -.386, .215),
        (1.276, 2.30, -.864, -.322, .221), (1.417, 2.24, -.763, -.275, .20),
        (1.480, 2.10, -.655, -.266, .156), (1.503, 1.98, -.585, -.302, .117),
    ]
    plate = casing(plates, (0, 0, 0), [rounded(*row) for row in rows], [IVORY]*len(rows))
    plate.data.materials.append(mat(VERMILION))
    bm = bmesh.new()
    bm.from_mesh(plate.data)
    normal = kit._b((1, -.53, -.26))
    for x in (-.812, -.487):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                               plane_co=(x, 0, 0), plane_no=normal)
    for f in bm.faces:
        if -.812 < normal.dot(f.calc_center_median()) < -.487:
            f.material_index = 1
    bm.to_mesh(plate.data)
    bm.free()
    for y in (.88, 1.012):
        box(plates, (.268, .069, .052), (.665, y, -.916 + (y-1.088)*.152),
            GRAPHITE, bevel=0, rot=(8.64, 0, 0))


def track(side):
    # 양 끝 구동륜을 따라 둥글게 감긴 벨트와 접지판.
    x = side*.817
    def belt(h, r):
        return [(r*cos(a), h, z+r*sin(a)) for z, start in ((.43, 0), (-.43, 8))
                for a in (tau*i/16 for i in range(start, start+9))]
    turn = (0, 0, -90*side)
    casing(body, (x, .419, .157),
           [belt(-.21, .357), belt(.194, .357),
            belt(.223, .325), belt(.223, .274), belt(.185, .255)],
           [INK, GRAPHITE, GRAPHITE, INK, INK], turn)
    for z in (-.273, .587):
        radial(body, (x, .419, z), [(.175, .251, SHELL_D), (.245, .22, GRAPHITE),
               (.245, .132, SHELL), (.274, .106, SHELL)],
               turn, sides=16)
    radial(body, (x, .419, .157), [(.175, .165, SHELL_D), (.25, .155, SHELL_D),
            (.25, .089, GRAPHITE)], turn, sides=16)
    for direction in (-1, 1):
        for i in range(4):
            box(body, (.427, .052, .151), (x, .419+direction*.363, .157+(i-1.5)*.215),
                GRAPHITE, bevel=0)
        for i in range(-2, 3):
            angle = 90*direction + i*36
            a = radians(angle)
            # 직선부와 만나는 끝판의 모서리도 바닥 기준선 위에 둔다.
            box(body, (.427, .052, .122 if abs(i) == 2 else .151),
                (x, .419+.363*cos(a), .157+direction*.43+.363*sin(a)),
                GRAPHITE, bevel=0, rot=(angle, 0, 0))
    # 상부 덮개와 궤도 사이의 검은 틈.
    cover = box(body, (.482, .335, 1.31), (side*.791, .966, .148),
                SHELL, taper=(.85, .84), bevel=.092, rot=(5, 0, 0))
    cover.modifiers["bevel"].segments = 2
    for z in (.32, .463, .606):
        box(body, (.249, .053, .077), (side*.8, 1.117-(z-.148)*.087, z),
            GRAPHITE, bevel=0, rot=(5, 0, 0))


body = node("Body")
box(body, (1.49, .476, 1.35), (0, .495, .079), INK, bevel=.085)
hull = box(body, (1.503, .83, 1.424), (0, .80, .091), SHELL_D,
           bevel=.119, taper=(.81, .91), rot=(8, 0, 0))
hull.modifiers["bevel"].segments = 2
# 터빈 아래쪽으로 이어지는 후방 배기 덕트.
box(body, (.942, .392, .185), (0, .778, .765), INK, bevel=.052, rot=(8, 0, 0))
for y in (.706, .85):
    box(body, (.789, .077, .139), (0, y, .861-(y-.778)*.141),
        GRAPHITE, bevel=.021, rot=(19, 0, 0))
# 방패가 떨어지면 남는 밀폐 격벽, 중앙 흡입구와 양쪽 완충기.
box(body, (1.447, .876, .342), (0, .883, -.478), SHELL, bevel=.094,
    rot=(10, 0, 0), taper=(.93, 1))
box(body, (.695, .57, .218), (0, .878, -.593), INK, bevel=.06, rot=(10, 0, 0))
for y in (.711, .878, 1.045):
    box(body, (.557, .092, .111), (0, y, -.692+(y-.878)*.176),
        SHELL_D, bevel=0, rot=(19, 0, 0))
for s in (-1, 1):
    track(s)
    box(body, (.317, .737, .245), (s*.512, .895, -.569), GRAPHITE,
        rot=(10, 0, 0), bevel=.062)
    radial(body, (s*.51, .862, -.603), [
        (.03, .19, SHELL_D), (.137, .19, SHELL), (.163, .158, GRAPHITE),
        (.163, .111, INK), (.177, .092, SHELL_D)], (-80, 0, 0), sides=16)

shield()
# 광학창은 방패의 윗선에 밀착해 머리가 따로 솟지 않는다.
scanner = (0, 1.528, -.265)
tilt = (-59, 0, 0)
casing(body, scanner, [
    rounded(-.252, .846, -.164, .179, .124), rounded(-.183, 1.061, -.202, .202, .14),
    rounded(.063, 1.061, -.202, .202, .14), rounded(.112, .992, -.17, .179, .14),
    rounded(.146, .946, -.142, .154, .126)
], [SHELL_D, SHELL, GRAPHITE, INK, INK], tilt)
eye = node("Eye", (0, 1.61, -.398))
casing(eye, scanner, [rounded(.127, .792, -.072, .078, .065),
                      rounded(.172, .762, -.061, .068, .057)], [SHELL]*2, tilt)

# 뒤로 기울인 환형 터빈. 발광부의 확대 중심은 엔진 축 위에 둔다.
engine = (0, 1.459, .478)
axis = (23, 0, 0)
radial(body, engine, [
    (-.591, .431, GRAPHITE), (-.308, .506, SHELL_D), (-.196, .536, GRAPHITE),
    (-.128, .536, SHELL), (-.052, .525, SHELL), (-.011, .482, GRAPHITE),
    (-.011, .432, INK), (-.048, .40, INK), (-.048, .19, GRAPHITE),
    (.002, .151, SHELL_D), (.002, .101, INK), (-.025, .078, INK)], axis)
vents = node("Vents", engine)
radial(vents, engine, [(-.057, .324, TEAL), (.003, .324, TEAL), (.022, .303, TEAL),
                       (.022, .232, TEAL), (.004, .211, TEAL), (-.057, .211, TEAL)],
       axis, glow=1.6, loop=True)
export("foes/bulwark")


def inspect_unarmored():
    """내보낸 네 메시에서 방패만 숨긴다. 마지막 칸은 배기구 최대 확대 상태."""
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
    scene.camera.data.ortho_scale = 12.8
    bpy.ops.object.light_add(type="SUN")
    sun = bpy.context.object
    sun.data.energy, sun.data.angle = 3.1, .16
    sun.data.color = (1, .82, .59)
    sun.rotation_euler = Vector((.5, -.8, -1)).to_track_quat("-Z", "Y").to_euler()
    for i, (az, el) in enumerate(((180, 6), (146, 51), (98, 17), (-33, 51))):
        turn = (Matrix.Translation((3.2*i-4.8, 0, 0))
                @ Matrix.Rotation(radians(el-90), 4, "X")
                @ Matrix.Rotation(radians(az), 4, "Z")
                @ Matrix.Translation((0, .08, -.9)))
        for obj in pieces:
            if obj.name == "Plates":
                continue
            clone = obj.copy()
            scene.collection.objects.link(clone)
            clone.hide_render = False
            clone.matrix_world = turn @ obj.matrix_world
            if i == 3 and obj.name == "Vents":
                clone.scale = (1.4,)*3
    scene.render.filepath = os.path.join(kit.ROOT, "art_src", "preview", "foes_bulwark_no_plates.png")
    bpy.ops.render.render(write_still=True)


inspect_unarmored()
