"""Синтезирует все звуки игры в assets/sounds. Запуск: python3 tool/make_sounds.py"""
import wave
import numpy as np

SR = 22050
rng = np.random.default_rng(1)


def tone(f0, dur, f1=None, kind="sine", vol=0.6, decay=4.0):
    n = int(SR * dur)
    f = np.linspace(f0, f1 or f0, n)
    phase = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(phase)
    if kind == "square":
        y = np.sign(y) * 0.5
    env = np.exp(-decay * np.linspace(0, 1, n))
    env[:80] *= np.linspace(0, 1, 80)
    env[-80:] *= np.linspace(1, 0, 80)
    return y * env * vol


def noise(dur, vol=0.6, decay=8.0, smooth=1):
    n = int(SR * dur)
    y = np.convolve(rng.uniform(-1, 1, n), np.ones(smooth) / smooth, "same")
    return y * np.exp(-decay * np.linspace(0, 1, n)) * vol


def seq(*parts):
    return np.concatenate(parts)


def gap(d):
    return np.zeros(int(SR * d))


sounds = {
    "click": tone(700, 0.06, 500, vol=0.4),
    "dice": seq(*[seq(noise(0.04, 0.7, 5, 3), gap(0.02 + i * 0.012)) for i in range(8)]),
    "step": tone(420, 0.07, 620, vol=0.35),
    "coin": seq(tone(988, 0.07, kind="square", decay=1), tone(1319, 0.25, kind="square")),
    "bad": seq(tone(330, 0.14, 300, "square", decay=1), tone(220, 0.28, 180, "square")),
    "hurt": noise(0.3, 0.6, 6, 8) + tone(180, 0.3, 60, vol=0.6),
    "card": seq(*[tone(f, 0.08, decay=2) for f in (523, 659, 784)], tone(1047, 0.2)),
    "chest": seq(*[tone(f, 0.11, kind="square", decay=1) for f in (392, 523, 659, 784)],
                 tone(1047, 0.5, kind="square", decay=3)),
    "win": seq(*[tone(f, 0.13, decay=1.5) for f in (523, 523, 523)],
               tone(698, 0.2, decay=1), tone(880, 0.55, decay=3)),
    "tick": tone(880, 0.05, vol=0.35),
    "go": tone(1175, 0.35, kind="square", decay=3),
    "jump": tone(300, 0.18, 700, vol=0.45, decay=2),
    "shot": noise(0.25, 0.9, 10, 2),
    "tap": tone(240, 0.05, 180, vol=0.4),
    "turn": seq(tone(587, 0.09, decay=2), tone(880, 0.22, decay=3)),
    "appear": seq(*[tone(f, 0.07, decay=1.5) for f in (659, 831, 988, 1319)], tone(1661, 0.3, decay=3)),
}

for name, y in sounds.items():
    with wave.open(f"assets/sounds/{name}.wav", "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((np.clip(y, -1, 1) * 32000).astype("<i2").tobytes())
