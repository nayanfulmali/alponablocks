#!/usr/bin/env python3
"""Generates every binary asset for Alpona Blocks from code.

Everything here is original (synthesised sounds, procedurally drawn artwork),
so there are no third-party licences to worry about.

Outputs (already committed, re-run only if you want to change them):
  assets/audio/*.wav                    in-game sound effects
  tool/icons/...                        Android launcher icons (copied by CI)
  store_assets/icon_512.png             Play Store icon
  store_assets/feature_graphic.png      Play Store feature graphic (1024x500)

Requires: numpy, Pillow
"""
import math
import os
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 44100


# --------------------------------------------------------------------- audio
def _env(n, attack=0.004, decay=6.0):
    t = np.arange(n) / SR
    a = np.minimum(1.0, t / attack)
    return a * np.exp(-decay * t)


def _tone(freq, dur, decay=7.0, harmonics=((1, 1.0), (2, 0.35), (3, 0.12))):
    n = int(SR * dur)
    t = np.arange(n) / SR
    wave_ = sum(amp * np.sin(2 * math.pi * freq * h * t) for h, amp in harmonics)
    return wave_ * _env(n, decay=decay)


def _mix(parts, total):
    out = np.zeros(int(SR * total))
    for start, sig in parts:
        i = int(SR * start)
        j = min(len(out), i + len(sig))
        out[i:j] += sig[: j - i]
    return out


def _save(name, sig, gain=0.8):
    peak = float(np.max(np.abs(sig))) or 1.0
    data = (sig / peak * gain * 32767).astype(np.int16)
    path = os.path.join(ROOT, "assets", "audio", name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def _lowpass(sig, cutoff):
    """One-pole low-pass filter (softens harsh digital edges)."""
    a = 1.0 - math.exp(-2 * math.pi * cutoff / SR)
    out = np.empty_like(sig)
    y = 0.0
    for i, x in enumerate(sig):
        y += a * (x - y)
        out[i] = y
    return out


def _reverb(sig, wet=0.22, rt=0.55, seed=7):
    """Small synthetic room: decaying filtered noise convolved via FFT."""
    rs = np.random.RandomState(seed)
    n = int(SR * rt)
    t = np.arange(n) / SR
    ir = rs.randn(n) * np.exp(-6.5 * t / rt)
    ir = _lowpass(ir, 5000)
    ir /= np.sqrt(np.sum(ir ** 2)) or 1.0
    size = 1
    while size < len(sig) + n:
        size *= 2
    wet_sig = np.fft.irfft(np.fft.rfft(sig, size) * np.fft.rfft(ir, size), size)
    wet_sig = wet_sig[: len(sig) + n]
    out = np.zeros(len(wet_sig))
    out[: len(sig)] += sig * (1.0 - wet)
    out += wet_sig * wet * 1.6
    return out


def _bell(freq, dur, decay=5.0, bright=1.0):
    """Glassy marimba/bell note: inharmonic partials, each fading at its own rate."""
    n = int(SR * dur)
    t = np.arange(n) / SR
    partials = ((1.0, 1.0, 1.0), (2.76, 0.30 * bright, 1.8),
                (5.40, 0.12 * bright, 2.8), (8.93, 0.05 * bright, 4.0))
    out = np.zeros(n)
    for ratio, amp, dk in partials:
        out += amp * np.sin(2 * math.pi * freq * ratio * t) * np.exp(-decay * dk * t)
    out *= np.minimum(1.0, t / 0.003)
    return out


def _fade(sig, ms=12):
    k = int(SR * ms / 1000)
    sig = sig.copy()
    sig[-k:] *= np.linspace(1.0, 0.0, k)
    return sig


def make_audio():
    rs = np.random.RandomState(3)
    # Pentatonic notes (always pleasant, never clash).
    N = {"C4": 261.63, "D4": 293.66, "E4": 329.63, "G4": 392.0, "A4": 440.0,
         "C5": 523.25, "D5": 587.33, "E5": 659.25, "G5": 783.99, "A5": 880.0,
         "C6": 1046.5, "D6": 1174.7, "E6": 1318.5, "G6": 1568.0}

    # Soft wooden "tok" when a block lands: body thump + tiny click + warm note.
    n = int(SR * 0.16)
    t = np.arange(n) / SR
    freq = 190 - 90 * np.minimum(1.0, t / 0.08)
    body = np.sin(2 * math.pi * np.cumsum(freq) / SR) * np.exp(-26 * t)
    click = _lowpass(rs.randn(n), 3500) * np.exp(-220 * t) * 0.35
    note = 0.18 * _bell(N["C5"], 0.16, decay=9.0)
    place = _fade(_reverb(body + click + note, wet=0.12, rt=0.25))
    _save("place.wav", place, 0.85)

    # Light pluck when a block is picked up.
    n = int(SR * 0.10)
    t = np.arange(n) / SR
    f = 520 + 340 * np.minimum(1.0, t / 0.05)
    pick = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-34 * t)
    pick += 0.25 * np.sin(2 * math.pi * 2 * np.cumsum(f) / SR) * np.exp(-50 * t)
    _save("pick.wav", _fade(pick * np.minimum(1.0, t / 0.002)), 0.45)

    # Soft UI tap.
    _save("tap.wav", _fade(_bell(N["A5"], 0.12, decay=14.0, bright=0.4)), 0.5)

    # Gentle "not here" thud (no harsh buzz).
    n = int(SR * 0.20)
    t = np.arange(n) / SR
    f = 150 - 55 * np.minimum(1.0, t / 0.12)
    bad = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-16 * t)
    bad += 0.12 * _lowpass(rs.randn(n), 900) * np.exp(-40 * t)
    _save("bad.wav", _fade(bad * np.minimum(1.0, t / 0.004)), 0.55)

    def run(names, step, tail, decay=5.0, wet=0.28, rt=0.7):
        parts = [(i * step, _bell(N[nm], 0.9, decay=decay)) for i, nm in enumerate(names)]
        # a soft low "bloom" under the run
        base = _bell(N[names[0]] / 2, 0.8, decay=4.0, bright=0.2) * 0.35
        parts.append((0.0, base))
        sig = _mix(parts, step * len(names) + tail)
        return _fade(_reverb(sig, wet=wet, rt=rt))

    _save("clear1.wav", run(["C5", "E5", "G5"], 0.07, 0.45))
    _save("clear2.wav", run(["C5", "E5", "G5", "C6"], 0.065, 0.55))
    _save("clear3.wav", run(["C5", "E5", "G5", "C6", "E6"], 0.06, 0.7))
    _save("clear4.wav", run(["C5", "E5", "G5", "C6", "E6", "G6"], 0.055, 0.9, wet=0.32, rt=0.9))

    # Perfect clear: a short bright fanfare with a held chord.
    parts = []
    for i, nm in enumerate(["C5", "E5", "G5", "C6", "E6", "G6"]):
        parts.append((i * 0.075, _bell(N[nm], 1.4, decay=3.2)))
    for nm in ("C5", "G5", "E6"):
        parts.append((0.5, _bell(N[nm], 1.6, decay=2.4)))
    _save("perfect.wav", _fade(_reverb(_mix(parts, 2.3), wet=0.34, rt=1.2)), 0.9)

    # Game over: warm, slow, descending - sad but not harsh.
    parts = [(0.0, _bell(N["G5"], 1.2, decay=3.0, bright=0.5)),
             (0.28, _bell(N["E5"], 1.2, decay=3.0, bright=0.5)),
             (0.56, _bell(N["D5"], 1.2, decay=3.0, bright=0.5)),
             (0.9, _bell(N["C5"], 1.8, decay=2.4, bright=0.5)),
             (0.9, _bell(N["C4"], 1.8, decay=2.4, bright=0.2) * 0.6)]
    _save("over.wav", _fade(_reverb(_mix(parts, 2.8), wet=0.35, rt=1.1)), 0.8)


