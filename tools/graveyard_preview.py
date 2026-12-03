"""Render a still mock-up of the graveyard window at a few levels, from the
same sprites (Graveyard.tga) and level list (Graveyard.lua) the addon uses.

    python3 tools/graveyard_preview.py      -> tools/out/preview-L<level>.png
"""
import math
import os
import random
import re

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'tools', 'out')
PX, SW, SH, HEAD, EDGE = 2, 320, 200, 86, 6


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


def render(level, graves, kills, assists, deaths):
    n_graves = len(graves)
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
    # the field: big graves in front, then half-size, tiny, and dots
    gd = ImageDraw.Draw(scene)
    lst = sorted(graves, key=lambda g: -(g[1] + g[2] + g[3]))
    idx = 0
    big_slots = (136, 184, 88, 232, 40, 280)
    # dots first (back), then tiny, medium, big
    order_big = lst[:6]
    med = lst[6:6 + 25]
    small = lst[31:31 + 84]
    dots = lst[115:]
    di = 0
    for r, (y, sp) in enumerate(((117, 3), (115, 3), (113, 2.6), (111, 2.4), (109, 2.2), (107, 2),
                                 (105, 2), (103, 1.8), (101, 1.6), (99, 1.5))):
        count = int((292 - 28) / sp)
        size = PX if r < 4 else (1.5 if r < 7 else 1)
        x0 = 160 - (count - 1) * sp / 2
        dim = 0.55 + 0.45 * (1 - (r + 1) / 10)
        for k in range(count):
            if di >= len(dots):
                break
            c = CLASS[dots[di][4]]
            cx, cy = (x0 + k * sp) * PX, (y + (k % 2) * 0.5) * PX
            gd.rectangle((cx - size / 2, cy - size / 2, cx + size / 2 - 0.01, cy + size / 2 - 0.01),
                         fill=tuple(int(v * dim) for v in c) + (255,))
            di += 1
    si = 0
    for (y, count, sp) in ((135, 26, 10), (128, 28, 9), (122, 30, 8.5)):
        x0 = 160 - (count - 1) * sp / 2
        for k in range(count):
            if si >= len(small):
                break
            g = small[si]
            f = g[1] + g[2] + g[3]
            put(scene, 'm_head' if f >= 6 else 'm_stone' if f >= 3 else 'm_cross', round(x0 + k * sp), y)
            si += 1
    mi = 0
    for (y, count, sp) in ((160, 12, 22), (147, 13, 20)):
        x0 = 160 - (count - 1) * sp / 2
        for k in range(count):
            if mi >= len(med):
                break
            g = med[mi]
            s1 = crop(tier(g[1] + g[2] + g[3]), scale=1)
            cx = int((x0 + k * sp) * PX)
            scene.alpha_composite(s1, (cx - s1.width // 2, y * PX - s1.height))
            mi += 1
    rest = len(lst) - 6 - len(med) - len(small) - di
    if rest > 0:
        text(gd, (SW * PX - 8, 94 * PX), "+%d more graves beyond the fence (see Kills)" % rest, 10, (190, 190, 215, 255), 'ra')
    draw_layer({'fx'})
    draw_layer({'side', 'front'})
    for i, g in enumerate(order_big):
        name, k, a, dd, cls = g
        cx = big_slots[i] * PX
        bottom = 188 * PX
        mound = crop('mound')
        scene.alpha_composite(mound, (cx - mound.width // 2, bottom - 26 - mound.height))
        s = crop(tier(k + a + dd))
        scene.alpha_composite(s, (cx - s.width // 2, bottom - 30 - s.height))
        if dd > k + a:
            gh = crop('nemesis')
            scene.alpha_composite(gh, (cx + 10 - gh.width // 2, bottom - 30 - s.height + 4 - gh.height))
        text(gd, (cx, bottom - 14), name, 11, CLASS[cls] + (255,), 'ms')
        f = font(11)
        sa, sb = str(k + a), str(dd)
        wa, ws, wb = gd.textlength(sa, font=f), gd.textlength('/', font=f), gd.textlength(sb, font=f)
        x0 = cx - (wa + ws + wb) / 2
        text(gd, (x0, bottom - 2), sa, 11, (85, 255, 85, 255), 'ls')
        text(gd, (x0 + wa, bottom - 2), '/', 11, (230, 230, 230, 255), 'ls')
        text(gd, (x0 + wa + ws, bottom - 2), sb, 11, (255, 85, 85, 255), 'ls')
    if n_graves == 0:
        text(gd, (SW, 140 * PX), "No graves yet.", 13, (190, 190, 215, 255), 'mm')
    img.alpha_composite(scene, (ox, oy))
    # header
    d = ImageDraw.Draw(img)
    bx, by = EDGE + 8, EDGE + 8
    d.rectangle((bx, by, bx + 51, by + 51), fill=(242, 191, 51, 255))
    d.rectangle((bx + 2, by + 2, bx + 49, by + 49), fill=(82, 51, 13, 255))
    text(d, (bx + 26, by + 22), str(level), 20, (255, 220, 90, 255), 'mm')
    text(d, (bx + 26, by + 46), "LEVEL", 8, (242, 191, 77, 255), 'ms')
    tx = bx + 64
    text(d, (tx, by + 2), "GRAVEYARD", 17, (217, 209, 255, 255))
    total = kills + assists
    f = font(11)
    x = tx
    for part, col in (("%d kills " % total, (85, 255, 85)), ("(%d killing blows, %d assists)   " % (kills, assists), (153, 170, 153)),
                      ("%d deaths   " % deaths, (255, 85, 85)), ("%d graves" % n_graves, (217, 217, 230))):
        text(d, (x, by + 26), part, 11, col + (255,))
        x += d.textlength(part, font=f)
    lo, hi = (0 if level == 1 else level * level), (level + 1) ** 2
    lit = 20 if level >= 100 else int((total - lo) / (hi - lo) * 20)
    sy = by + 46
    d.rectangle((tx - 2, sy - 2, tx + 20 * 12, sy + 9), fill=(10, 8, 15, 255))
    for i in range(20):
        c = (217, 51, 38) if level >= 100 else (242, 191, 51) if i < lit else (46, 41, 61)
        d.rectangle((tx + i * 12, sy, tx + i * 12 + 9, sy + 7), fill=c + (255,))
    msg = "Max level reached" if level >= 100 else "%d / %d kills to level %d" % (total, hi, level + 1)
    text(d, (tx + 250, sy - 2), msg, 11, (255, 217, 102, 255))
    nxt = "Every decoration unlocked" if level >= 100 else "Next: " + UN[level][4]
    text(d, (W - EDGE - 10, HEAD + EDGE - 22), nxt, 11, (255, 208, 96, 255), 'ra')
    d.rectangle((W - EDGE - 26, EDGE + 6, W - EDGE - 6, EDGE + 26), fill=(120, 20, 20, 255))
    text(d, (W - EDGE - 16, EDGE + 16), "x", 12, (255, 220, 200, 255), 'mm')

    def btn(x1, y, w, h, label, on=False):
        d.rectangle((x1 - w, y, x1 - 1, y + h - 1), fill=(13, 10, 20, 255))
        d.rectangle((x1 - w + 2, y + 2, x1 - 3, y + h - 3), fill=(158, 115, 31, 255) if on else (64, 51, 87, 255))
        text(d, (x1 - w / 2, y + h / 2), label, 10, (235, 235, 235, 255), 'mm')
        return x1 - w - 4
    x = W - EDGE - 30
    x = btn(x, EDGE + 8, 64, 20, "Killed by")
    x = btn(x, EDGE + 8, 64, 20, "Kills")
    x = btn(x, EDGE + 8, 80, 20, "Graveyard", True)
    x = btn(x - 6, EDGE + 8, 18, 20, "+")
    btn(x + 2, EDGE + 8, 18, 20, "-")
    btn(W - EDGE - 30, EDGE + 34, 64, 18, "Visit...")
    return img


SYL1 = "Gor Zul Urk Mog Krag Taz Vex Grub Lok Drez Nash Brog Zig Tor Hras Mir Gul Ash Rok Tau Siz Kez Dron Zal Mor Jin Ug Nar".split()
SYL2 = "zak bash ra gg zik a nak ar ka o vak ul rok gi mul esh dor ix ga tha rim uz".split()
CLS = list(CLASS)


def fake(level):
    rnd = random.Random(level)
    total = level * level
    n = max(3, min(1200, total // 8))
    out, names = [], set()
    while len(out) < n:
        nm = rnd.choice(SYL1) + rnd.choice(SYL2) + (rnd.choice(SYL2) if len(out) > 300 else '')
        if nm in names:
            continue
        names.add(nm)
        i = len(out)
        k = rnd.randrange(4) + (12 + rnd.randrange(30) if i < 6 else 0) + (rnd.randrange(6) if i < 30 else 0)
        out.append((nm, k, rnd.randrange(3), rnd.randrange(3) + (rnd.randrange(8) if i < 6 else 0), rnd.choice(CLS)))
    out[1] = (out[1][0], 1, 1, 40, out[1][4])
    return out, total


if __name__ == '__main__':
    import random as _r
    os.makedirs(OUT, exist_ok=True)
    for level in (2, 10, 25, 50, 100):
        graves, total = fake(level)
        assists = total // 5
        render(level, graves, total - assists, assists, sum(g[3] for g in graves)).save(
            os.path.join(OUT, 'preview-L%d.png' % level))
    print("ok")
