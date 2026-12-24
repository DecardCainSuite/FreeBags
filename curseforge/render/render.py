"""Draws the windows of a Free addon from its real Lua code, without the game.

  python3 curseforge/render/render.py [scene name part]      (from the repository folder)

wow_ui.lua keeps the anchors, sizes, colours and texts the addon sets; wow_data.lua and scenes.lua stand for the game's
API with made-up data; this script loads the addon's .toc and paints each scene to curseforge/shots/<scene>.png.
Game pictures (icons, coins...) come from https://github.com/Gethe/wow-ui-textures: a clone (or partial clone) whose
folder is given by WOW_TEXTURES. The game's fonts are not redistributable: Liberation Sans Narrow (apt package
fonts-liberation-sans-narrow) stands in for Arial Narrow, and for Friz Quadrata in the game's tooltips.
Needs: pip install lupa pillow
"""
import io, os, re, subprocess, sys
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "curseforge", "shots")
TEX = os.environ.get("WOW_TEXTURES", "wow-ui-textures")
ONLY = sys.argv[1] if len(sys.argv) > 1 else ""
NARROW = "/usr/share/fonts/truetype/liberation/LiberationSansNarrow-Regular.ttf"
Z = 3
fonts, images = {}, {}


def font(px):
    px = max(4, round(px * 4) / 4)
    if px not in fonts:
        fonts[px] = ImageFont.truetype(NARROW, px)
    return fonts[px]


toc_path = [f for f in os.listdir(ROOT) if f.endswith(".toc")][0]
ADDON = toc_path[:-4]
toc = open(os.path.join(ROOT, toc_path), encoding="utf-8").read().splitlines()
rt = LuaRuntime(unpack_returned_tuples=True)
G = rt.globals()
G.VERSION = [l.split(":", 1)[1].strip() for l in toc if l.startswith("## Version")][0]


def run(name):
    rt.execute(open(os.path.join(HERE, name), encoding="utf-8").read())


run("wow_ui.lua")
G.MeasureText = lambda t, size, flags="": font(float(size) * 8).getlength(t) / 8
run("wow_data.lua")
ns = rt.table()
G.ns = ns
if os.path.exists(os.path.join(HERE, "scenes.lua")):
    run("scenes.lua")                             # the game's API for this addon, then SCENES
load = rt.eval("function(src, name, addon, ns) local f = assert(loadstring(src, name)); f(addon, ns) end")
for line in toc:
    line = line.strip()
    if line and not line.startswith("#") and "LibDBIcon" not in line and not line.endswith("Minimap.lua"):
        p = line.replace("\\", "/")
        load(open(os.path.join(ROOT, p), encoding="utf-8-sig").read(), "@Interface/AddOns/%s/%s" % (ADDON, p), ADDON, ns)

tree = None


def game_file(path):
    """A picture of the game, found without regard to case."""
    global tree
    if tree is None:
        names = subprocess.run(["git", "-C", TEX, "ls-tree", "-r", "--name-only", "HEAD"], capture_output=True, text=True, check=True).stdout.split("\n")
        tree = {n.lower(): n for n in names}
    k = re.sub(r"\.(tga|blp)$", "", path.replace("\\", "/").split("Interface/", 1)[-1], flags=re.I).lower() + ".png"
    if k not in tree:
        raise SystemExit("no picture in the game's textures: " + path)
    data = subprocess.run(["git", "-C", TEX, "show", "HEAD:" + tree[k]], capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(data)).convert("RGBA")


def texture(path):
    if isinstance(path, (int, float)):              # the game names an icon by its file number
        path = G.ICON_FILES[int(path)]
    if path is None or "white8x8" in str(path).lower():
        return None
    path = str(path)
    if path not in images:
        own = "AddOns\\%s\\" % ADDON
        if own in path:
            f = os.path.join(ROOT, path.split(own, 1)[1].replace("\\", "/"))
            images[path] = Image.open(f if os.path.exists(f) else f + ".tga").convert("RGBA")
        else:
            images[path] = game_file(path)
    return images[path]


