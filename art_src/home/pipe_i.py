"""곧은 배관. 중앙은 트인 직관이고 양쪽 띠 바로 아래에 받침을 둔다."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import export, node
from home._pipe import run

body = node("Body")
run(body, (0, 0))
export("home/pipe_i")
