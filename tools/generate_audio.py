"""Synthesize original game cues and an ambient loop with the standard library."""
import array
import math
from pathlib import Path
import random
import wave

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "audio"
CUES = {
    "select": (0.11, [620, 875]), "place": (0.18, [170, 345]),
    "dice": (0.42, [135, 190]), "attack": (0.33, [57, 102]),
    "occupy": (0.58, [245, 367, 493, 660]), "trade": (0.48, [330, 415, 554]),
    "advance": (0.38, [233, 349]), "victory": (1.5, [196, 294, 392, 494, 587]),
    "defeat": (1.25, [247, 196, 147, 98]), "move": (0.26, [260, 350]),
}

def write(name, values):
    pcm = array.array("h", (round(32767 * max(-1, min(1, v))) for v in values))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as wav:
        wav.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        wav.writeframes(pcm.tobytes())

def cue(name, duration, tones):
    noise = random.Random(name)
    results = []
    for i in range(int(RATE * duration)):
        t = i / RATE
        s = 0
        for j, frequency in enumerate(tones):
            age = t - j * duration / (len(tones) + 3)
            if age >= 0:
                s += math.sin(math.tau * frequency * age) * min(age * 180, 1) * math.exp(-age * 7) * .19
        if name in {"dice", "attack"}:
            s += noise.uniform(-1, 1) * math.exp(-t * 14) * (.28 if name == "attack" else .14 * (1 + math.sin(t * 155)))
        results.append(s * min(1, (duration-t)*36))
    return results

def music():
    chords = [(55, 82.4, 130.8), (65.4, 98, 146.8), (48.999, 73.4, 123.5), (58.27, 87.31, 138.6)]
    beats = [261.6, 329.6, 392, 293.7, 440, 349.2, 329.6, 293.7]
    for i in range(RATE * 24):
        t = i / RATE
        bar = int(t / 6)
        inside = t % 6
        envelope = math.sin(math.pi * inside / 6) ** .6
        pad = sum((math.sin(math.tau * f * t) + .25 * math.sin(math.tau * 2.003 * f * t))
                  for f in chords[bar]) * envelope * .044
        age = t % .75
        note = beats[int(t / .75) % len(beats)]
        melody = .060 * math.sin(math.tau * note * age) * min(1, age*65) * math.exp(-age*7)
        yield (pad + melody) * min(1, (24-t)*5)

for key, (length, frequencies) in CUES.items():
    write(key, cue(key, length, frequencies))
write("music", music())
