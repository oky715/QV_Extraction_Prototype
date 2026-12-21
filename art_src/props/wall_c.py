"""네 면의 설비 홈과 45도 처마 받침."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
from kit import CONCRETE_D, GRAPHITE, SHELL_D, box, cyl, export
from props._cast import Wall, side

wall = Wall()
for i in range(4):
    wall.recess(i, [
        (-.72, .63, .29, 1.82, 1),
        (-.60, .51, .38, 1.56, .74),
    ], [CONCRETE_D, CONCRETE_D], CONCRETE_D)
    x = -.29 if i % 2 else .21
    # 관 양단은 콘크리트 안에 묻혀서 보이지 않는다.
    pipe = cyl(wall.body, .115, 1.59, side(i, x, 1.04, .865), GRAPHITE, sides=8, bevel=0)
    bm = bmesh.new()
    bm.from_mesh(pipe.data)
    for face in list(bm.faces):
        if len(face.verts) == 8:
            bm.faces.remove(face)
    bm.to_mesh(pipe.data)
    bm.free()
    y = .67 if i % 2 else 1.32
    cyl(wall.body, .145, .15, side(i, x, y, .865), SHELL_D, sides=8, bevel=0)
# 상부 보의 피복이 깨진 부분에서만 철근이 드러난다.
wall.roof([([(-.73,-.52), (-.45,-.65), (-.16,-.59), (.19,-.63),
             (.46,-.46), (.29,-.31), (.11,-.32), (-.15,-.21),
             (-.49,-.29), (-.57,-.41)], .115, .78)])
for z in (-.49, -.37):
    box(wall.body, (1.26, .062, .055), (-.14, 2.335, z), SHELL_D, bevel=0)
wall.finish()
export("props/wall_c")
