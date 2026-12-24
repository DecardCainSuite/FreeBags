# Pictures for the Free Bags gallery

These are not screenshots: `curseforge/render/render.py` loads the addon's own Lua files from this folder, gives them a
small stand-in for the game's interface and made-up data (`render/wow_ui.lua`, `render/wow_data.lua`,
`render/scenes.lua`), and draws the frames the addon built. Icons are the game's own. Arial Narrow is replaced by
Liberation Sans Narrow, tooltips have a plain frame, and nothing of the 3D world is shown.

From the repo root, after a change to the addon:

```
pip install lupa pillow playwright
WOW_TEXTURES=<clone of github.com/Gethe/wow-ui-textures> python3 -I curseforge/render/render.py
python3 curseforge/build_gallery.py --published
```

The first command draws the pictures below, the second builds `images/` and `gallery.json` from `slides.json`.
Look at every picture before publishing it.

- `bags.png` — The bag window
- `search.png` — The bag window with a search typed
- `special.png` — The quiver, reagent and keyring groups, an empty quiver slot hovered
- `bank.png` — The bank and the bags side by side
- `alts.png` — The Characters window
- `options.png` — The options window
- `groups.png` — The bag window in the Categories view
