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


# ----------------------------------------------------------------- Milestone 12: world, UI and music

def footstep(seed):
    """Sandal on stone: a short gritty scrape plus a tiny low knock."""
    rng = random.Random(seed)
    grit = envelope(lowpass(highpass(noise(0.09, rng), 1400), 5200), 0.002, 2.5)
    knock = thud(150 + rng.uniform(-15, 15), 80, 0.07, 0.6)
    return mix(gain(grit, 0.8), knock)


def petal_rustle(seed):
    """Soft papery rustle (petals kicked up)."""
    rng = random.Random(seed)
    n = noise(0.7, rng)
    flutter = [x * (0.55 + 0.45 * math.sin(i / RATE * 2 * math.pi * 23.0) ** 2) for i, x in enumerate(n)]
    return envelope(highpass(lowpass(flutter, 7000), 2800), 0.15, 1.6)


def ui_click(seed):
    """Short wooden 'tok' for menu buttons."""
    rng = random.Random(seed)
    tok = mix(sine_partial(1850, 0.8, 0.012, 0.07), sine_partial(920, 0.6, 0.02, 0.07))
    tick = envelope(highpass(noise(0.012, rng), 2500), 0.0005, 3.0)
    return mix(tok, gain(tick, 0.4))


def temple_bell(seed):
    """Distant bonsho: deep inharmonic partials, two slightly detuned (beating), long decay."""
    rng = random.Random(seed)
    base = 98.0
    parts = [(0.5, 0.5, 4.5), (1.0, 1.0, 3.8), (1.006, 0.7, 3.8), (1.19, 0.45, 2.6), (1.56, 0.35, 2.0),
             (2.0, 0.3, 1.6), (2.66, 0.22, 1.1), (3.01, 0.15, 0.8)]
    out = mix(*[sine_partial(base * r, a, d, 7.0, rng.uniform(0, 6.28)) for r, a, d in parts])
    strike = envelope(lowpass(noise(0.05, rng), 900), 0.001, 3.0)
    return lowpass(mix(out, gain(strike, 0.3)), 2500)


def seamless(samples, loop_len, fade):
    """Takes a buffer longer than loop_len and crossfades its tail into its
    start, so the first loop_len samples loop without a click."""
    out = samples[:loop_len]
    for i in range(fade):
        w = i / fade
        out[i] = samples[i] * w + samples[loop_len + i] * (1.0 - w)
    return out


def wind_loop(seed, seconds=16.0):
    """Soft wind for the arena: low-passed noise with slow gusts (loops)."""
    rng = random.Random(seed)
    L = int(seconds * RATE)
    fade = int(1.5 * RATE)
    n = noise((L + fade) / RATE, rng)
    gust = lambda t: 0.55 + 0.25 * math.sin(2 * math.pi * t * 3 / seconds) + 0.2 * math.sin(2 * math.pi * t * 7 / seconds + 1.3)
    body = lowpass(n, lambda f: 380 + 260 * gust(f * (L + fade) / RATE))
    whistle = highpass(lowpass(n, 1400), 700)
    out = [(b * 1.0 + w * 0.12) * gust(i / RATE) for i, (b, w) in enumerate(zip(body, whistle))]
    return seamless(out, L, fade)


# Japanese "in" scale on D (D Eb G A Bb), Hz.
IN_SCALE = [146.83, 155.56, 196.0, 220.0, 233.08]


def scale_note(step):
    octave, k = divmod(step, len(IN_SCALE))
    return IN_SCALE[k] * (2 ** octave)


def koto(freq, amp, length=2.2, seed=0):
    """Plucked koto-like string: bright attack, harmonics fading at different speeds."""
    rng = random.Random(seed)
    body = mix(sine_partial(freq, amp, 0.9, length), sine_partial(freq * 2.0, amp * 0.45, 0.5, length),
               sine_partial(freq * 3.0, amp * 0.22, 0.3, length), sine_partial(freq * 4.13, amp * 0.1, 0.15, length))
    pluck = envelope(highpass(noise(0.015, rng), 2000), 0.0005, 2.0)
    return mix(body, gain(pluck, amp * 0.25))


def place(buf, sound, start):
    """Adds `sound` into the looping buffer starting at sample `start` (wraps around)."""
    L = len(buf)
    for i, v in enumerate(sound):
        buf[(start + i) % L] += v


def drone(seconds, freq, amp):
    n = int(seconds * RATE)
    w = 2 * math.pi / RATE
    return [amp * (0.75 + 0.25 * math.sin(2 * math.pi * i / n * 2)) *
            (math.sin(w * freq * i) + 0.3 * math.sin(w * freq * 2 * i) + 0.12 * math.sin(w * freq * 3.01 * i))
            for i in range(n)]


def music(seed, bpm, beats, melody_every, tense=False, sparse=False):
    """One looping music layer (all layers of the duel share tempo and length
    so they can play together in sync)."""
    rng = random.Random(seed)
    beat = 60.0 / bpm
    L = int(beats * beat * RATE)
    buf = [0.0] * L
    place(buf, drone(L / RATE, 73.42, 0.16 if not tense else 0.2), 0)          # low D
    place(buf, drone(L / RATE, 110.0, 0.06), 0)                                 # A above it
    step = 7
    for b in range(0, beats, melody_every):
        if sparse and rng.random() < 0.35:
            continue
        step = max(3, min(12, step + rng.choice([-2, -1, -1, 1, 1, 2, 0])))
        place(buf, koto(scale_note(step), 0.32, seed=seed + b), int(b * beat * RATE))
        if rng.random() < 0.3:   # a grace note just after
            place(buf, koto(scale_note(step + 1), 0.16, 1.2, seed + b + 99), int((b + 0.5) * beat * RATE))
    if tense:
        for b in range(beats):
            if b % 4 in (0, 2) or (b % 8 == 7):   # taiko heartbeat
                place(buf, gain(taiko(seed + b), 0.55 if b % 4 == 0 else 0.35), int(b * beat * RATE))
            for half in (0, 1):                    # restless low ostinato in eighths
                f = scale_note(0) / 2 if (b * 2 + half) % 4 != 3 else scale_note(1) / 2
                place(buf, koto(f, 0.12, 0.6, seed + b * 2 + half), int((b + half * 0.5) * beat * RATE))
    return buf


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
    # Milestone 12: footsteps, petals, UI, ambience, music (the last four loop).
    for k in range(3):
        write_wav("footstep_stone_%d.wav" % (k + 1), footstep(140 + k))
    write_wav("petal_rustle.wav", petal_rustle(150))
    write_wav("ui_click.wav", ui_click(151))
    write_wav("temple_bell.wav", temple_bell(152))
    write_wav("ambient_wind_loop.wav", wind_loop(153))
    write_wav("music_menu_loop.wav", music(160, 60, 24, 2, sparse=True))
    write_wav("music_duel_calm_loop.wav", music(170, 80, 32, 2))
    write_wav("music_duel_tense_loop.wav", music(180, 80, 32, 4, tense=True))


if __name__ == "__main__":
    main()
