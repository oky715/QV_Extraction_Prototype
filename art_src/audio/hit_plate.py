"""장갑에 막힌 소리. 높게 튕기는 금속음이라 '안 통한다'는 느낌을 준다."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from sound_kit import *

for i, f in enumerate((1480, 1390, 1600)):
    ping = tone(0.17, f, f * 0.98, decay=26) + tone(0.17, f * 2.76, decay=38) * 0.5 + tone(0.12, f * 5.4, decay=60) * 0.25
    tick = high(noise(0.03, decay=160, seed=i + 1), 2500) * 0.8
    save("hit_plate" + ("" if i == 0 else "_%d" % (i + 1)), mix(ping, tick))
