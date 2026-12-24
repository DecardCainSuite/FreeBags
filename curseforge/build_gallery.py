"""Free suite - CurseForge gallery builder (style guide: graphite + ember, 2048x1024, Inter).

Usage (from the repo root):  python3 curseforge/build_gallery.py
Reads   curseforge/slides.json  and the logo curseforge/images/<Addon>-logo-400.png
Writes  curseforge/images/<prefix>_<n>.png  (2048x1024)

Each slide lists shots, drawn by curseforge/render/render.py. A frame shows curseforge/shots/<shot id>.png (or .jpg)
whole, as large as the room allows; when the file is missing, it is a dashed orange placeholder that says what to draw.
CHROMIUM=<path> uses that browser instead of the one Playwright installs.
--published: missing screenshots are left out, and a slide with none is skipped (writes curseforge/gallery.json with
the slides kept, for the description's gallery list).
"""
import json, os, sys, base64, html, asyncio
from PIL import Image
PUBLISHED = "--published" in sys.argv
from playwright.async_api import async_playwright

ROOT = os.getcwd()
CF = os.path.join(ROOT, "curseforge")
data = json.load(open(os.path.join(CF, "slides.json"), encoding="utf-8"))
ADDON, NAME, PREFIX = data["addon"], data["name"], data["prefix"]

def b64(path):
    mime = "image/jpeg" if path.lower().endswith((".jpg", ".jpeg")) else "image/png"
    with open(path, "rb") as f:
        return "data:" + mime + ";base64," + base64.b64encode(f.read()).decode()

def shot_path(sid):
    for ext in (".png", ".jpg"):
        p = os.path.join(CF, "shots", sid + ext)
        if os.path.exists(p): return p

LOGO = b64(os.path.join(CF, "images", f"{ADDON}-logo-400.png"))

def md(s):
    """`code` -> orange code, **bold** -> bold; everything else escaped."""
    s = html.escape(s)
    out, code, bold = "", False, False
    i = 0
    while i < len(s):
        if s[i] == "`":
            out += "</code>" if code else "<code>"; code = not code; i += 1; continue
        if s.startswith("**", i):
            out += "</b>" if bold else "<b>"; bold = not bold; i += 2; continue
        out += s[i]; i += 1
    return out

def frame(shot, w, h):
    path = shot_path(shot["id"])
    style = f"width:{w}px;height:{h}px"
    if path:
        iw, ih = Image.open(path).size
        k = min(w / iw, h / ih, shot.get("max", 1.6) / 3)   # shots have 3 pixels per game unit: small ones are not blown up
        w, h = round(iw * k), round(ih * k)
        style = f"width:{w}px;height:{h}px"
        inner = f'<div class="shot" style="{style};background-image:url({b64(path)})"></div>'
    else:
        inner = (f'<div class="hole" style="{style}"><div class="hl">SCREENSHOT</div>'
                 f'<div class="hw">{md(shot["what"])}</div>'
                 f'<div class="hf">shots/{html.escape(shot["id"])}.png</div></div>')
    tag = f'<div class="tag">{md(shot["tag"])}</div>' if shot.get("tag") else ""
    return f'<div class="fr">{inner}{tag}</div>'

CSS = """
*{box-sizing:border-box;margin:0;padding:0}
body{width:1024px;height:512px;overflow:hidden;font-family:Inter,sans-serif;color:#eceef3;
 background:linear-gradient(135deg,#1c1d22 0%,#121317 60%,#0e0f12 100%);position:relative}
.halo{position:absolute;right:-120px;top:-160px;width:520px;height:420px;border-radius:50%;
 background:radial-gradient(closest-side,rgba(255,138,61,.30),rgba(255,138,61,0));filter:blur(10px)}
.top{position:absolute;left:0;right:0;top:0;height:3px;background:#ff8a3d}
.left{position:absolute;left:44px;top:40px;width:330px}
.right{position:absolute;right:30px;top:28px;bottom:28px;width:590px;display:flex;flex-direction:column;
 gap:26px;justify-content:center;align-items:center}
.brand{display:flex;align-items:center;gap:10px;margin-bottom:22px}
.brand img{width:34px;height:34px}
.brand span{font-size:14px;color:#b3b6bf;letter-spacing:.06em;text-transform:uppercase}
.suite{font-size:10px;color:#ff8a3d;letter-spacing:.14em;text-transform:uppercase;margin-bottom:8px}
h1{font-size:46px;font-weight:800;line-height:1.02;margin-bottom:14px}
h2{font-size:28px;font-weight:800;line-height:1.1;margin-bottom:12px}
p{font-size:14px;line-height:1.5;color:#c4c7cf;margin-bottom:14px}
ul{list-style:none}
li{font-size:14px;line-height:1.45;color:#dfe1e7;margin:0 0 9px 18px;position:relative}
li:before{content:"";position:absolute;left:-16px;top:7px;width:7px;height:7px;border-radius:50%;background:#ff8a3d}
code{font-family:"DejaVu Sans Mono",monospace;font-size:12.5px;color:#ff8a3d;background:rgba(255,138,61,.10);
 padding:1px 5px;border-radius:4px}
b{color:#fff}
.hero .logo{width:72px;height:72px;margin-bottom:18px;border-radius:16px}
.fr{position:relative}
.shot{background-size:100% 100%;background-repeat:no-repeat;filter:drop-shadow(0 12px 22px rgba(0,0,0,.6))}
.wide .left{width:270px;left:32px}
.wide .right{width:680px;right:22px}
.strip .left{width:640px}
.strip .right{left:22px;right:22px;width:auto;top:auto;bottom:30px}
.row .right{flex-direction:row;gap:18px}
.hole{border:2px dashed rgba(255,138,61,.85);border-radius:8px;background:rgba(255,138,61,.05);
 display:flex;flex-direction:column;justify-content:center;align-items:center;text-align:center;padding:18px}
.hl{font-size:11px;letter-spacing:.2em;color:#ff8a3d;font-weight:700;margin-bottom:8px}
.hw{font-size:14px;color:#e6e7ec;line-height:1.4;max-width:90%}
.hf{font-size:11px;color:#80838f;margin-top:10px;font-family:"DejaVu Sans Mono",monospace}
.tag{position:absolute;left:12px;bottom:-11px;background:#ff8a3d;color:#1a0d05;font-size:11px;font-weight:700;
 padding:4px 9px;border-radius:5px;box-shadow:0 4px 10px rgba(0,0,0,.4)}
"""

