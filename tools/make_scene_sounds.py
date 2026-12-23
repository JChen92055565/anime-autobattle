"""Makes the sounds of the ultimate cutscenes from scratch (no recordings, so no licence).

    python3 tools/make_scene_sounds.py        writes art/audio/sfx/*.wav

Every sound is a few layers added together: noise() for air, fire and impacts, tone() for
notes and rumbles. Change a number, run it again, and listen. Needs numpy.
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).parent.parent / "art/audio/sfx"
rng = np.random.default_rng(7)


def secs(length):
    return np.arange(int(length * RATE)) / RATE


def fade(length, attack=0.005, decay=None, power=2.0):
    """Volume over time: up during `attack`, then falling to silence at the end (or by `decay`)."""
    t = secs(length)
    up = np.clip(t / max(attack, 1e-4), 0, 1)
    down = np.clip(1 - (t - attack) / max((decay or length) - attack, 1e-4), 0, 1) ** power
    return up * np.where(t < attack, 1, down)


def tone(length, start, end=None, shape="sine", wobble=0.0, wobble_hz=6.0):
    """A note that slides from `start` to `end` hertz."""
    t = secs(length)
    end = end or start
    hz = start * (end / start) ** (t / length) * (1 + wobble * np.sin(2 * np.pi * wobble_hz * t))
    phase = 2 * np.pi * np.cumsum(hz) / RATE
    if shape == "saw":
        return 2 * ((phase / (2 * np.pi)) % 1) - 1
    return np.sin(phase)


def noise(length, low, high, low_end=None, high_end=None):
    """Noise between two frequencies, which may slide to other ones."""
    n = int(length * RATE)
    size = 2048
    hop = size // 4
    window = np.hanning(size)
    out = np.zeros(n + size * 2)
    hz = np.fft.rfftfreq(size, 1 / RATE)
    for at in range(0, n + size, hop):
        k = min(at / n, 1)
        lo = low * ((low_end or low) / low) ** k
        hi = high * ((high_end or high) / high) ** k
        band = 1 / (1 + (lo / np.maximum(hz, 1)) ** 6) / (1 + (hz / hi) ** 6)
        spec = (rng.normal(size=hz.size) + 1j * rng.normal(size=hz.size)) * band
        out[at:at + size] += np.fft.irfft(spec, size) * window
    out = out[size:size + n]
    return out / (np.abs(out).max() + 1e-9)


def mix(length, *layers):
    """layers: (sound, volume, start second)"""
    out = np.zeros(int(length * RATE))
    for sound, volume, start in layers:
        i = int(start * RATE)
        part = sound[:len(out) - i]
        out[i:i + len(part)] += part * volume
    return out


def room(sound, seconds=0.8, amount=0.25):
    """Echo of a big hall."""
    tail = rng.normal(size=int(seconds * RATE)) * np.exp(-secs(seconds) * 6 / seconds)
    size = len(sound) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(tail, size), size)
    wet /= np.abs(wet).max() + 1e-9
    dry = np.zeros(size)
    dry[:len(sound)] = sound
    return dry + wet * amount * np.abs(sound).max()


def save(name, sound, loud=0.85, drive=1.0):
    sound = np.tanh(sound / (np.abs(sound).max() + 1e-9) * drive)
    sound = sound / np.abs(sound).max() * loud
    sound[-400:] *= np.linspace(1, 0, 400)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((sound * 32767).astype("<i2").tobytes())


def boom(length, hz, drop=0.35):
    """The body of an explosion."""
    return tone(length, hz, hz * drop) * fade(length, 0.004, power=2.5) + noise(length, 30, 900, 30, 90) * fade(length, 0.002, power=3) * 0.7


def ring(length, notes, power=3.0):
    """Metal or glass: a few high notes that don't quite fit together."""
    return sum(tone(length, hz) * fade(length, 0.001, power=power + i * 0.6) / (1 + i * 0.4) for i, hz in enumerate(notes))


def swing():
    save("swing", noise(0.2, 500, 2200, 1500, 5000) * fade(0.2, 0.07, power=2), 0.5)


def kuroha():
    choir = sum(tone(1.7, hz, hz * 0.94, wobble=0.006, wobble_hz=5 + i) for i, hz in enumerate([98, 146.8, 155.6, 233]))
    save("eclipse_rise", room(mix(1.7, (choir * fade(1.7, 0.7), 0.25, 0), (tone(1.7, 62, 38) * fade(1.7, 0.3), 0.8, 0), (noise(1.7, 80, 500, 60, 200) * fade(1.7, 0.6), 0.3, 0)), 1.0, 0.35), 0.8)
    save("blade_vanish", room(mix(0.5, (noise(0.4, 300, 1500, 2500, 9000) * fade(0.4, 0.2), 0.9, 0), (tone(0.35, 180, 50) * fade(0.35), 0.7, 0.1)), 0.5, 0.3), 0.7)
    save("blade_cut", mix(0.4, (noise(0.16, 2500, 9000, 5000, 14000) * fade(0.16, 0.02), 0.8, 0), (ring(0.4, [3150, 4720, 6980]), 0.35, 0.02)), 0.6)
    save("blade_click", room(mix(0.5, (noise(0.03, 1500, 8000) * fade(0.03, 0.001), 1.0, 0), (noise(0.04, 900, 5000) * fade(0.04, 0.001), 0.8, 0.045), (ring(0.45, [2400, 3730, 5210]), 0.35, 0.045), (tone(0.12, 210, 120) * fade(0.12), 0.6, 0.045)), 0.9, 0.35), 0.85)
    layers = [(boom(1.1, 95), 1.0, 0.05), (ring(1.0, [2100, 3330, 4870, 7010]), 0.3, 0.03)]
    for i in range(9):
        layers.append((noise(0.18, 1500, 8000, 3500, 12000) * fade(0.18, 0.015), 0.65, i * 0.032))
    save("blade_storm", room(mix(1.2, *layers), 1.2, 0.3), 0.95, 1.8)


