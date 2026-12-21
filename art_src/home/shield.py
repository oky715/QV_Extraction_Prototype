"""방패벽. 방패차의 경사진 충각을 세 조각으로 나누고 같은 주홍 사선을 남겼다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import kit
from kit import GRAPHITE, INK, IVORY, SHELL_D, VERMILION, box, mat, node
from home._facility import section
from home._salvage import finish, rounded

body = node("Body")
for s in (-1, 1):
    box(body, (.34, .186, .993), (.771*s, .093, -.033), GRAPHITE, bevel=.047)
    box(body, (.22, .745, .213), (.771*s, .426, -.322), SHELL_D,
        rot=(17, 0, 0), taper=(.67, .76), bevel=.036)
box(body, (2.163, .172, .325), (0, .157, .049), INK, bevel=.037)
box(body, (2.103, .162, .224), (0, .838, -.181), GRAPHITE, bevel=.028)

for i in (-1, 0, 1):
    # 상부의 접힌 면까지 같은 도장을 이어 배치 방향이 달라도 띠가 남는다.
    rows = [(.114, .611, .331, .09, .064), (.175, .706, .396, .027, .098),
            (.258, .751, .41, -.015, .117), (.982, .751, .299, -.188, .131),
            (1.161, .751, .248, -.251, .134), (1.296, .727, .151, -.295, .12),
            (1.355, .674, .049, -.3, .091), (1.38, .592, -.013, -.259, .081)]
    rings = [[(i*.774+x, y, (front+back)/2+z-abs(i)*.063-i*x*.135)
              for x, z in rounded(w, front-back, cut, 2)] for y, w, front, back, cut in rows]
    plate = section(body, rings, [IVORY]*(len(rows)-1))
    plate.data.materials.append(mat(VERMILION))
    bm = bmesh.new()
    bm.from_mesh(plate.data)
    normal = kit._b((1, .58, -.15))
    for x in (.102, .434):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                               plane_co=(x, 0, 0), plane_no=normal)
    for face in bm.faces:
        if .102 < normal.dot(face.calc_center_median()) < .434:
            face.material_index = 1
    bm.to_mesh(plate.data)
    bm.free()
for y in (.827, .958):
    box(body, (.278, .067, .055), (.761, y, .25+(.982-y)*.153), GRAPHITE,
        bevel=0, rot=(-8.7, 7.7, 0))
finish("shield")