# --------------------------------------------------------------------- art
CREAM = (251, 243, 228)
SAND = (243, 228, 200)
SINDOOR = (179, 38, 30)
GOLD = (239, 143, 0)
LEAF = (46, 125, 50)
INDIGO = (21, 101, 192)
RED = (198, 40, 40)
MOTIF = (216, 190, 146)


def _bez(p0, p1, p2, steps=24):
    pts = []
    for i in range(steps + 1):
        u = i / steps
        x = (1 - u) ** 2 * p0[0] + 2 * (1 - u) * u * p1[0] + u * u * p2[0]
        y = (1 - u) ** 2 * p0[1] + 2 * (1 - u) * u * p1[1] + u * u * p2[1]
        pts.append((x, y))
    return pts


def petal(cx, cy, radius, angle, width=0.38):
    """Polygon for one petal pointing along `angle`."""
    local = _bez((0, 0), (radius * 0.55, -radius * width), (radius, 0))
    local += _bez((radius, 0), (radius * 0.55, radius * width), (0, 0))[1:]
    ca, sa = math.cos(angle), math.sin(angle)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in local]


def flower(draw, cx, cy, radius, color, petals=8, width=5, fill=None):
    for i in range(petals):
        pts = petal(cx, cy, radius, 2 * math.pi * i / petals)
        if fill:
            draw.polygon(pts, fill=fill)
        draw.line(pts + [pts[0]], fill=color, width=width, joint="curve")


