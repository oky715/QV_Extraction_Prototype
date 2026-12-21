"""선별기 분리 상태 검수용. build.ps1 foes/sorter 실행 시 GLB 저장 후 호출."""
import os
from math import radians

import bpy
from mathutils import Matrix, Vector
from kit import ROOT, mat


def render_states():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 5
    scene.cycles.max_bounces = 1
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 336
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("Inspection")
    scene.world.use_nodes = True
    graph = scene.world.node_tree
    bg = graph.nodes.get("Background")
    sky = graph.nodes.new("ShaderNodeMixRGB")
    sky.inputs[1].default_value = (.51,.63,.77,1)
    sky.inputs[2].default_value = (.016,.023,.029,1)
    graph.links.new(graph.nodes.new("ShaderNodeLightPath").outputs["Is Camera Ray"], sky.inputs[0])
    graph.links.new(sky.outputs[0], bg.inputs["Color"])

    originals = list(scene.objects)
    for obj in originals:
        obj.hide_render = True
        if obj.name == "Eye":
            obj.data.materials[0] = mat("ff4d3d", 2.2)
    bpy.ops.object.camera_add(location=(0,0,15))
    scene.camera = bpy.context.object
    scene.camera.data.type = "ORTHO"
    scene.camera.data.ortho_scale = 20
    bpy.ops.object.light_add(type="SUN", location=(0,0,10))
    sun = bpy.context.object
    sun.data.energy = 3.1
    sun.data.color = (1,.82,.59)
    sun.data.angle = .16
    sun.rotation_euler = Vector((.5,-.8,-1)).to_track_quat("-Z","Y").to_euler()

    # 각 칸은 동일 축척의 정면, 앞 위, 뒤 위, 수직 시점이다.
    copies = []
    for i, (az, el) in enumerate(((180, 0), (155, 51), (-28, 43), (180, 90))):
        turn = (Matrix.Translation((5*i-7.5, 0, 0))
                @ Matrix.Rotation(radians(el-90), 4, "X")
                @ Matrix.Rotation(radians(az), 4, "Z")
                @ Matrix.Translation((0, 0, -1.63)))
        for obj in originals:
            clone = obj.copy()
            scene.collection.objects.link(clone)
            copies.append((obj, clone, turn))
    down = Matrix.Translation((0, 0, -1))
    states = [("closed", (), False), ("down", (), True)]
    for part in ("shield", "gun_l", "gun_r", "press", "hatch", "core"):
        states.append(("no_"+part, ("Part_"+part,), part == "core"))
    states.append(("mounts", tuple(o.name for o in originals if o.name.startswith("Part_")), False))
    for key, missing, hot in states:
        for obj, clone, turn in copies:
            clone.hide_render = obj.name in missing or (obj.name == "Vents" and not hot)
            world = obj.matrix_world
            if hot and obj.name == "Part_shield":
                world = down @ world
            clone.matrix_world = turn @ world
        scene.render.filepath = os.path.join(ROOT, "art_src", "preview", "foes_sorter_"+key+".png")
        bpy.ops.render.render(write_still=True)
