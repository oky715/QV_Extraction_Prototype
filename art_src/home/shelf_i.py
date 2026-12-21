"""장갑판 선반. 세 장의 가슴판을 가로대 위에 눕혀 윗단으로 쓴다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
from kit import GRAPHITE, INK, IVORY, OLIVE, SAND, SHELL_D, VERMILION, box, export, mat, node
from home._cargo import cargo
from home._salvage import casting

body = node("Body")
for s in (-1, 1):
    for t in (-1, 1):
        box(body, (.132, .97, .132), (1.65*s, .485, .444*t), GRAPHITE, bevel=.018)
        box(body, (.176, .144, .181), (1.65*s, .072, .444*t), SHELL_D, bevel=0)
    box(body, (3.409, .135, .137), (0, .793, s*.404), GRAPHITE)
    box(body, (.104, .918, .113), (s*1.643, .48, 0), SHELL_D,
        rot=(52*s, 0, 0), bevel=0)
box(body, (3.414, .114, 1.003), (0, .143, 0), SHELL_D)
profile = [(.822, 1.09, .963, .118, SHELL_D), (.879, 1.142, 1.07, .135, IVORY),
           (1.005, 1.142, 1.07, .135, IVORY), (1.071, 1.033, .963, .125, None)]
for x in (-1.16, 1.16):
    casting(body, profile, x=x, steps=2)

# 가운데 판의 사선을 파수병처럼 둥근 턱 너머까지 칠한다.
plate = casting(body, profile, steps=2)
plate.data.materials.append(mat(VERMILION))
bm = bmesh.new()
bm.from_mesh(plate.data)
for x in (-.285, -.116):
    bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                           plane_co=(x, 0, 0), plane_no=(1, -.19, 0))
for face in bm.faces:
    p = face.calc_center_median()
    if -.285 < p.x-.19*p.y < -.116 and face.material_index == 1:
        face.material_index = 2
bm.to_mesh(plate.data)
bm.free()
for z in (.118, .23):
    box(body, (.215, .052, .059), (.28, 1.049, z), INK, bevel=0)
for s in (-1, 1):
    cargo(body, .775*s, .197, 0, 1.442, SAND if s < 0 else OLIVE, mark=False)
    cargo(body, 1.094*s, 1.068, 0, .974, OLIVE if s < 0 else SAND, mark=False)

export("home/shelf_i")