def page(slide, first):
    shots = slide.get("shots", [])
    n = max(1, len(shots))
    # one frame, several stacked, several side by side ("row"); "wide" narrows the text, "strip" puts a very wide shot
    # across the bottom of the slide
    room, high = (980, 250) if slide.get("strip") else (680, 444) if slide.get("wide") else (590, 444)
    if slide.get("row"):
        ratios = [(lambda i: i.width / i.height)(Image.open(shot_path(s["id"]))) if shot_path(s["id"]) else 1 for s in shots]
        free = room - 18 * (n - 1)                       # the same height for all, the widths follow
        sizes = [(int(free * r / sum(ratios)), high) for r in ratios]
    else:
        share = int((high - 26 * (n - 1)) / n)           # stacked: what a small shot does not use goes to the others
        needs = []
        for s in shots:
            path = shot_path(s["id"])
            iw, ih = Image.open(path).size if path else (1, 1)
            needs.append(int(min(room / iw, s.get("max", 1.6) / 3) * ih) if path else share)
        big = [i for i in range(n) if needs[i] > share]
        spare = sum(share - h for h in needs if h <= share) // max(1, len(big))
        sizes = [(room, share + spare if i in big else share) for i in range(n)] if shots else [(room, share)]
    frames = "".join(frame(s, w, h) for s, (w, h) in zip(shots, sizes))
    bullets = "".join(f"<li>{md(b)}</li>" for b in slide.get("bullets", []))
    if first:
        left = (f'<div class="left hero"><img class="logo" src="{LOGO}"><div class="suite">Free suite · WoW Forever</div>'
                f'<h1>{md(NAME)}</h1><p>{md(slide.get("text", ""))}</p><ul>{bullets}</ul></div>')
    else:
        left = (f'<div class="left"><div class="brand"><img src="{LOGO}"><span>{md(NAME)}</span></div>'
                f'<h2>{md(slide["title"])}</h2><p>{md(slide.get("text", ""))}</p><ul>{bullets}</ul></div>')
    return f'<html><head><meta charset="utf-8"><style>{CSS}</style></head><body class="{" ".join(k for k in ("wide", "strip", "row") if slide.get(k))}"><div class="halo"></div><div class="top"></div>{left}<div class="right">{frames}</div></body></html>'

if PUBLISHED:
    kept = []
    for s in data["slides"]:
        s = dict(s); s["shots"] = [x for x in s.get("shots", []) if shot_path(x["id"])]
        if s["shots"]: kept.append(s)
    data["slides"] = kept

async def main():
    out_dir = os.path.join(CF, "images")
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path=os.environ.get("CHROMIUM"))
        pg = await b.new_page(viewport={"width": 1024, "height": 512}, device_scale_factor=2)
        for i, slide in enumerate(data["slides"], 1):
            await pg.set_content(page(slide, i == 1))
            await pg.wait_for_timeout(150)
            path = os.path.join(out_dir, f"{PREFIX}_{i}.png")
            await pg.screenshot(path=path)
            print("wrote", os.path.relpath(path, ROOT))
        await b.close()
    if PUBLISHED:
        json.dump([{"file": f"images/{PREFIX}_{i}.png", "title": s.get("title", NAME), "text": s.get("text", "")}
                   for i, s in enumerate(data["slides"], 1)],
                  open(os.path.join(CF, "gallery.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)

asyncio.run(main())
