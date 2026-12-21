"""껍질 화분. 딱정이 세 대의 등을 바닥으로 돌리고 폭약통 마개를 배수구로 쓴다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from math import tau
import bpy
import kit
from mathutils import Matrix
from kit import GRAPHITE, INK, SHELL, SHELL_D, VERMILION, cyl, node
from home._facility import move, section
from home._garden import leaf
from home._salvage import rounded, finish

body = node("Body")
for i in range(3):
    start = len(kit._nodes[body][1])
    # 딱정이 몸체의 아래위 순서를 뒤집고 열린 배 쪽에 흙과 금속 턱을 남긴다.
    profile = [
        (0, .362, .403, .083, SHELL), (.06, .449, .509, .107, SHELL_D),
        (.164, .482, .551, .116, GRAPHITE), (.243, .453, .509, .104, GRAPHITE),
        (.295, .418, .474, .095, SHELL), (.304, .356, .412, .087, INK),
        (.256, .337, .391, .084, INK), (.245, .31, .362, .072, None)]
    section(body, [[(x, y, z) for x, z in rounded(w, d, r)]
                   for y, w, d, r, _ in profile], [row[-1] for row in profile[:-1]])
    cyl(body, .086, .235, (0, .174, .274), VERMILION, axis="x", sides=16, bevel=0)
    for s in (-1, 1):
        cyl(body, .09, .062, (s*.14, .174, .274), INK, axis="x", sides=12, bevel=0)
        cyl(body, .052, .058, (s*.17, .174, .274), SHELL, axis="x", sides=6, bevel=0)
    for j, (length, h, w) in enumerate(((.215, .225, .082), (.197, .311, .082),
                                       (.205, .26, .088), (.127, .408, .081),
                                       (.173, .354, .076), (.091, .519, .084))):
        leaf(body, 0, 0, j*138+i*24, length*1.12, h*(1-i*.1), w, (-1)**j*.38)
        kit._nodes[body][1][-1].location.z -= .329
    bpy.context.view_layer.update()
    angle = tau*i/3 - tau*3/8
    transform = (Matrix.Rotation(angle, 4, 'Z') @ Matrix.Translation(kit._b((0, 0, .28)))
                 @ Matrix.Diagonal((.84, .84, 1, 1)))
    for obj in kit._nodes[body][1][start:]:
        obj.matrix_world = transform @ obj.matrix_world
# 앞쪽 두 원통의 마개까지 포함한 외곽 중심을 칸 가운데로 맞춘다.
move(body, (-.044, 0, -.044))
finish("pot")
