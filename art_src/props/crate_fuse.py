"""퓨즈 운송함. 열어도 뚜껑 도장은 남고 잠금등과 윗면 표시등은 함께 꺼진다."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
from kit import GRAPHITE, INK, SAND, VIOLET, box, export, mat, node

body = node("Body")
box(body, (.98, .50, .70), (0, .33, 0), SAND, bevel=.07)
box(body, (.98, .12, .66), (0, .06, 0), INK)
box(body, (.36, .20, .08), (0, .48, .35), GRAPHITE, bevel=.03)

lid = node("Lid", (0, .67, 0))
shell = box(lid, (.96, .15, .70), (0, .645, 0), SAND, bevel=.05, taper=(.95, .88))
for s in (-1, 1):
    box(body, (.16, .52, .76), (.44*s, .33, 0), GRAPHITE, bevel=.05)
    box(lid, (.17, .16, .74), (.43*s, .645, 0), GRAPHITE, bevel=.05, taper=(.95, .88))

# 설비함처럼 모서리를 따라 옆면까지 이어지는 도장.
shell.data.materials.append(mat(GRAPHITE))
shell.data.materials.append(mat(VIOLET))
bm = bmesh.new()
bm.from_mesh(shell.data)
for x in (-.32, -.265, -.065, -.01):
    bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                           plane_co=(x, 0, 0), plane_no=(1, 0, 0))
for face in bm.faces:
    x = face.calc_center_median().x
    if -.32 < x < -.01:
        face.material_index = 2 if -.265 < x < -.065 else 1
bm.to_mesh(shell.data)
bm.free()

# 잠금장치가 가려지는 각도에서도 보이도록 뚜껑에 퓨즈 확인창을 낸다.
# 열릴 때 검은 창틀은 뚜껑을 따라가고 두 광원은 Lamp와 함께 숨는다.
box(lid, (.30, .05, .16), (.17, .708, .13), GRAPHITE, bevel=.015)
lamp = node("Lamp", (0, .5, .4))
box(lamp, (.26, .10, .06), (0, .5, .4), VIOLET, glow=.85, bevel=.015)
box(lamp, (.18, .05, .08), (.17, .715, .13), VIOLET, glow=.85, bevel=.012)
export("props/crate_fuse")
