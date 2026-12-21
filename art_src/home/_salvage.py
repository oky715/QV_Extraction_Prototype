"""거점 장식용 단면과 배치 시점 검사. 길이는 m, 높이는 바닥에서 잰다."""
from math import cos, sin, tau
import os
import bpy
import kit
from home._facility import section


def rounded(width, depth, r, steps=2):
    for i, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(steps+1):
            a = (i + j/steps)*tau/4
            yield sx*(width/2-r)+r*cos(a), sz*(depth/2-r)+r*sin(a)


def casting(body, profile, x=0, z=0, steps=1):
    rings = [[(x+u, y, z+v) for u, v in rounded(w, d, cut, steps)]
             for y, w, d, cut, _ in profile]
    return section(body, rings, [row[-1] for row in profile[:-1]])


def finish(name):
    kit.export("home/" + name)
    if os.getenv("HOME_VIEWS"):
        inspect(name)


def inspect(name):
    """내보낸 뒤에만 카메라를 추가한다. tests/auto.gd의 첫 배치에서 잘라 본다."""
    x, z = {
        "shelf": (1.8, 3.6), "crane": (3.6, -1.2), "fan": (-1.8, 4.2),
        "dynamo": (-1.2, -4.8), "lamp": (-6.6, -.6), "shield": (-6, -6.6),
        "pot": (1.8, .6), "mast": (6.6, .6), "sandbag": (-6.6, .6)
    }[name]
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 6
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.render.resolution_x = scene.render.resolution_y = 384
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("Yard")
    scene.world.use_nodes = True
    graph = scene.world.node_tree
    sky = graph.nodes.new("ShaderNodeMixRGB")
    sky.inputs[1].default_value = (.37, .51, .62, 1)
    sky.inputs[2].default_value = (.014, .022, .025, 1)
    graph.links.new(graph.nodes.new("ShaderNodeLightPath").outputs["Is Camera Ray"], sky.inputs[0])
    graph.links.new(sky.outputs[0], graph.nodes["Background"].inputs["Color"])
    corners = [kit._b((x, 0, z)) + v.co for v in bpy.data.objects["Body"].data.vertices]
    bpy.ops.object.light_add(type="SUN")
    sun = bpy.context.object
    sun.data.energy, sun.data.angle = 3.7, .12
    sun.data.color = (1, .8, .56)
    sun.rotation_euler = kit._b((-.69, -.68, .237)).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.object.camera_add()
    cam = scene.camera = bpy.context.object
    for mode, eye, target in (("home", (17, 16.5, 17), (3.6, -1.6, -3.6)),
                              ("edit", (17.4, 23.6, 17.4), (1.3, -.2, 1.3))):
        cam.location = kit._b(eye)
        cam.rotation_euler = (kit._b(target)-cam.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()
        view = cam.matrix_world.inverted()
        points = [view @ v for v in corners]
        limits = [(min(q), max(q)) for q in ([p[i]/-p.z for p in points] for i in (0, 1))]
        width = max(b-a for a, b in limits)*1.2
        cam.data.lens = cam.data.sensor_width / width
        cam.data.shift_x, cam.data.shift_y = [(a+b)/2/width for a, b in limits]
        cam.location -= kit._b((x, 0, z))
        scene.render.filepath = os.path.join(kit.ROOT, "art_src", "preview", name+"_"+mode+".png")
        bpy.ops.render.render(write_still=True)
