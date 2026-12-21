"""HOME_VIEWS=1로 빌드하면 내보낸 뒤 거점 두 카메라의 시설 부분만 확대한다."""
import os
from math import radians, tan
import bpy
from kit import ROOT, _b


def render(name):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 5
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.render.resolution_x = scene.render.resolution_y = 480
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("Yard")
    scene.world.use_nodes = True
    tree = scene.world.node_tree
    sky = tree.nodes.new("ShaderNodeMixRGB")
    sky.inputs[1].default_value = (.37, .51, .62, 1)
    sky.inputs[2].default_value = (.014, .022, .025, 1)
    tree.links.new(tree.nodes.new("ShaderNodeLightPath").outputs["Is Camera Ray"], sky.inputs[0])
    tree.links.new(sky.outputs[0], tree.nodes.get("Background").inputs["Color"])
    bpy.ops.object.light_add(type="SUN")
    sun = bpy.context.object
    sun.data.energy = 3.7
    sun.data.color = (1, .8, .56)
    sun.data.angle = .12
    sun.rotation_euler = _b((-.69, -.68, .237)).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.object.camera_add()
    cam = scene.camera = bpy.context.object
    x = -4.2 if name.startswith(("bench", "garden")) else 4.2
    z = 4.2 if name.startswith(("garden", "store")) else -4.2
    origin = _b((x, 0, z))
    for mode, eye, target in (("home", (17, 16.5, 17), (3.6, -1.6, -3.6)),
                              ("edit", (17.4, 23.6, 17.4), (1.3, -.2, 1.3))):
        cam.location = _b(eye) - origin
        cam.rotation_euler = (_b(target)-_b(eye)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()
        # 원래 시선과 원근을 유지하고 필름의 중심만 시설로 옮긴다.
        p = cam.matrix_world.inverted() @ _b((0, .7, 0))
        crop = (.39 if mode == "home" else .31) if z > 0 else .27
        width = 2*tan(radians(16)) * crop
        cam.data.lens = cam.data.sensor_width / width
        cam.data.shift_x = p.x / (-p.z * width)
        cam.data.shift_y = p.y / (-p.z * width)
        scene.render.filepath = os.path.join(ROOT, "art_src", "preview", name+"_"+mode+".png")
        bpy.ops.render.render(write_still=True)
