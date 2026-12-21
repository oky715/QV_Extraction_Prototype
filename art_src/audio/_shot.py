"""발사음 공통 재료. 시간은 초, 주파수는 Hz, 감쇠는 진폭이 1/e가 되는 시간."""
import math
import sys
import wave
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from sound_kit import RATE, ROOT, Sig, drive, fade, high, low, noise, save


def burst(length, bottom, top, fall, seed):
    """대역을 좁혀도 층별 세기를 유지하도록 감쇠 전에 실효값을 맞춘다."""
    s = noise(length, seed=seed)
    for _ in range(2):
        s = low(high(s, bottom), top)
    rms = math.sqrt(sum(x * x for x in s) / len(s))
    return Sig(x * math.exp(-i / (RATE * fall)) / rms for i, x in enumerate(s))


def sweep(length, start, end, glide, fall):
    """급격히 떨어진 뒤 공명 주파수에 머무는 압력음."""
    out = Sig()
    for i in range(int(length * RATE)):
        t = (i + 1) / RATE
        phase = end * t + (start - end) * glide * (1 - math.exp(-t / glide))
        out.append(math.sin(math.tau * phase) * math.exp(-t / fall))
    return out


def at(sec, layer, attack=0.0003):
    """늦게 들어오는 층의 양 끝을 다듬어 접합부 클릭을 막는다."""
    return Sig([0.0] * round(sec * RATE) + fade(layer, a=attack, r=0.004))


def render(name, variant, layers, gain):
    suffix = ("", "_2", "_3")[variant]
    signal = low(high(drive(layers, gain), 32), 9100)
    save(name + suffix, signal, peak_db=-3.0)

    # save의 시작 페이드가 16비트에서 0이 된 샘플만 걷어 낸다.
    path = Path(ROOT, "assets", "audio", name + suffix + ".wav")
    with wave.open(str(path), "rb") as src:
        params = src.getparams()
        pcm = src.readframes(src.getnframes())
    start = next(i for i in range(0, len(pcm), 2) if pcm[i:i+2] != b"\0\0")
    with wave.open(str(path), "wb") as dst:
        dst.setparams(params)
        dst.writeframes(pcm[start:])
