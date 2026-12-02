"""Load FreeChat in a fake client (Lua 5.1) and run the Lua test file given as argument.
Usage: python3 -I tests/run.py <addon dir> <test.lua>"""
import sys, os, re
from lupa import lua51

addon_dir, test = sys.argv[1], sys.argv[2]
L = lua51.LuaRuntime(unpack_returned_tuples=True)
here = os.path.dirname(os.path.abspath(__file__))

def run_file(path, *args):
    src = open(path, encoding="utf-8").read()
    fn = L.eval("function(src, name) local f, e = loadstring(src, '@' .. name); if not f then error(e) end; return f end")(src, os.path.basename(path))
    return fn(*args)

run_file(os.path.join(here, "wowmock.lua"))
toc = [l.strip().replace("\\", "/") for l in open(os.path.join(addon_dir, "FreeBags.toc"), encoding="utf-8") if l.strip() and not l.startswith("#")]
ns = L.table()
for rel in toc:
    run_file(os.path.join(addon_dir, rel), "FreeBags", ns)
L.globals().NS = ns
run_file(test)
