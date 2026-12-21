"""60초 배경음용 순환 신호와 대역 제한. 외부 패키지 없이 합성한다."""
import math
import random
import sys
import wave
from array import array
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sound_kit import RATE, ROOT

SECONDS = 60
UP = 7
SR = RATE // UP
N = SECONDS * SR


def band(seed, hz, width):
    """잡음을 대역 통과 필터에 두 번 통과시킨다. 끝부분으로 필터를 예열한다."""
    rng = random.Random(seed)
    signal = [rng.uniform(-1, 1) for _ in range(N)]
    w = math.tau * hz / SR
    alpha = math.sin(w) * width / (2 * hz)
    b = alpha / (1 + alpha)
    a1, a2 = 2 * math.cos(w) / (1 + alpha), (alpha - 1) / (1 + alpha)
    for _ in range(2):
        x1 = x2 = y1 = y2 = 0.0
        out = []
        for x in signal[-2 * SR:] + signal:
            y = b * (x - x2) + a1 * y1 + a2 * y2
            out.append(y)
            x2, x1, y2, y1 = x1, x, y1, y
        signal = out[-N:]
    rms = math.sqrt(math.sumprod(signal, signal) / N)
    return [x / rms for x in signal]


def swell(seed, count, low, high):
    """한 바퀴에 불규칙한 세기 변화 count개를 코사인으로 잇는다."""
    rng = random.Random(seed)
    levels = [rng.uniform(low, high) for _ in range(count)]
    out = []
    for j, level in enumerate(levels):
        size = (j + 1) * N // count - j * N // count
        delta = (levels[j - 1] - level) * .5
        out.extend(level + delta * (1 + math.cos(math.pi * i / size)) for i in range(size))
    return out


def interpolate(signal):
    # 6,300 → 44,100 Hz. 7개 위상별 Blackman 창 저역 통과 필터.
    # 양쪽 끝에도 반대쪽 실제 샘플을 사용한다. 2 kHz 전에 전이 대역이 끝난다.
    radius = 36
    cutoff = 1520 / SR
    kernels = []
    for p in range(UP):
        taps = []
        for j in range(1 - radius, radius + 1):
            x = j - p / UP
            w = math.pi * x / radius
            window = .42 + .5 * math.cos(w) + .08 * math.cos(2 * w)
            sinc = math.sin(math.tau * cutoff * x) / (math.pi * x) if x else 2 * cutoff
            taps.append(sinc * window)
        gain = sum(taps)
        kernels.append([v / gain for v in taps])
    padded = signal[1-radius:] + signal + signal[:radius]
    for i in range(N):
        block = padded[i:i + 2 * radius]
        for taps in kernels:
            yield math.sumprod(block, taps)


def save_loop(name, signal):
    # sound_kit.save는 양 끝을 무음으로 페이드하므로 루프는 직접 PCM으로 쓴다.
    assert len(signal) == N and SR * UP == RATE
    dc = math.fsum(signal) / N
    audio = array("d", interpolate([v - dc for v in signal]))
    gain = 32768 * 10 ** (-3 / 20) / max(map(abs, audio))
    pcm = array("h", (round(v * gain) for v in audio))
    if sys.byteorder != "little":
        pcm.byteswap()
    path = Path(ROOT, "assets", "audio", name + ".wav")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as dst:
        dst.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        dst.writeframes(pcm)
    print("저장:", path, len(pcm) / RATE, "초")
