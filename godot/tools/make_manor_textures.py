"""Textures for the redesigned Creakwood Manor rooms (from the approved concepts, 2026-11-30).
Run: python3 godot/tools/make_manor_textures.py   -> godot/textures/manor/*.png
Wall textures are drawn upright and flipped, because the game maps the bottom of a wall to the top of the image.
"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), '..', 'textures', 'manor')
os.makedirs(OUT, exist_ok=True)
R = random.Random(7)

def hexc(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

def save(img, name, flip=False):
    if flip: img = img.transpose(Image.FLIP_TOP_BOTTOM)
    img.save(os.path.join(OUT, name))
    print('wrote', name, img.size)

def grain(img, amount=10, seed=1):
    a = np.asarray(img).astype(np.int16)
    rng = np.random.default_rng(seed)
    n = rng.integers(-amount, amount + 1, size=a.shape[:2])[..., None]
    a[..., :3] = np.clip(a[..., :3] + n, 0, 255)
    return Image.fromarray(a.astype(np.uint8), img.mode)

def damask(w, h, base, motif, scale=1.0):
    """A repeating damask: a fleur/teardrop motif on a diamond grid."""
    img = Image.new('RGBA', (w, h), hexc(base))
    d = ImageDraw.Draw(img)
    cw, ch = int(64 * scale), int(96 * scale)
    m = hexc(motif)
    for row in range(-1, h // ch + 2):
        for col in range(-1, w // cw + 2):
            cx = col * cw + (cw // 2 if row % 2 else 0)
            cy = row * ch
            s = scale
            # teardrop body
            d.ellipse((cx - 14 * s, cy - 6 * s, cx + 14 * s, cy + 26 * s), fill=m)
            d.polygon([(cx, cy - 30 * s), (cx - 12 * s, cy + 2 * s), (cx + 12 * s, cy + 2 * s)], fill=m)
            # inner cut
            d.ellipse((cx - 6 * s, cy + 2 * s, cx + 6 * s, cy + 16 * s), fill=hexc(base))
            # curls
            for sx in (-1, 1):
                d.arc((cx + sx * 10 * s - 12 * s, cy + 10 * s, cx + sx * 10 * s + 12 * s, cy + 34 * s),
                      0 if sx > 0 else 180, 180 if sx > 0 else 360, fill=m, width=max(2, int(3 * s)))
                d.ellipse((cx + sx * 20 * s - 3 * s, cy + 20 * s, cx + sx * 20 * s + 3 * s, cy + 26 * s), fill=m)
            # small diamonds between
            dx, dy = cx + cw // 2, cy + ch // 2
            d.polygon([(dx, dy - 6 * s), (dx + 4 * s, dy), (dx, dy + 6 * s), (dx - 4 * s, dy)], fill=m)
    return img

def panel_wainscot(img, top, bottom, wood, dark, gold):
    """Dark wood panels from y=top to y=bottom, with a gold rail on top."""
    d = ImageDraw.Draw(img)
    w = img.width
    d.rectangle((0, top, w, bottom), fill=hexc(wood))
    pw = w // 2
    for k in range(2):
        x0 = k * pw + 12
        d.rectangle((x0, top + 22, x0 + pw - 24, bottom - 18), outline=hexc(dark), width=5)
        d.rectangle((x0 + 8, top + 30, x0 + pw - 32, bottom - 26), outline=hexc(wood, 255), width=2)
        d.line((x0 + 2, top + 24, x0 + pw - 26, top + 24), fill=(255, 220, 160, 40), width=1)
    d.rectangle((0, top - 10, w, top + 4), fill=hexc(gold))
    d.rectangle((0, top + 4, w, top + 8), fill=hexc(dark))
    d.rectangle((0, bottom - 10, w, bottom), fill=hexc(dark))

def crown(img, h, color, gold):
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, img.width, h), fill=hexc(color))
    d.rectangle((0, h - 6, img.width, h), fill=hexc(gold))
    for x in range(0, img.width, 16):
        d.rectangle((x + 4, 4, x + 10, h - 12), fill=hexc(gold, 200))

# ---------------- Entrance Hall (grand foyer): 4 m of wall per tile, 10 m tall ----------------
def foyer_wall():
    w, h = 256, 640  # 64 px per meter
    img = damask(w, h, '#1f3b2c', '#2c5440', 1.0)
    img = grain(img, 6, 2)
    crown(img, 30, '#2a1a12', '#c9a24a')
    panel_wainscot(img, h - 150, h, '#3a2216', '#22130c', '#c9a24a')
    save(img, 'foyer_wall.png', flip=True)

# ---------------- Portrait Gallery: wood panels and plum damask, 7 m tall ----------------
def gallery_wall():
    w, h = 256, 448
    img = damask(w, h, '#3a1e36', '#4c2a48', 0.8)
    img = grain(img, 6, 3)
    crown(img, 24, '#24140e', '#b8903c')
    panel_wainscot(img, h - 120, h, '#3e2618', '#22140c', '#b8903c')
    # tall wood pilasters at the tile edges
    d = ImageDraw.Draw(img)
    for x in (0, w - 14):
        d.rectangle((x, 24, x + 14, h - 120), fill=hexc('#3e2618'))
        d.line((x + 3, 24, x + 3, h - 120), fill=hexc('#5a3a24'), width=2)
    save(img, 'gallery_wall.png', flip=True)

# ---------------- Attic: rough vertical boards ----------------
def boards(name, base, w=256, h=256, vertical=True, nb=6, seed=4):
    img = Image.new('RGBA', (w, h), hexc(base))
    d = ImageDraw.Draw(img)
    rng = random.Random(seed)
    bw = (w if vertical else h) / nb
    b = hexc(base)
    for k in range(nb):
        t = rng.uniform(-18, 18)
        c = tuple(int(max(0, min(255, v + t))) for v in b[:3]) + (255,)
        if vertical:
            d.rectangle((k * bw, 0, (k + 1) * bw, h), fill=c)
            d.line((k * bw, 0, k * bw, h), fill=(20, 12, 6, 255), width=3)
            for g in range(5):
                x = k * bw + rng.uniform(6, bw - 6)
                d.line((x, rng.uniform(0, h), x + rng.uniform(-3, 3), rng.uniform(0, h)), fill=(0, 0, 0, 40), width=1)
            # nail heads
            for y in (12, h - 12):
                d.ellipse((k * bw + bw / 2 - 2, y - 2, k * bw + bw / 2 + 2, y + 2), fill=(30, 26, 24, 255))
        else:
            d.rectangle((0, k * bw, w, (k + 1) * bw), fill=c)
            d.line((0, k * bw, w, k * bw), fill=(20, 12, 6, 255), width=3)
            # staggered joints
            jx = rng.uniform(0, w)
            d.line((jx, k * bw, jx, (k + 1) * bw), fill=(20, 12, 6, 255), width=2)
            for g in range(6):
                y = k * bw + rng.uniform(4, bw - 4)
                d.line((rng.uniform(0, w), y, rng.uniform(0, w), y + rng.uniform(-1, 1)), fill=(0, 0, 0, 45), width=1)
    img = grain(img, 8, seed)
    save(img, name)

# ---------------- floors ----------------
def marble_checker():
    # diamond checker so it reads well even where the hall gets narrower or wider
    S = 512
    img = Image.new('RGBA', (S, S), hexc('#ece6dc'))
    d = ImageDraw.Draw(img)
    n = 4
    c = S / n
    for i in range(-1, n + 1):
        for j in range(-1, n + 1):
            cx, cy = i * c + c / 2, j * c + c / 2
            if (i + j) % 2 == 0:
                d.polygon([(cx, cy - c / 2), (cx + c / 2, cy), (cx, cy + c / 2), (cx - c / 2, cy)], fill=hexc('#1d1a24'))
    # veins
    rng = random.Random(9)
    for v in range(40):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        pts = [(x, y)]
        for s in range(8):
            x += rng.uniform(-14, 22); y += rng.uniform(-10, 18)
            pts.append((x, y))
        d.line(pts, fill=(140, 130, 150, 70), width=1)
    # grout lines on the diamond edges
    for i in range(-n, 2 * n):
        d.line((i * c, 0, i * c + S, S), fill=(90, 80, 70, 120), width=2)
        d.line((i * c, 0, i * c - S, S), fill=(90, 80, 70, 120), width=2)
    img = grain(img, 5, 11)
    save(img, 'foyer_floor.png')

def cobbles():
    S = 512
    img = Image.new('RGBA', (S, S), hexc('#2a2630'))
    d = ImageDraw.Draw(img)
    rng = random.Random(5)
    rows = 10
    rh = S / rows
    for r in range(rows):
        x = -rng.uniform(0, 40)
        while x < S:
            w = rng.uniform(34, 58)
            t = rng.uniform(-14, 14)
            base = (int(98 + t), int(92 + t), int(110 + t), 255)
            box = (x + 3, r * rh + 3, x + w - 3, (r + 1) * rh - 3)
            d.rounded_rectangle(box, radius=10, fill=base)
            d.rounded_rectangle((box[0] + 3, box[1] + 2, box[2] - 6, box[1] + 9), radius=4, fill=(base[0] + 22, base[1] + 22, base[2] + 22, 255))
            # wrap around horizontally so the texture tiles
            if box[2] > S:
                d.rounded_rectangle((box[0] - S, box[1], box[2] - S, box[3]), radius=10, fill=base)
            x += w
    # moss in the cracks
    for k in range(260):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        d.ellipse((x, y, x + 3, y + 2), fill=(70, 100, 60, 160))
    img = grain(img, 8, 6)
    save(img, 'drive.png')

def runner(name, base, border, inner):
    w, h = 128, 128
    img = Image.new('RGBA', (w, h), hexc(base))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 10, h), fill=hexc(border)); d.rectangle((w - 10, 0, w, h), fill=hexc(border))
    d.rectangle((14, 0, 17, h), fill=hexc(border)); d.rectangle((w - 17, 0, w - 14, h), fill=hexc(border))
    # a repeating diamond motif down the middle
    for y in range(0, h, 64):
        cx, cy = w / 2, y + 32
        d.polygon([(cx, cy - 22), (cx + 16, cy), (cx, cy + 22), (cx - 16, cy)], outline=hexc(inner), width=3)
        d.ellipse((cx - 4, cy - 4, cx + 4, cy + 4), fill=hexc(inner))
    img = grain(img, 6, 12)
    save(img, name)

def parquet():
    S = 256
    img = Image.new('RGBA', (S, S), hexc('#3a2418'))
    d = ImageDraw.Draw(img)
    rng = random.Random(3)
    bw, bl = 32, 128
    for y in range(0, S, bw):
        off = (y // bw % 2) * 64
        for x in range(-bl, S + bl, bl):
            t = rng.uniform(-14, 14)
            d.rectangle((x + off, y, x + off + bl - 2, y + bw - 2), fill=(int(70 + t), int(44 + t * 0.7), int(28 + t * 0.5), 255))
    img = grain(img, 6, 13)
    save(img, 'gallery_floor.png')

# ---------------- ceilings ----------------
def coffered(name, base, rim, inner, n=3):
    S = 512
    img = Image.new('RGBA', (S, S), hexc(base))
    d = ImageDraw.Draw(img)
    c = S / n
    for i in range(n):
        for j in range(n):
            x0, y0 = i * c, j * c
            d.rectangle((x0 + 14, y0 + 14, x0 + c - 14, y0 + c - 14), fill=hexc(rim))
            d.rectangle((x0 + 30, y0 + 30, x0 + c - 30, y0 + c - 30), fill=hexc(inner))
            d.ellipse((x0 + c / 2 - 8, y0 + c / 2 - 8, x0 + c / 2 + 8, y0 + c / 2 + 8), fill=hexc('#b8903c'))
    img = grain(img, 5, 14)
    save(img, name)

# ---------------- windows and lights ----------------
def arched_window():
    # tall arched window, moonlight blue glass, dark mullions; alpha outside the arch
    w, h = 192, 448
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    m = Image.new('L', (w, h), 0)
    md = ImageDraw.Draw(m)
    md.rectangle((0, w // 2, w, h), fill=255)
    md.ellipse((0, 0, w - 1, w - 1), fill=255)
    glass = Image.new('RGBA', (w, h))
    gd = ImageDraw.Draw(glass)
    for y in range(h):
        t = y / h
        c = (int(150 + 60 * (1 - t)), int(185 + 50 * (1 - t)), 255, 255)
        gd.line((0, y, w, y), fill=c)
    img = Image.composite(glass, img, m)
    d = ImageDraw.Draw(img)
    frame = (34, 26, 40, 255)
    # outer frame
    d.arc((0, 0, w - 1, w - 1), 180, 360, fill=frame, width=12)
    d.rectangle((0, w // 2, 11, h), fill=frame); d.rectangle((w - 12, w // 2, w, h), fill=frame)
    d.rectangle((0, h - 14, w, h), fill=frame)
    # mullions
    d.rectangle((w // 2 - 4, 0, w // 2 + 4, h), fill=frame)
    for y in range(w // 2, h, 70):
        d.rectangle((0, y, w, y + 6), fill=frame)
    d.arc((40, 40, w - 41, w - 41), 180, 360, fill=frame, width=6)
    img.putalpha(Image.fromarray(np.minimum(np.asarray(m), np.asarray(img.split()[3]))))
    save(img, 'window_arch.png')

def porthole():
    S = 256
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 0, S - 1, S - 1), fill=(60, 42, 26, 255))
    d.ellipse((18, 18, S - 19, S - 19), fill=(150, 190, 255, 255))
    d.ellipse((60, 40, 120, 90), fill=(200, 225, 255, 255))
    d.rectangle((S // 2 - 7, 18, S // 2 + 7, S - 18), fill=(60, 42, 26, 255))
    d.rectangle((18, S // 2 - 7, S - 18, S // 2 + 7), fill=(60, 42, 26, 255))
    save(img, 'porthole.png')

def siding():
    # outside of the house wings: dark purple-grey clapboard like the approved manor model
    w, h = 256, 256
    img = Image.new('RGBA', (w, h), hexc('#3a3346'))
    d = ImageDraw.Draw(img)
    rng = random.Random(21)
    rows = 8
    rh = h / rows
    for r in range(rows):
        t = rng.uniform(-8, 8)
        d.rectangle((0, r * rh, w, (r + 1) * rh), fill=(int(58 + t), int(51 + t), int(70 + t), 255))
        d.rectangle((0, (r + 1) * rh - 5, w, (r + 1) * rh), fill=(30, 26, 38, 255))
        d.line((0, r * rh + 2, w, r * rh + 2), fill=(90, 82, 104, 255), width=1)
    d.rectangle((0, 0, 8, h), fill=hexc('#24413a')); d.rectangle((w - 8, 0, w, h), fill=hexc('#24413a'))
    img = grain(img, 7, 22)
    save(img, 'siding.png')

def mist():
    S = 256
    a = np.zeros((S, S), np.float32)
    rng = np.random.default_rng(4)
    yy, xx = np.mgrid[0:S, 0:S]
    for k in range(18):
        cx, cy, r = rng.uniform(60, 196), rng.uniform(60, 196), rng.uniform(30, 80)
        a += np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / (2 * r * r)) * rng.uniform(0.3, 0.7)
    edge = np.clip(1 - (np.hypot(xx - S / 2, yy - S / 2) / (S / 2)), 0, 1) ** 1.5
    a = np.clip(a * edge, 0, 1)
    img = np.zeros((S, S, 4), np.uint8)
    img[..., 0] = 200; img[..., 1] = 215; img[..., 2] = 255
    img[..., 3] = (a * 200).astype(np.uint8)
    save(Image.fromarray(img, 'RGBA'), 'mist.png')

def gold_coins():
    S = 256
    img = Image.new('RGBA', (S, S), hexc('#8a5a10'))
    d = ImageDraw.Draw(img)
    rng = random.Random(2)
    for k in range(260):
        x, y, r = rng.uniform(-10, S + 10), rng.uniform(-10, S + 10), rng.uniform(8, 14)
        t = rng.uniform(-30, 30)
        d.ellipse((x - r, y - r * 0.8, x + r, y + r * 0.8), fill=(int(225 + t * 0.5), int(170 + t), int(40 + t * 0.4), 255), outline=(150, 100, 20, 255))
        d.ellipse((x - r * 0.4, y - r * 0.5, x, y - r * 0.1), fill=(255, 240, 170, 255))
    save(img, 'gold.png')

def clock_back():
    # the back of the tower's clock face seen from inside: glowing amber glass, numerals reversed
    S = 1024
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = S / 2
    d.ellipse((0, 0, S - 1, S - 1), fill=(60, 36, 16, 255))
    for r in range(int(c * 0.93), 0, -4):
        t = r / (c * 0.93)
        col = (255, int(200 - 60 * t), int(110 - 70 * t), 255)
        d.ellipse((c - r, c - r, c + r, c + r), fill=col)
    d.ellipse((c - c * 0.93, c - c * 0.93, c + c * 0.93, c + c * 0.93), outline=(60, 36, 16, 255), width=18)
    d.ellipse((c - c * 0.70, c - c * 0.70, c + c * 0.70, c + c * 0.70), outline=(90, 54, 22, 255), width=8)
    nums = ['XII', 'XI', 'X', 'IX', 'VIII', 'VII', 'VI', 'V', 'IV', 'III', 'II', 'I']  # reversed: seen from behind
    for k in range(12):
        a = -math.pi / 2 + k * math.tau / 12
        x, y = c + math.cos(a) * c * 0.81, c + math.sin(a) * c * 0.81
        # chunky numerals drawn as bars (I, V, X)
        txt = nums[k]
        wch = 22
        x0 = x - len(txt) * wch / 2
        for ch_i, ch in enumerate(txt):
            cx = x0 + ch_i * wch + wch / 2
            col = (50, 30, 12, 255)
            if ch == 'I': d.rectangle((cx - 4, y - 26, cx + 4, y + 26), fill=col)
            elif ch == 'V': d.line((cx - 10, y - 26, cx, y + 26, cx + 10, y - 26), fill=col, width=7)
            else: d.line((cx - 10, y - 26, cx + 10, y + 26), fill=col, width=7); d.line((cx + 10, y - 26, cx - 10, y + 26), fill=col, width=7)
    for k in range(60):
        a = k * math.tau / 60
        r0 = c * (0.88 if k % 5 else 0.85)
        d.line((c + math.cos(a) * r0, c + math.sin(a) * r0, c + math.cos(a) * c * 0.91, c + math.sin(a) * c * 0.91), fill=(60, 36, 16, 255), width=5)
    # iron spokes behind the glass
    for k in range(8):
        a = k * math.tau / 8 + 0.2
        d.line((c, c, c + math.cos(a) * c * 0.7, c + math.sin(a) * c * 0.7), fill=(80, 48, 20, 200), width=10)
    save(img, 'clock_back.png')

def _wrap_noise(n, scale, seed):
    """tileable smooth noise in 0..1 (random field low-passed in frequency space)"""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None]; fx = np.fft.fftfreq(n)[None, :]
    f *= np.exp(-(fx ** 2 + fy ** 2) * (n / scale) ** 2)
    a = np.real(np.fft.ifft2(f))
    return (a - a.min()) / (a.max() - a.min())

def dirt_path():
    """packed graveyard earth with darker damp patches, little pebbles and dry cracks (tileable)"""
    n = 256
    base = np.array(hexc('#6a5038')[:3], float)
    dark = np.array(hexc('#3e2c1e')[:3], float)
    light = np.array(hexc('#8a6c4c')[:3], float)
    a = _wrap_noise(n, 10, 1) * 0.6 + _wrap_noise(n, 40, 2) * 0.4
    img = base * (1 - a[..., None]) * 0.0 + base
    img = img + (dark - base) * np.clip((a[..., None] - 0.55) * 2.5, 0, 1) + (light - base) * np.clip((0.4 - a[..., None]) * 2.5, 0, 1)
    fine = _wrap_noise(n, 90, 3)
    img *= (0.88 + 0.24 * fine[..., None])
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), 'RGB').convert('RGBA')
    d = ImageDraw.Draw(im)
    rng = random.Random(5)
    for _ in range(110):
        x, y = rng.randrange(n), rng.randrange(n)
        r = rng.choice([1, 1, 2, 2, 3])
        c = rng.choice(['#9a8a78', '#7a6a5a', '#b0a08a', '#5a4a3a'])
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.ellipse([x + ox - r, y + oy - r, x + ox + r, y + oy + r * 0.8], fill=hexc(c))
                d.point((x + ox - r // 2, y + oy - r // 2), fill=hexc('#d8ccb8'))
    for _ in range(14):
        x, y = rng.randrange(n), rng.randrange(n)
        for k in range(rng.randint(3, 7)):
            nx, ny = x + rng.randint(-9, 9), y + rng.randint(-9, 9)
            for ox in (-n, 0, n):
                for oy in (-n, 0, n):
                    d.line([x + ox, y + oy, nx + ox, ny + oy], fill=hexc('#2e2016'), width=1)
            x, y = nx, ny
    save(grain(im, 6, 9), 'dirt.png')

def crypt_stone():
    """big old stone blocks with dark mortar and a little moss (tileable), for the crypt walls"""
    n = 256
    im = Image.new('RGBA', (n, n), hexc('#2a2630'))
    d = ImageDraw.Draw(im)
    rng = random.Random(11)
    rows = 4
    rh = n // rows
    for r in range(rows):
        off = (r % 2) * 40
        x = -off
        while x < n:
            w = rng.randint(60, 96)
            g = rng.randint(-10, 10)
            col = (88 + g, 84 + g, 98 + g, 255)
            for ox in (-n, 0, n):
                d.rectangle([x + ox + 3, r * rh + 3, x + ox + w - 3, r * rh + rh - 3], fill=col)
            x += w
    a = np.asarray(im).astype(float)
    nz = _wrap_noise(n, 30, 4)
    a[..., :3] *= (0.8 + 0.35 * nz[..., None])
    moss = np.clip((_wrap_noise(n, 20, 6) - 0.68) * 4, 0, 1)[..., None]
    a[..., :3] = a[..., :3] * (1 - moss * 0.6) + np.array([60, 90, 50]) * moss * 0.6
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')
    save(grain(im, 8, 12), 'crypt_stone.png', flip=True)

def cobweb():
    """A corner cobweb (anchored at the top-left corner), soft white threads on transparent."""
    S = 512
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(21)
    spokes = 9
    angs = [ (math.pi / 2) * (k / (spokes - 1)) + rng.uniform(-0.04, 0.04) for k in range(spokes)]
    L = S * 0.98
    col = (235, 235, 240, 210)
    for a in angs:
        d.line([(0, 0), (math.cos(a) * L, math.sin(a) * L)], fill=col, width=3)
    r = 30
    while r < L:
        pts = []
        for a in angs:
            rr = r * rng.uniform(0.95, 1.05)
            pts.append((math.cos(a) * rr, math.sin(a) * rr))
        # sagging threads between spokes
        for k in range(len(pts) - 1):
            a0, a1 = pts[k], pts[k + 1]
            seg = []
            for t in range(9):
                u = t / 8
                sag = 1.0 - 0.06 * math.sin(u * math.pi)
                seg.append(((a0[0] * (1 - u) + a1[0] * u) * sag, (a0[1] * (1 - u) + a1[1] * u) * sag))
            d.line(seg, fill=(230, 230, 236, 170), width=2)
        r += rng.uniform(26, 40)
    # a few broken, drooping strands
    for _ in range(5):
        a = rng.uniform(0.2, 1.3); r0 = rng.uniform(100, 400)
        x0, y0 = math.cos(a) * r0, math.sin(a) * r0
        d.line([(x0, y0), (x0 + rng.uniform(-20, 20), y0 + rng.uniform(40, 110))], fill=(230, 230, 236, 140), width=2)
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    save(img, 'cobweb.png')

def porthole_moon():
    """The attic's big round window: a thick carved wooden ring, a cross of mullions, and a moonlit cloudy sky."""
    S = 512
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:S, 0:S].astype(float)
    cx = cy = S / 2
    r = np.hypot(xx - cx, yy - cy)
    a = np.zeros((S, S, 4))
    # sky gradient + clouds
    nz = np.asarray(Image.fromarray((_wrap_noise(S, 6, 5) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10))).astype(float) / 255
    sky = np.stack([18 + 30 * (1 - yy / S), 34 + 46 * (1 - yy / S), 80 + 80 * (1 - yy / S)], -1)
    cl = np.clip((nz - 0.45) * 2.2, 0, 1)[..., None]
    sky = sky * (1 - cl * 0.7) + np.array([110, 125, 170]) * cl * 0.7
    # the moon, upper left
    mr = np.hypot(xx - S * 0.36, yy - S * 0.32)
    moon = np.clip((S * 0.13 - mr) / 3, 0, 1)[..., None]
    sky = sky * (1 - moon) + np.array([235, 240, 255]) * moon
    glow = np.exp(-(mr / (S * 0.22)) ** 2)[..., None]
    sky = sky + np.array([60, 70, 90]) * glow
    a[..., :3] = sky
    a[..., 3] = 255
    # wooden ring with a lighter inner bevel
    wood = np.array([70, 48, 30]) * (0.8 + 0.4 * _wrap_noise(S, 12, 3)[..., None])
    ring = (r > S * 0.40)
    a[..., :3] = np.where(ring[..., None], wood, a[..., :3])
    bevel = (r > S * 0.40) & (r < S * 0.43)
    a[..., :3] = np.where(bevel[..., None], wood * 1.45, a[..., :3])
    rim = (r > S * 0.47) & (r < S * 0.49)
    a[..., :3] = np.where(rim[..., None], wood * 0.55, a[..., :3])
    a[..., 3] = np.where(r < S * 0.495, 255, 0)
    # cross mullions with a slight tilt, like the concept
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')
    d = ImageDraw.Draw(im)
    w = 14
    for ang in (0.08, 0.08 + math.pi / 2):
        dx, dy = math.cos(ang) * S * 0.41, math.sin(ang) * S * 0.41
        d.line([(cx - dx, cy - dy), (cx + dx, cy + dy)], fill=(58, 40, 26, 255), width=w)
    d.ellipse((cx - 16, cy - 16, cx + 16, cy + 16), fill=(58, 40, 26, 255))
    save(im, 'porthole_moon.png')

if __name__ == '__main__':
    clock_back()
    foyer_wall(); gallery_wall()
    boards('attic_wall.png', '#5a4028', vertical=True, nb=5, seed=4)
    boards('attic_roof.png', '#4a3420', vertical=False, nb=6, seed=8)
    boards('attic_floor.png', '#5c4430', vertical=True, nb=4, seed=10)
    boards('trunk.png', '#5a3418', vertical=False, nb=4, seed=15)
    marble_checker(); cobbles(); parquet()
    runner('runner_red.png', '#9a1424', '#d8b050', '#d8b050')
    runner('runner_purple.png', '#4a2470', '#c9a24a', '#c9a24a')
    coffered('foyer_ceiling.png', '#2a1a12', '#3a2416', '#1e120c')
    coffered('gallery_ceiling.png', '#20140e', '#2e1c12', '#180e08', n=2)
    arched_window(); porthole(); siding(); mist(); gold_coins()
    dirt_path(); crypt_stone()
    cobweb(); porthole_moon()