def gravemaw():
    def throat(length, hz, end):
        growl = tone(length, hz, end, "saw", 0.05, 23) + tone(length, hz * 1.51, end * 1.45, "saw", 0.07, 31) * 0.7
        rough = 0.6 + 0.4 * np.sin(2 * np.pi * 27 * secs(length) + 3 * noise(length, 2, 9))
        mouth = np.convolve(growl * rough, np.hanning(28) / 14, "same")
        return mouth + noise(length, 150, 1400, 100, 700) * rough * 0.7
    save("maw_roar", room(mix(1.5, (throat(1.5, 88, 52) * fade(1.5, 0.12, power=1.2), 0.9, 0), (tone(1.5, 46, 32) * fade(1.5, 0.1), 0.8, 0)), 1.0, 0.3), 0.95, 2.2)
    save("maw_open", room(mix(1.5, (noise(1.5, 40, 350, 50, 900) * fade(1.5, 0.5, power=1), 0.9, 0), (tone(1.5, 34, 58, "sine", 0.1, 7) * fade(1.5, 0.3, power=1), 0.9, 0), (noise(0.5, 200, 3000, 60, 500) * fade(0.5), 0.7, 0)), 0.7, 0.2), 0.8, 1.4)
    crunch = sum(np.roll(noise(0.4, 700, 4500) * fade(0.4, 0.001, 0.06), int(k * RATE)) for k in (0, 0.03, 0.055, 0.1))
    save("maw_bite", room(mix(0.8, (boom(0.8, 120, 0.25), 1.0, 0), (crunch, 0.8, 0), (ring(0.3, [820, 1310, 1990]), 0.25, 0)), 0.6, 0.25), 0.95, 2.0)


def vael():
    def choir(length, notes, up=1.0):
        return sum(tone(length, hz * d, hz * d * up, wobble=0.004, wobble_hz=5.2 + k) for k, d in enumerate((1, 1.004, 0.996)) for hz in notes)
    save("light_wall", room(mix(0.9, (ring(0.9, [784, 1175, 1568, 2350], 2.0), 0.5, 0.05), (noise(0.5, 400, 2000, 2000, 9000) * fade(0.5, 0.25), 0.4, 0), (tone(0.4, 130, 80) * fade(0.4), 0.7, 0)), 1.0, 0.35), 0.75)
    save("light_charge", room(mix(1.6, (choir(1.6, [261.6, 392, 523.3, 784], 1.02) * fade(1.6, 1.1, power=1), 0.09, 0), (noise(1.6, 1500, 5000, 4000, 13000) * fade(1.6, 1.2), 0.22, 0), (tone(1.6, 65, 98) * fade(1.6, 1.0), 0.5, 0)), 1.0, 0.35), 0.75)
    save("light_fall", mix(0.35, (noise(0.35, 2500, 11000, 200, 1500) * fade(0.35, 0.12, power=1), 0.9, 0), (tone(0.35, 900, 90) * fade(0.35, 0.05, power=1), 0.4, 0)), 0.8)
    save("light_impact", room(mix(1.7, (boom(1.7, 85, 0.3), 1.0, 0), (choir(1.7, [523.3, 784, 1046.5, 1568]) * fade(1.7, 0.01), 0.07, 0), (noise(1.7, 1000, 12000, 300, 2000) * fade(1.7, 0.003, power=4), 0.6, 0)), 1.6, 0.35), 0.95, 1.8)


def shirabi():
    def bell(length, hz):
        return ring(length, [hz, hz * 2.76, hz * 5.4], 2.5)
    def fire(length):
        crackle = 0.55 + 0.45 * np.clip(noise(length, 8, 45), 0, 1)
        return noise(length, 90, 1800) * crackle
    save("fox_rise", room(mix(1.8, *[(bell(1.0, hz), 0.4, 0.12 * i) for i, hz in enumerate([440, 523.3, 587.3, 698.5, 880])], (fire(1.8) * fade(1.8, 0.9, power=1), 0.35, 0), (tone(1.8, 73, 110) * fade(1.8, 1.0), 0.4, 0)), 1.2, 0.35), 0.75)
    save("fox_ignite", mix(0.5, (noise(0.4, 150, 900, 500, 4000) * fade(0.4, 0.05), 0.8, 0), (bell(0.5, 698.5), 0.35, 0.02)), 0.6)
    save("fox_command", room(mix(0.5, (noise(0.3, 400, 2500, 1500, 9000) * fade(0.3, 0.12), 0.9, 0), (bell(0.5, 880), 0.4, 0.1)), 0.7, 0.3), 0.7)
    save("fox_burst", mix(0.6, (boom(0.6, 140, 0.3), 0.9, 0), (fire(0.6) * fade(0.6, 0.01), 0.7, 0)), 0.8, 1.6)
    save("fox_last", mix(0.5, (noise(0.5, 100, 900, 600, 6000) * fade(0.5, 0.4, power=0.5), 0.9, 0), (tone(0.5, 70, 220) * fade(0.5, 0.4, power=0.5), 0.6, 0)), 0.8)


if __name__ == "__main__":
    for make in (swing, kuroha, gravemaw, vael, shirabi):
        make()