def rgba(c, alpha):
    v = [c[i] if c[i] is not None else 1 for i in (1, 2, 3, 4)]
    v[3] *= alpha
    return tuple(round(max(0, min(1, x)) * 255) for x in v)


TOKEN = re.compile(r"\|T([^:|]*):(\d+):?(\d*)([^|]*)\|t|\|c(\w{8})|\|r|\|H.*?\|h|\|h")


MAPPED = {}


def drawable(text):
    """The text without the characters the font has no drawing for (noted, and listed at the end)."""
    out = ""
    for ch in text:
        if ch not in MAPPED:
            MAPPED[ch] = ch.isspace() or font(48).getmask(ch).getbbox() is not None and bytes(font(48).getmask(ch)) != bytes(font(48).getmask("\uffff"))
        out += ch if MAPPED[ch] else ""
    return out


def pieces(text, color):
    text = drawable(text)
    pos, cur, out = 0, color, []
    for m in TOKEN.finditer(text):
        if m.start() > pos:
            out.append(("text", text[pos:m.start()], cur))
        if m.group(1):
            out.append(("image", (m.group(1), int(m.group(3) or m.group(2)), m.group(4)), cur))
        elif m.group(5):
            h = m.group(5)
            cur = tuple(int(h[i:i + 2], 16) for i in (2, 4, 6)) + (color[3],)
        elif m.group(0) == "|r":
            cur = color
        pos = m.end()
    if pos < len(text):
        out.append(("text", text[pos:], cur))
    return out


