"""Render a still mock-up of the graveyard window at a few levels, from the
same sprites (Graveyard.tga) and level list (Graveyard.lua) the addon uses.

    python3 tools/graveyard_preview.py      -> tools/out/preview-L<level>.png
"""
import math
import os
import re

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'tools', 'out')
PX, SW, SH, HEAD, EDGE = 2, 320, 200, 72, 6


def load_atlas():
    raw = open(os.path.join(ROOT, 'Graveyard.tga'), 'rb').read()
    w, h = raw[12] | raw[13] << 8, raw[14] | raw[15] << 8
    im = Image.frombytes('RGBA', (w, h), raw[18:18 + w * h * 4], 'raw', 'BGRA')
    im = im.transpose(Image.FLIP_TOP_BOTTOM)
    art = open(os.path.join(ROOT, 'GraveyardArt.lua')).read()
    sprites = {}
    for m in re.finditer(r'(\w+) = \{ w = (\d+), h = (\d+), (.*?) \},\n', art):
        frames = [tuple(map(int, f)) for f in re.findall(r'\{ (\d+), (\d+) \}', m.group(4))]
        sprites[m.group(1)] = (int(m.group(2)), int(m.group(3)), frames)
    return im, sprites


def unlocks():
    src = open(os.path.join(ROOT, 'Graveyard.lua')).read()
    block = src[src.index('local UNLOCKS = {'):src.index('GY.UNLOCKS')]
    return [(k, int(x), int(y), layer, name) for k, x, y, layer, name in
            re.findall(r'\{ "(\w+)",\s+(-?\d+), (-?\d+),\s+"(\w+)",\s+"([^"]*)" \}', block)]


ATLAS, SPR = load_atlas()
UN = unlocks()
assert len(UN) == 100, len(UN)


def crop(name, frame=0, scale=PX):
    w, h, fr = SPR[name]
    x, y = fr[frame % len(fr)]
    return ATLAS.crop((x, y, x + w, y + h)).resize((w * scale, h * scale), Image.NEAREST)


def put(img, name, x, y, ox=0, oy=0, frame=0, alpha=1.0):
    """bottom centre at art pixel (x, y) of the scene."""
    s = crop(name, frame)
    if alpha < 1:
        a = s.getchannel('A').point(lambda v: int(v * alpha))
        s.putalpha(a)
    img.alpha_composite(s, (ox + int(x * PX - s.width / 2), oy + int(y * PX - s.height)))


def font(size):
    for f in ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',):
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def text(d, xy, s, size, fill, anchor='la'):
    f = font(size)
    x, y = xy
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (1, 1)):
        d.text((x + dx, y + dy), s, font=f, fill=(0, 0, 0, 255), anchor=anchor)
    d.text((x, y), s, font=f, fill=fill, anchor=anchor)


CLASS = {'WARRIOR': (199, 156, 110), 'ROGUE': (255, 244, 104), 'HUNTER': (170, 211, 114),
         'SHAMAN': (0, 112, 222), 'MAGE': (63, 199, 235), 'WARLOCK': (135, 136, 238),
         'PRIEST': (255, 255, 255), 'DRUID': (255, 124, 10)}
GRAVES = [("Gorzak", 2, 9, 'ROGUE'), ("Urkbash", 41, 3, 'WARRIOR'), ("Mogra", 19, 2, 'SHAMAN'),
          ("Tazzik", 8, 4, 'MAGE'), ("Vexa", 3, 1, 'WARLOCK'), ("Grubnak", 1, 0, 'HUNTER'),
          ("Lokar", 6, 7, 'DRUID'), ("Shadowfang", 12, 1, 'ROGUE'), ("Drezz", 2, 2, 'PRIEST'),
          ("Nashka", 1, 1, 'MAGE'), ("Brog", 4, 0, 'WARRIOR'), ("Ziggi", 1, 0, 'SHAMAN')]


def tier(f):
    return 'g_crypt' if f >= 30 else 'g_obelisk' if f >= 15 else 'g_head' if f >= 6 else 'g_small' if f >= 3 else 'g_cross'