def rosette(draw, cx, cy, radius, color, s=1.0):
    flower(draw, cx, cy, radius, color, petals=12, width=max(1, int(5 * s)))
    flower(draw, cx, cy, radius * 0.66, color, petals=8, width=max(1, int(4 * s)))
    for i in range(24):
        a = 2 * math.pi * i / 24
        r = radius * 1.12
        d = max(2, radius * 0.035)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        draw.ellipse([x - d, y - d, x + d, y + d], fill=color)
    r3 = radius * 0.3
    draw.ellipse([cx - r3, cy - r3, cx + r3, cy + r3], outline=color,
                 width=max(1, int(4 * s)))


def block(draw, x, y, size, color):
    r = size * 0.22
    pad = size * 0.04
    draw.rounded_rectangle([x + pad, y + pad, x + size - pad, y + size - pad],
                           radius=r, fill=color)
    lighter = tuple(min(255, int(c + (255 - c) * 0.35)) for c in color)
    draw.rounded_rectangle(
        [x + size * 0.18, y + size * 0.14, x + size * 0.68, y + size * 0.28],
        radius=size * 0.07, fill=lighter)


def logo_layer(size, with_background):
    """The logo on a transparent (or cream) square canvas."""
    S = size * 4  # supersample
    img = Image.new("RGBA", (S, S), CREAM + (255,) if with_background else (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    rosette(d, c, c, S * 0.42, SINDOOR, s=S / 700)
    b = S * 0.17
    block(d, c - b, c - b, b, RED)
    block(d, c, c - b, b, GOLD)
    block(d, c - b, c, b, INDIGO)
    block(d, c, c, b, LEAF)
    return img.resize((size, size), Image.LANCZOS)


def make_icons():
    out = os.path.join(ROOT, "tool", "icons")
    # Legacy square + round icons.
    legacy = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for name, px in legacy.items():
        d = os.path.join(out, f"mipmap-{name}")
        os.makedirs(d, exist_ok=True)
        base = logo_layer(px * 2, True)
        # square with rounded corners
        mask = Image.new("L", base.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, *base.size], radius=base.size[0] * 0.22, fill=255)
        sq = Image.new("RGBA", base.size, (0, 0, 0, 0))
        sq.paste(base, (0, 0), mask)
        sq.resize((px, px), Image.LANCZOS).save(os.path.join(d, "ic_launcher.png"))
        cm = Image.new("L", base.size, 0)
        ImageDraw.Draw(cm).ellipse([0, 0, *base.size], fill=255)
        rd = Image.new("RGBA", base.size, (0, 0, 0, 0))
        rd.paste(base, (0, 0), cm)
        rd.resize((px, px), Image.LANCZOS).save(os.path.join(d, "ic_launcher_round.png"))

    # Adaptive icon foreground (108dp canvas, art inside the 66dp safe zone).
    fg = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    for name, px in fg.items():
        d = os.path.join(out, f"mipmap-{name}")
        os.makedirs(d, exist_ok=True)
        canvas = Image.new("RGBA", (px, px), (0, 0, 0, 0))
        art = logo_layer(int(px * 0.62), False)
        off = (px - art.size[0]) // 2
        canvas.paste(art, (off, off), art)
        canvas.save(os.path.join(d, "ic_launcher_foreground.png"))

    store = os.path.join(ROOT, "store_assets")
    os.makedirs(store, exist_ok=True)
    logo_layer(512, True).convert("RGB").save(os.path.join(store, "icon_512.png"))


def _font(size, bold=True):
    for path in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def make_feature_graphic():
    W, H = 1024 * 2, 500 * 2
    img = Image.new("RGB", (W, H), CREAM)
    d = ImageDraw.Draw(img)
    for y in range(H):  # soft vertical gradient
        t = y / H
        col = tuple(int(CREAM[i] * (1 - t) + SAND[i] * t) for i in range(3))
        d.line([(0, y), (W, y)], fill=col)
    for cx, cy in ((0, 0), (W, 0), (0, H), (W, H)):
        rosette(d, cx, cy, 420, MOTIF, s=1.4)
    rosette(d, W * 0.78, H * 0.5, 300, SINDOOR, s=1.4)
    b = 100
    ox, oy = W * 0.78 - b, H * 0.5 - b
    block(d, ox, oy, b, RED)
    block(d, ox + b, oy, b, GOLD)
    block(d, ox, oy + b, b, INDIGO)
    block(d, ox + b, oy + b, b, LEAF)
    d.text((110, 300), "Alpona Blocks", font=_font(150), fill=(59, 31, 20))
    d.text((116, 500), "A calm block puzzle woven from", font=_font(54, False), fill=(138, 106, 85))
    d.text((116, 570), "Bengali folk art", font=_font(54, False), fill=(138, 106, 85))
    d.text((116, 700), "Drag  •  Clear lines  •  Relax", font=_font(48), fill=SINDOOR)
    img = img.resize((1024, 500), Image.LANCZOS)
    img.save(os.path.join(ROOT, "store_assets", "feature_graphic.png"))


if __name__ == "__main__":
    make_audio()
    make_icons()
    make_feature_graphic()
    print("assets written")