def draw_text(img, it, x0, y0, x1, y1):
    k = Z * it.scale
    f = font(it.size * k)
    lh = it.size * G.LINE * k
    lines = [str(v) for v in it.lines.values()]
    w_of = lambda ps: sum(f.getlength(v) if kind == "text" else v[1] * k for kind, v, _ in ps)
    color = rgba(it.color or rt.table(1, 1, 1, 1), it.alpha)
    y = y0 if it.top or it.justifyV == "TOP" else (y0 + y1) / 2 - lh * len(lines) / 2
    stroke = max(1, round(Z * 0.55)) if "OUTLINE" in str(it.flags) else 0
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for line in lines:
        ps = pieces(line, color[:3] + (255,))
        w = w_of(ps)
        if it.limit and w > it.limit * k + 2:       # the game cuts a text that does not fit
            CUT.append(line)
            plain, code = line, ""
            while plain and w_of(pieces(plain + "...", color)) > it.limit * k:
                plain = plain[:-1]
            ps = pieces(plain + "...", color[:3] + (255,))
            w = w_of(ps)
        x = x0 if it.justify == "LEFT" else x1 - w if it.justify == "RIGHT" else (x0 + x1 - w) / 2
        for kind, v, c in ps:
            if kind == "text":
                d.text((x, y + lh / 2), v, font=f, fill=c, anchor="lm", stroke_width=stroke, stroke_fill=(0, 0, 0, 255))
                x += f.getlength(v)
            else:
                s = round(v[1] * k)
                t = texture(v[0])
                n = [int(q) for q in v[2].split(":") if q]
                if len(n) >= 8:
                    t = t.crop((n[4] * t.width // n[2], n[6] * t.height // n[3], n[5] * t.width // n[2], n[7] * t.height // n[3]))
                layer.alpha_composite(t.resize((s, s), Image.LANCZOS), (round(x), round(y + lh / 2 - s / 2)))
                x += s
        y += lh
    return layer, color[3]


def paint(img, it, fx, fy):
    X = lambda v: (v - fx) * Z
    Y = lambda v: (fy - v) * Z
    x0, y0, x1, y1 = X(it.l), Y(it.t), X(it.r), Y(it.b)
    if it.kind in ("FontString", "EditBox"):
        if not it.lines or not any(str(v) for v in it.lines.values()) or it.alpha <= 0:
            return
        layer, a = draw_text(img, it, x0, y0, x1, y1)
        if a < 255:
            layer.putalpha(layer.getchannel("A").point(lambda v: v * a // 255))
        bx = [0, 0]
    else:
        if it.empty or (it.texture is None and it.color is None):
            return
        b = [round(x0), round(y0), round(x1), round(y1)]
        # a line one unit thick keeps its thickness wherever it falls
        w = max(b[2] - b[0], 1 if x1 - x0 > 0.05 else 0)
        h = max(b[3] - b[1], 1 if y1 - y0 > 0.05 else 0)
        if w <= 0 or h <= 0:
            return
        c = rgba(it.color or it.vcolor or rt.table(1, 1, 1, 1), it.alpha)
        t = texture(it.texture)
        if t is None:
            layer = Image.new("RGBA", (w, h), c)
        else:
            tc = [v for v in it.texcoord.values()] if it.texcoord else None
            if tc and len(tc) == 4:
                l, r, tp, bt = tc[0] * t.width, tc[1] * t.width, tc[2] * t.height, tc[3] * t.height
                t = t.crop((round(l), round(tp), round(r), round(bt)))
            layer = t.resize((w, h), Image.LANCZOS)
            if it.desat:
                g = layer.convert("L")
                layer = Image.merge("RGBA", (g, g, g, layer.getchannel("A")))
            layer = Image.merge("RGBA", [ch.point(lambda v, m=m: v * m // 255) for ch, m in zip(layer.split(), c)])
        bx = b[:2]
        if it.rotation:
            layer = layer.rotate(it.rotation * 57.29578, expand=True, resample=Image.BICUBIC)
            bx = [round((x0 + x1 - layer.width) / 2), round((y0 + y1 - layer.height) / 2)]
    if it.clip:                                     # what a scroll frame hides
        k = it.clip
        keep = Image.new("L", layer.size, 0)
        keep.paste(255, (max(0, round(X(k.l)) - bx[0]), max(0, round(Y(k.t)) - bx[1]), max(0, round(X(k.r)) - bx[0]), max(0, round(Y(k.b)) - bx[1])))
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), keep))
    if it.blend == "ADD":
        full = Image.new("RGBA", img.size, (0, 0, 0, 0))
        full.paste(layer, tuple(bx))
        a = full.getchannel("A")
        add = Image.merge("RGB", [ImageChops.multiply(ch, a) for ch in full.split()[:3]])
        lit = ImageChops.add(img.convert("RGB"), add)
        lit.putalpha(img.getchannel("A"))
        img.paste(lit)
        return
    if bx[0] < 0 or bx[1] < 0:
        layer = layer.crop((max(0, -bx[0]), max(0, -bx[1]), layer.width, layer.height))
        bx = [max(0, bx[0]), max(0, bx[1])]
    if bx[0] < img.width and bx[1] < img.height:
        img.alpha_composite(layer, tuple(bx))


CUT = []
os.makedirs(OUT, exist_ok=True)
G.Login(ADDON)
for scene in G.SCENES.values():
    res = scene[2]()                                # -> the frame to draw, or { l, r, t, b } on the screen, more frames...
    G.Settle()
    db = G[ADDON + "DB"]
    errs = db and db.errors
    if errs and len(errs) and ADDON != "FreeBugs":
        raise SystemExit("%s: %s: %s" % (scene[1], errs[1].where, errs[1].msg))
    if ONLY not in scene[1]:
        continue
    frames = [f for f in (res if isinstance(res, tuple) else (res,))]
    pad = scene.pad or 0
    rs = [G.Rect(f) for f in frames]
    l, r, t, b = min(q.l for q in rs) - pad, max(q.r for q in rs) + pad, max(q.t for q in rs) + pad, min(q.b for q in rs) - pad
    img = Image.new("RGBA", (round((r - l) * Z), round((t - b) * Z)), (0, 0, 0, 0))
    CUT.clear()
    for f in frames:
        for it in G.Dump(f).values():
            paint(img, it, l, t)
    img.save(os.path.join(OUT, scene[1] + ".png"))
    print(scene[1], img.size, "| cut:", sorted(set(CUT)))
print("no glyph:", [c for c, ok in MAPPED.items() if not ok])
print("not drawn:", ", ".join(sorted(str(k) for k in G.MISSING.keys())))