def render(level, kills, n_graves):
    W, H = SW * PX + EDGE * 2, SH * PX + HEAD + EDGE * 2
    img = Image.new('RGBA', (W, H), (13, 10, 20, 255))
    d = ImageDraw.Draw(img)
    for i, c in enumerate(((13, 10, 20), (107, 92, 133), (41, 33, 56), (26, 20, 36))):
        d.rectangle((i * PX, i * PX, W - 1 - i * PX, H - 1 - i * PX), fill=c + (255,))
    ox, oy = EDGE, HEAD + EDGE
    scene = Image.new('RGBA', (SW * PX, SH * PX))
    scene.alpha_composite(ATLAS.crop((0, 0, SW, SH)).resize((SW * PX, SH * PX), Image.NEAREST))
    glow = crop('glow', scale=PX * 2)
    glow.putalpha(glow.getchannel('A').point(lambda v: int(v * 0.65)))
    scene.alpha_composite(glow, (262 * PX - glow.width // 2, 21 * PX - glow.height // 2))
    put(scene, 'bloodmoon' if level >= 100 else 'moon', 262, 32)
    for x, y in ((20, 12), (64, 30), (104, 8), (142, 26), (186, 36), (214, 8), (300, 30), (236, 52)):
        put(scene, 'star', x, y)
    got = UN[:level]
    order = {'sky': 0, 'far': 1, 'mid': 2, 'fx': 4, 'side': 5, 'front': 5}

    def draw_layer(layers):
        for i, (k, x, y, layer, _) in enumerate(got):
            if layer not in layers or k == 'bloodmoon':
                continue
            if k == 'fireflies':
                for j in range(5):
                    put(scene, 'firefly', 20 + ((i + 1) * 37 + (j + 1) * 61) % 280, 110 + ((i + 1) * 13 + (j + 1) * 29) % 80)
            elif k == 'fog':
                for j in range(5):
                    put(scene, 'fog', j * 96 + 48 - 20, 100 if i == 40 else 108, alpha=0.9)
            elif k == 'shooting':
                put(scene, 'shooting', 110, 22)
            else:
                put(scene, k, x, y, alpha=0.75 if k == 'ghost' else 1)

    draw_layer({'sky'})
    draw_layer({'far'})
    draw_layer({'fx'} if False else set())
    draw_layer({'mid'})
    # graves
    gd = ImageDraw.Draw(scene)
    for i, (name, k, dd, cls) in enumerate(GRAVES[:n_graves]):
        col, row = i % 6, i // 6
        cx = 30 * PX + col * 86 + 43
        bottom = 100 * PX + row * 88 + 88
        mound = crop('mound')
        scene.alpha_composite(mound, (cx - mound.width // 2, bottom - 26 - mound.height))
        t = tier(k + dd)
        s = crop(t)
        scene.alpha_composite(s, (cx - s.width // 2, bottom - 30 - s.height))
        if dd > k:
            g = crop('nemesis')
            scene.alpha_composite(g, (cx + 10 - g.width // 2, bottom - 30 - s.height + 4 - g.height))
        text(gd, (cx, bottom - 14), name, 11, CLASS[cls] + (255,), 'ms')
        f = font(11)
        a, b = str(k), str(dd)
        wa, ws, wb = gd.textlength(a, font=f), gd.textlength('/', font=f), gd.textlength(b, font=f)
        x0 = cx - (wa + ws + wb) / 2
        text(gd, (x0, bottom - 2), a, 11, (85, 255, 85, 255), 'ls')
        text(gd, (x0 + wa, bottom - 2), '/', 11, (230, 230, 230, 255), 'ls')
        text(gd, (x0 + wa + ws, bottom - 2), b, 11, (255, 85, 85, 255), 'ls')
    draw_layer({'fx'})
    draw_layer({'side', 'front'})
    if n_graves == 0:
        text(gd, (SW, 140 * PX), "No graves yet.", 13, (190, 190, 215, 255), 'mm')
    img.alpha_composite(scene, (ox, oy))
    # header
    d = ImageDraw.Draw(img)
    bx, by = EDGE + 8, EDGE + 8
    d.rectangle((bx, by, bx + 43, by + 43), fill=(242, 191, 51, 255))
    d.rectangle((bx + 2, by + 2, bx + 41, by + 41), fill=(82, 51, 13, 255))
    text(d, (bx + 22, by + 20), str(level), 18, (255, 220, 90, 255), 'mm')
    text(d, (bx + 22, by + 38), "LEVEL", 8, (242, 191, 77, 255), 'ms')
    tx = bx + 56
    text(d, (tx, by + 2), "GRAVEYARD", 17, (217, 209, 255, 255))
    total_d = sum(g[2] for g in GRAVES[:n_graves])
    text(d, (tx, by + 24), "%d graves   " % n_graves, 11, (217, 217, 230, 255))
    f = font(11)
    w1 = d.textlength("%d graves   " % n_graves, font=f)
    text(d, (tx + w1, by + 24), "%d kills   " % kills, 11, (85, 255, 85, 255))
    w2 = d.textlength("%d kills   " % kills, font=f)
    text(d, (tx + w1 + w2, by + 24), "%d deaths" % total_d, 11, (255, 85, 85, 255))
    lo, hi = (0 if level == 1 else level * level), (level + 1) ** 2
    lit = 20 if level >= 100 else int((kills - lo) / (hi - lo) * 20)
    sy = by + 42
    d.rectangle((tx - 2, sy - 2, tx + 20 * 12, sy + 9), fill=(10, 8, 15, 255))
    for i in range(20):
        c = (217, 51, 38) if level >= 100 else (242, 191, 51) if i < lit else (46, 41, 61)
        d.rectangle((tx + i * 12, sy, tx + i * 12 + 9, sy + 7), fill=c + (255,))
    msg = "Max level reached" if level >= 100 else "%d / %d kills to level %d" % (kills, hi, level + 1)
    text(d, (tx + 250, sy - 2), msg, 11, (255, 217, 102, 255))
    nxt = "Every decoration unlocked" if level >= 100 else "Next: " + UN[level][4]
    text(d, (W - EDGE - 10, EDGE + 34), nxt, 11, (255, 208, 96, 255), 'ra')
    d.rectangle((W - EDGE - 26, EDGE + 6, W - EDGE - 6, EDGE + 26), fill=(120, 20, 20, 255))
    text(d, (W - EDGE - 16, EDGE + 16), "x", 12, (255, 220, 200, 255), 'mm')
    sbx = W - EDGE - 34 - 110
    sby = EDGE + 8
    d.rectangle((sbx, sby, sbx + 109, sby + 17), fill=(13, 10, 20, 255))
    d.rectangle((sbx + 2, sby + 2, sbx + 107, sby + 15), fill=(64, 51, 87, 255))
    text(d, (sbx + 55, sby + 9), "Most fought", 10, (235, 235, 235, 255), 'mm')
    text(d, (sbx - 6, sby + 9), "Sort:", 10, (180, 180, 190, 255), 'rm')
    return img


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for level, kills, n in ((1, 2, 3), (12, 151, 8), (34, 1170, 12), (60, 3625, 12), (100, 10000, 12)):
        render(level, kills, n).save(os.path.join(OUT, 'preview-L%d.png' % level))
    print("ok")
