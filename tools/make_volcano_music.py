# makes the volcano's music (assets/custom/volcano.wav). the ninja adventure
# pack only had six tracks and the volcano was sharing the cave's, so this
# writes a short looping one in the same chiptune-ish style: a low lava drone,
# a slow phrygian bass (the flat second makes it sound hot and uneasy), a
# square-wave tune on top and a rumble underneath.
# run with: python3 tools/make_volcano_music.py
import wave
import numpy as np

RATE = 22050
BPM = 76
BEAT = 60 / BPM
BARS = 20
LENGTH = BARS * 4 * BEAT
t = np.arange(int(LENGTH * RATE)) / RATE
out = np.zeros_like(t)


def freq(note):
    # midi note number to hz
    return 440.0 * 2 ** ((note - 69) / 12)


def place(start, sound):
    i = int(start * RATE)
    end = min(len(out), i + len(sound))
    if end <= i:
        return
    out[i:end] += sound[:end - i]


def envelope(n, attack, release):
    env = np.ones(n)
    a, r = int(attack * RATE), int(release * RATE)
    env[:a] = np.linspace(0, 1, a)
    env[-r:] *= np.linspace(1, 0, r)
    return env


def square(note, length, volume, duty=0.5):
    n = int(length * RATE)
    phase = (np.arange(n) / RATE * freq(note)) % 1.0
    return np.where(phase < duty, 1.0, -1.0) * volume * envelope(n, 0.01, length * 0.6)


def triangle(note, length, volume):
    n = int(length * RATE)
    phase = (np.arange(n) / RATE * freq(note)) % 1.0
    return (4 * np.abs(phase - 0.5) - 1) * volume * envelope(n, 0.02, length * 0.3)


# drone, d and a an octave apart, swelling slowly so the loop breathes
swell = 0.6 + 0.4 * np.sin(2 * np.pi * t / (8 * BEAT))
out += 0.10 * swell * (np.sin(2 * np.pi * freq(38) * t) + 0.5 * np.sin(2 * np.pi * freq(45) * t))

# rumble, smoothed noise (a moving average is a cheap low pass)
rng = np.random.default_rng(5)
noise = np.convolve(rng.standard_normal(len(t)), np.ones(400) / 400, mode="same")
out += 0.9 * noise * (0.7 + 0.3 * np.sin(2 * np.pi * t / (16 * BEAT)))

# bass, one note per beat. d phrygian, every fourth bar drops to the flat second
bass_bars = [[38, 38, 50, 38], [38, 38, 48, 41], [38, 38, 50, 38], [39, 39, 51, 39]]
for bar in range(BARS):
    for beat, note in enumerate(bass_bars[bar % 4]):
        place((bar * 4 + beat) * BEAT, triangle(note, BEAT * 0.9, 0.28))

# the tune comes in on bar 5 so the loop starts quiet. (note, beats), 0 = rest
tune = [(62, 1), (63, 1), (65, 2), (0, 1), (63, 1), (62, 2),
        (67, 1.5), (65, 0.5), (63, 1), (62, 1), (60, 2), (62, 2),
        (69, 1), (70, 1), (69, 1), (67, 1), (65, 2), (63, 2),
        (62, 1), (63, 0.5), (62, 0.5), (60, 1), (58, 1), (62, 4)]
start = 4 * 4 * BEAT
for repeat in range(2):
    when = start + repeat * 32 * BEAT
    for note, beats in tune:
        if note:
            place(when, square(note, beats * BEAT * 0.95, 0.07, 0.25))
            # a quieter echo a beat later, the forge hall reverb
            place(when + BEAT * 0.75, square(note, beats * BEAT * 0.9, 0.025, 0.25))
        when += beats * BEAT

# fade the very ends so the loop doesn't click
fade = int(0.05 * RATE)
out[:fade] *= np.linspace(0, 1, fade)
out[-fade:] *= np.linspace(1, 0, fade)
out = out / np.max(np.abs(out)) * 0.8

with wave.open("assets/custom/volcano.wav", "wb") as f:
    f.setnchannels(1)
    f.setsampwidth(2)
    f.setframerate(RATE)
    f.writeframes((out * 32767).astype(np.int16).tobytes())
print("wrote assets/custom/volcano.wav, %.1f seconds" % LENGTH)
