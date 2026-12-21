"""솔개. 몸 중심이 원점이고 탐지등이 -Z를 본다."""
import os
import sys
from math import cos, sin, tau

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bpy
import kit
from kit import GRAPHITE, INK, SHELL, SHELL_D, TEAL, VERMILION, box, export, mat, node


body = node("Body")


def lathe(at, profile, sides=20, hollow=False, tilt=0, parent=body, nose=False):
    """반지름, 높이, 다음 단면까지의 도색. 덕트는 안벽까지 이어 속을 비운다."""
    angles = [tau*i/sides for i in range(sides)]
    # 앞쪽 외피를 뒤로 물려 탐지등을 가리지 않는다.
    verts = [kit._b((r*cos(a), y, r*sin(a)*(.68 if nose and sin(a) < 0 else 1)))
             for r, y, _ in profile for a in angles]
    faces, paint = [], []
    for i in range(len(profile) if hollow else len(profile)-1):
        start, end = i*sides, (i+1)*sides % len(verts)
        for j in range(sides):
            k = (j+1) % sides
            faces.append((start+j, end+j, end+k, start+k))
            front = sides*3//4
            stripe = nose and i >= 3 and j in (front-1, front)
            paint.append(VERMILION if stripe else profile[i][2])
    if not hollow:
        faces.extend([tuple(range(sides)), tuple(reversed(range(len(verts)-sides, len(verts))))])
        paint.extend([profile[0][2], profile[-1][2]])
    mesh = bpy.data.meshes.new("Housing")
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("Housing", mesh)
    bpy.context.collection.objects.link(obj)
    palette = list(dict.fromkeys(paint))
    kit._finish(parent, obj, at, palette[0], 0, 0, (tilt, 0, 0))
    for color in palette[1:]:
        mesh.materials.append(mat(color))
    for face, color in zip(mesh.polygons, paint):
        face.material_index = palette.index(color)
    return obj


# 얇은 허리 띠를 경계로 아래는 구동부, 위는 둥근 프레스 외피다.
lathe((0, 0, .103), [
    (.19, -.134, GRAPHITE), (.33, -.074, SHELL_D), (.385, -.015, INK),
    (.385, .026, SHELL), (.398, .048, SHELL), (.37, .105, SHELL),
    (.28, .156, SHELL), (.09, .173, SHELL)
], sides=24, nose=True)


def rotor(side):
    x, z = .716*side, .045
    # 아래로 꺾인 지지대가 프로펠러 아래에서 모터의 축을 받친다.
    box(body, (.57, .106, .19), (.49*side, .005, z), SHELL_D,
        bevel=.031, rot=(0, 0, 7*side), taper=(1, .76))
    box(body, (.184, .182, .188), (.358*side, .081, z), GRAPHITE,
        bevel=.032, rot=(0, 0, 12*side), taper=(.87, .75))
    lathe((x, 0, z), [
        (.078, -.022, GRAPHITE), (.103, .044, GRAPHITE), (.084, .192, SHELL),
        (.084, .251, SHELL), (.059, .272, GRAPHITE)
    ], sides=10)
    lathe((x, 0, z), [
        (.303, .122, GRAPHITE), (.334, .154, SHELL_D), (.334, .204, SHELL),
        (.309, .232, SHELL), (.268, .232, INK), (.268, .122, GRAPHITE)
    ], sides=24, hollow=True)
    # 날개 끝이 뒤로 쓸리는 삼엽 프로펠러. 양쪽의 피치와 회전 방향을 반대로 한다.
    for i in range(3):
        a = tau*i/3 + .18
        blade = box(body, (.18, .032, .101), (x+side*.145*cos(a), .189, z+.145*sin(a)),
                    SHELL, bevel=0, rot=(14, -side*a*360/tau, 0))
        for vertex in blade.data.vertices:
            p = vertex.co
            tip = side*p.x > 0
            p.y = p.y*(1.12 if tip else .57) - (.028 if tip else -.018)


for side in (-1, 1):
    rotor(side)

# 앞 아래의 렌즈를 앞턱 밖으로 빼서 위에서도 유리 면이 보이게 한다.
mount = (0, -.005, -.248)
lathe(mount, [
    (.10, -.142, SHELL_D), (.16, -.077, GRAPHITE), (.165, -.009, INK),
    (.149, .024, INK), (.115, .024, INK)
], sides=16, tilt=-46)
eye = node("Eye", (0, .022, -.277))
lathe(mount, [(.116, .019, SHELL), (.11, .05, SHELL), (.083, .064, SHELL)],
      sides=16, tilt=-46, parent=eye)

# 짧은 꼬리 안정판.
box(body, (.102, .23, .27), (0, .136, .413), SHELL_D,
    bevel=.026, taper=(.82, .64), rot=(-15, 0, 0))

# 솔개는 기절할 때만 전 방향 약점이다. 평소엔 두 발광부가 덮개 안에
# 묻히고, 게임이 Vents를 1.10~1.40배로 키울 때만 위로 나온다.
box(body, (.418, .115, .25), (0, .14, .18), INK, bevel=.034)
box(body, (.362, .051, .05), (0, .179, .18), SHELL_D, bevel=0)
vents = node("Vents", (0, .108, .18))
for z in (.133, .227):
    box(vents, (.271, .17, .067), (0, .108, z), TEAL, glow=1.6, bevel=0)

export("foes/kite")


def inspect_vents():
    """내보낸 뒤에만 게임의 기절 자세와 맥동 양 끝을 나란히 렌더링한다."""
    from mathutils import Matrix, Vector

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 6
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.render.resolution_x, scene.render.resolution_y = 1200, 304
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("Inspection")
    scene.world.use_nodes = True
    graph = scene.world.node_tree
    sky = graph.nodes.new("ShaderNodeMixRGB")
    sky.inputs[1].default_value = (.51, .63, .77, 1)
    sky.inputs[2].default_value = (.016, .023, .029, 1)
    graph.links.new(graph.nodes.new("ShaderNodeLightPath").outputs["Is Camera Ray"], sky.inputs[0])
    graph.links.new(sky.outputs[0], graph.nodes["Background"].inputs["Color"])
    parts = list(scene.objects)
    for obj in parts:
        obj.hide_render = True
        if obj.name == "Eye":
            obj.data.materials[0] = mat("ff4d3d", 2.2)
    bpy.ops.object.camera_add(location=(0, 0, 10))
    scene.camera = bpy.context.object
    scene.camera.data.type = "ORTHO"
    scene.camera.data.ortho_scale = 7.35
    bpy.ops.object.light_add(type="SUN")
    sun = bpy.context.object
    sun.data.energy, sun.data.angle = 3.1, .16
    sun.rotation_euler = Vector((.5, -.8, -1)).to_track_quat("-Z", "Y").to_euler()
    for i, scale in enumerate((1, 1.1, 1.4)):
        view = (Matrix.Translation((2.45*(i-1), 0, 0))
                @ Matrix.Rotation(.9-tau/4, 4, "X")
                @ Matrix.Rotation(tau/2-.4, 4, "Z")
                @ Matrix.Rotation(.16 if i else 0, 4, "X"))
        for obj in parts:
            clone = obj.copy()
            scene.collection.objects.link(clone)
            clone.hide_render = False
            clone.matrix_world = view @ obj.matrix_world
            if obj.name == "Vents":
                clone.scale = (scale,)*3
    scene.render.filepath = os.path.join(kit.ROOT, "art_src", "preview", "foes_kite_stun.png")
    bpy.ops.render.render(write_still=True)


inspect_vents()
