"""탐조등. 두 파수병의 가로 렌즈를 등을 맞대어 하나의 요크에 묶었다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import CONCRETE, CONCRETE_D, GRAPHITE, INK, SAND, SHELL, SHELL_D, box, cyl, mat, node
from home._facility import lathe, section
from home._salvage import casting, finish, rounded

body = node("Body")
casting(body, [(0, .811, .811, .224, CONCRETE_D), (.085, .811, .811, .224, CONCRETE),
               (.208, .626, .626, .172, None)])
lathe(body, (0, 0, 0), [
    (.182, .236, GRAPHITE), (.285, .236, SHELL_D), (.364, .162, SHELL_D),
    (.517, .162, INK), (.568, .124, GRAPHITE), (1.356, .098, SHELL_D),
    (1.408, .155, SHELL_D), (1.512, .155, None)])
box(body, (.913, .141, .202), (0, 1.487, 0), GRAPHITE, bevel=.035)
for s in (-1, 1):
    box(body, (.103, .321, .182), (s*.418, 1.637, 0), GRAPHITE, bevel=.024)
cyl(body, .114, 1.029, (0, 1.736, 0), SHELL_D, axis="x", sides=16)
cyl(body, .067, 1.063, (0, 1.736, 0), INK, axis="x", sides=12, bevel=0)

for s in (-1, 1):
    def panel(w, h, r, d, rake):
        return [(u*s, 1.736+v, -s*(d-rake*v)) for u, v in rounded(w, h, r, 3)]
    section(body, [panel(*row) for row in [
        (.602, .252, .094, -.012, 0), (.693, .324, .108, .077, 0),
        (.693, .324, .108, .129, 0), (.776, .376, .12, .168, .12),
        (.776, .376, .12, .289, .36), (.741, .335, .117, .341, .45),
        (.71, .299, .11, .382, .48), (.646, .241, .089, .448, .48)]],
        [SHELL_D, INK, SHELL, SHELL, SHELL, GRAPHITE, INK])
    lens = section(body, [panel(.555, .138, .057, .433, .48),
                          panel(.536, .123, .053, .473, .48)], [SAND])
    lens.data.materials[0] = mat(SAND, glow=3.1)

finish("lamp")
