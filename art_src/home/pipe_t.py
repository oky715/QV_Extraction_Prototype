"""세 갈래 배관. 중앙 분배통에 같은 규격의 세 관을 끼운다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import GRAPHITE, INK, MUSTARD, SHELL, SHELL_D, box, export, node
from home._facility import lathe, section
from home._pipe import arm

body = node("Body")
for direction in ((-1, 0), (1, 0), (0, -1)):
    rows, colors = arm(body, (0, .6), direction, .218)
    section(body, rows, colors)
lathe(body, (0, 0, .6), [
    (0, .404, GRAPHITE), (.126, .404, SHELL_D), (.2, .354, GRAPHITE),
    (.646, .354, INK), (.689, .398, SHELL_D), (.774, .398, SHELL),
    (.826, .339, SHELL), (.826, .284, GRAPHITE), (.805, .26, None)], sides=20)
# 축소해도 원형 밸브와 구별되는 세 갈래 표시.
box(body, (.423, .059, .095), (0, .81, .6), MUSTARD, bevel=0)
box(body, (.095, .059, .181), (0, .81, .462), MUSTARD, bevel=0)
export("home/pipe_t")
