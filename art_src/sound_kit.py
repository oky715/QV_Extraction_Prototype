"""쿼터뷰 익스트랙션 프로토타입 소리 제작 도구. 설치된 Python만으로 돈다(추가 패키지 없음).

    from sound_kit import *
    s = mix(noise(0.12, decay=30), tone(0.12, 240, 70, decay=22) * 0.8)
    save("longpole", s)

신호는 -1 ~ 1 사이 실수 목록을 감싼 Sig다. +와 *(세기)를 쓸 수 있다.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


class Sig(list):
    def __mul__(self, k):
        return Sig(v * k for v in self)

    def __add__(self, o):
        return mix(self, o)


def mix(*sigs):
    n = max(len(s) for s in sigs)
    return Sig(sum(s[i] if i < len(s) else 0.0 for s in sigs) for i in range(n))


def delay(s, sec):
    return Sig([0.0] * int(sec * RATE) + list(s))


def tone(sec, f0, f1=None, decay=0.0, shape="sine"):
    """f0에서 f1로 미끄러지는 음. shape: sine, square, saw, tri"""
    f1 = f0 if f1 is None else f1
    out, ph, n = Sig(), 0.0, int(sec * RATE)
    for i in range(n):
        ph = (ph + (f0 + (f1 - f0) * math.sqrt(i / n)) / RATE) % 1.0
        v = {"sine": math.sin(ph * math.tau), "square": 1.0 if ph < 0.5 else -1.0,
             "saw": 2 * ph - 1, "tri": 4 * abs(ph - 0.5) - 1}[shape]
        out.append(v * math.exp(-decay * i / RATE))
    return out


def noise(sec, decay=0.0, seed=1):
    r = random.Random(seed)
    return Sig(r.uniform(-1, 1) * math.exp(-decay * i / RATE) for i in range(int(sec * RATE)))


def low(s, hz):
    """낮은 소리만 남긴다."""
    k, y, out = 1 - math.exp(-math.tau * hz / RATE), 0.0, Sig()
    for v in s:
        y += (v - y) * k
        out.append(y)
    return out


def high(s, hz):
    l = low(s, hz)
    return Sig(a - b for a, b in zip(s, l))


def drive(s, k):
    """찌그러뜨려 단단하게 만든다."""
    return Sig(math.tanh(v * k) for v in s)


def fade(s, a=0.002, r=0.01):
    n, na, nr = len(s), max(1, int(a * RATE)), max(1, int(r * RATE))
    return Sig(v * min(1.0, i / na, (n - 1 - i) / nr) for i, v in enumerate(s))


def save(name, s, peak_db=-3.0):
    """assets/audio/<name>.wav. 변형은 이름 뒤에 _2, _3, _4를 붙인다."""
    s = fade(s)
    k = 10 ** (peak_db / 20) / max(1e-9, max(abs(v) for v in s))
    out = os.path.join(ROOT, "assets", "audio", name + ".wav")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in s))
    print("저장:", out, "%.2f초" % (len(s) / RATE))
