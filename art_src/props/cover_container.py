"""발전 설비함. 둥근 덮개의 겨자색 띠는 옆판까지 이어진다."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
from kit import GRAPHITE, INK, MUSTARD, SHELL, SHELL_D, box, export, mat, node

body = node("Body")
box(body, (1.81, .19, 1.72), (0, .095, 0), GRAPHITE, bevel=0)
case = box(body, (1.9, .78, 1.84), (0, .49, 0), SHELL_D, bevel=.13)
case.modifiers["bevel"].segments = 2
box(body, (1.91, .12, 1.85), (0, .84, 0), INK, bevel=.035)
hood = box(body, (1.96, .28, 1.9), (0, .99, 0), SHELL, bevel=.084)
hood.modifiers["bevel"].segments = 2

# 3차원 띠를 덧씌우지 않고 도장 경계에서 면을 나눈다.
hood.data.materials.append(mat(MUSTARD))
bm = bmesh.new()
bm.from_mesh(hood.data)
for x in (-.58, -.36):
    bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                           plane_co=(x, 0, 0), plane_no=(1, 0, 0))
for face in bm.faces:
    if -.58 < face.calc_center_median().x < -.36:
        face.material_index = 1
bm.to_mesh(hood.data)
bm.free()

for sign in (-1, 1):
    box(body, (.52, .22, .06), (.25, .73, sign*.909), GRAPHITE, bevel=0)
    box(body, (.31, .08, .06), (.25, .74, sign*.92), INK, bevel=0)
for z in (-.57, -.39, -.21, -.03):
    box(body, (.68, .055, .105), (.38, 1.112, z), GRAPHITE, bevel=0)
export("props/cover_container")
