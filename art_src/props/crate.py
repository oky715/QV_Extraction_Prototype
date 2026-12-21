"""운송 케이스. Lid는 열릴 때 게임이 뒤로 젖히고, Lamp는 열리면 꺼진다."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import *

body = node("Body")
box(body, (0.98, 0.5, 0.7), (0, 0.33, 0), SAND, bevel=0.07)
box(body, (0.98, 0.12, 0.66), (0, 0.06, 0), INK)
for s in (-1, 1):
    # 들어 올리는 손잡이가 붙은 양 끝 보강재
    box(body, (0.16, 0.52, 0.76), (0.44 * s, 0.33, 0), GRAPHITE, bevel=0.05)
box(body, (0.34, 0.2, 0.08), (0, 0.48, 0.35), GRAPHITE, bevel=0.03)

lid = node("Lid", (0, 0.67, 0))
box(lid, (0.96, 0.15, 0.7), (0, 0.645, 0), SAND, bevel=0.05, taper=(0.95, 0.88))
box(lid, (0.14, 0.03, 0.6), (-0.2, 0.715, 0), MUSTARD, bevel=0.01)
for s in (-1, 1):
    box(lid, (0.17, 0.16, 0.74), (0.43 * s, 0.645, 0), GRAPHITE, bevel=0.05, taper=(0.95, 0.88))

lamp = node("Lamp", (0, 0.5, 0.4))
box(lamp, (0.22, 0.08, 0.05), (0, 0.5, 0.4), TEAL, glow=2.5, bevel=0.015)

export("props/crate")
