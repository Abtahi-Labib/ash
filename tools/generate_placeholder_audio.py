"""
generate_placeholder_audio.py
Makes PLACEHOLDER sound effects for Ash with plain Python (no extra packages).
Real recorded sounds should replace these later (see docs/ASSETS_NEEDED.md).

Run from the project folder:
    python tools/generate_placeholder_audio.py

Writes 44.1 kHz mono 16-bit WAV files to assets/audio/placeholders/.
The parry clang matters most (CLAUDE.md section 10): three variations, each
layered from a sharp metallic attack, a high ring-out and a low thud.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "placeholders")


# ----------------------------------------------------------------- helpers

def silence(seconds):
    return [0.0] * int(seconds * RATE)


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, v in enumerate(t):
            out[i] += v
    return out


def sine_partial(freq, amp, decay, seconds, phase=0.0):
    """A decaying sine: amp * e^(-t/decay) * sin(2*pi*f*t)."""
    n = int(seconds * RATE)
    w = 2.0 * math.pi * freq / RATE
    return [amp * math.exp(-(i / RATE) / decay) * math.sin(w * i + phase) for i in range(n)]


def noise(seconds, rng):
    return [rng.uniform(-1.0, 1.0) for _ in range(int(seconds * RATE))]


def lowpass(samples, cutoff_hz):
    """One-pole low-pass filter. cutoff may be a number or a function of 0..1 progress."""
    out = []
    y = 0.0
    n = len(samples)
    for i, x in enumerate(samples):
        c = cutoff_hz(i / n) if callable(cutoff_hz) else cutoff_hz
        a = 1.0 - math.exp(-2.0 * math.pi * c / RATE)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(samples, cutoff_hz):
    low = lowpass(samples, cutoff_hz)
    return [x - l for x, l in zip(samples, low)]


def envelope(samples, attack, release_shape=1.0):
    """Linear attack (seconds), then a fall to zero at the end."""
    n = len(samples)
    a = max(int(attack * RATE), 1)
    out = []
    for i, x in enumerate(samples):
        if i < a:
            g = i / a
        else:
            g = (1.0 - (i - a) / max(n - a, 1)) ** release_shape
        out.append(x * g)
    return out


def gain(samples, g):
    return [x * g for x in samples]


def normalize(samples, peak=0.89):
    m = max(abs(x) for x in samples) or 1.0
    return [x * peak / m for x in samples]


def fade_out(samples, seconds=0.01):
    n = int(seconds * RATE)
    out = list(samples)
    for i in range(min(n, len(out))):
        out[-1 - i] *= i / n
    return out


def write_wav(name, samples):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    samples = fade_out(normalize(samples))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, x)) * 32767)) for x in samples))
    print("wrote", os.path.normpath(path))


def thud(freq_start, freq_end, seconds, amp):
    """Low pitched 'body' hit: a sine sliding down in pitch with a fast decay."""
    n = int(seconds * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        f = freq_start + (freq_end - freq_start) * t
        phase += 2.0 * math.pi * f / RATE
        out.append(amp * math.exp(-t * 6.0) * math.sin(phase))
    return out


# ----------------------------------------------------------------- sounds

def parry_clang(seed, base):
    """Layered metal clang: sharp attack + inharmonic ring-out + low thud."""
    rng = random.Random(seed)
    # Inharmonic partials of a struck steel bar (ratios ~ 1 : 2.76 : 5.40 : 8.93),
    # plus a few nearby detuned partials for a 'shimmer'.
    ratios = [(1.0, 0.50, 0.55), (2.76, 0.35, 0.30), (5.40, 0.22, 0.16), (8.93, 0.14, 0.09),
              (1.007, 0.25, 0.70), (2.80, 0.15, 0.40), (3.91, 0.12, 0.22)]
    ring = mix(*[sine_partial(base * r * rng.uniform(0.995, 1.005), a, d, 1.6, rng.uniform(0, 6.28))
                 for r, a, d in ratios])
    # A long, quiet very high ring-out (the 'tiiing').
    ring_out = sine_partial(base * 3.31, 0.10, 0.9, 1.6)
    # Sharp attack: 12 ms of bright noise.
    attack = envelope(highpass(noise(0.012, rng), 2500), 0.0005, 2.0)
    attack = gain(attack, 1.4)
    low = thud(150, 55, 0.18, 0.55)
    return mix(ring, ring_out, attack, low)


def block_clang(seed):
    rng = random.Random(seed)
    base = 620
    ring = mix(sine_partial(base, 0.45, 0.12, 0.5), sine_partial(base * 2.4, 0.3, 0.07, 0.5),
               sine_partial(base * 4.1, 0.18, 0.05, 0.5))
    hit = envelope(lowpass(noise(0.05, rng), 3500), 0.001, 2.0)
    return mix(ring, gain(hit, 0.8), thud(120, 60, 0.14, 0.5))


def hit_flesh(seed):
    rng = random.Random(seed)
    body = envelope(lowpass(noise(0.16, rng), 900), 0.002, 2.5)
    slice_ = envelope(highpass(noise(0.05, rng), 3000), 0.001, 3.0)
    return mix(gain(body, 1.0), gain(slice_, 0.35), thud(110, 45, 0.16, 0.8))


def swish(seed, seconds, low_hz, high_hz):
    """Blade through air: noise through a sweeping filter, rising then falling."""
    rng = random.Random(seed)
    n = noise(seconds, rng)
    sweep = lowpass(n, lambda p: low_hz + (high_hz - low_hz) * math.sin(math.pi * p))
    sweep = highpass(sweep, 250)
    shaped = []
    count = len(sweep)
    for i, x in enumerate(sweep):
        p = i / count
        shaped.append(x * math.sin(math.pi * p) ** 1.5)
    return shaped


def posture_break(seed):
    rng = random.Random(seed)
    clang = parry_clang(seed, 420)
    crack = envelope(lowpass(noise(0.3, rng), 1400), 0.002, 1.5)
    return mix(gain(clang, 0.8), gain(crack, 0.5), thud(90, 35, 0.5, 0.9))


def finisher_slash(seed):
    """Deep, long blade sound: slow low swish + heavy thud + dark metallic ring."""
    rng = random.Random(seed)
    sw = swish(seed, 0.55, 250, 1600)
    ring = mix(sine_partial(330, 0.25, 0.6, 1.4), sine_partial(330 * 2.76, 0.12, 0.35, 1.4))
    hit = thud(95, 30, 0.6, 1.0)
    tail = envelope(lowpass(noise(0.9, rng), 500), 0.01, 2.0)
    return mix(sw, silence(0.0), [0.0] * int(0.18 * RATE) + mix(ring, hit, gain(tail, 0.4)))


def taiko(seed):
    """Round start: a big low drum hit."""
    rng = random.Random(seed)
    body = thud(110, 52, 0.9, 1.0)
    skin = envelope(lowpass(noise(0.08, rng), 1200), 0.001, 3.0)
    return mix(body, gain(skin, 0.5))


def main():
    write_wav("parry_clang_1.wav", parry_clang(11, 1180))
    write_wav("parry_clang_2.wav", parry_clang(22, 1290))
    write_wav("parry_clang_3.wav", parry_clang(33, 1405))
    write_wav("block_clang.wav", block_clang(44))
    write_wav("hit_flesh.wav", hit_flesh(55))
    write_wav("swing_light.wav", swish(66, 0.22, 900, 4200))
    write_wav("swing_heavy.wav", swish(77, 0.42, 500, 2600))
    write_wav("dodge_whoosh.wav", swish(88, 0.26, 400, 1800))
    write_wav("posture_break.wav", posture_break(99))
    write_wav("finisher_slash.wav", finisher_slash(111))
    write_wav("round_start_taiko.wav", taiko(122))
    # Weapon-specific swings (Milestone 8): heavier, lower sword; short sharp spear thrust.
    write_wav("sword_swing_light.wav", swish(131, 0.3, 500, 2600))
    write_wav("sword_swing_heavy.wav", swish(132, 0.55, 300, 1700))
    write_wav("spear_thrust.wav", swish(133, 0.16, 1400, 5200))
    write_wav("spear_sweep.wav", swish(134, 0.45, 600, 3000))


if __name__ == "__main__":
    main()
