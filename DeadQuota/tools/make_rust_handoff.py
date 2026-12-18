#!/usr/bin/env python3
"""Pack the Rust-session handoff: contract, server sim_core Lua files, golden vectors (+ the golden README).
   python tools/make_rust_handoff.py  ->  ../outputs/rust_handoff/DeadQuota-sim_core-v1.0-handoff.zip
The client-only files (client_core, weather, director) are NOT included: the client backend stays Lua."""
import zipfile, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parent
OUT = REPO / "outputs" / "rust_handoff"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.check_call([sys.executable, str(ROOT / "tools/golden/make_golden.py"), "--check"])   # the file must match the reference
SERVER = ["rng", "util", "adapt", "hazard", "screamer", "campaign", "outbreak", "patch", "core"]
files = {"BRIDGE_CONTRACT.md": REPO / "docs/BRIDGE_CONTRACT.md",
         "golden/golden_vectors.json": ROOT / "tools/golden/golden_vectors.json",
         "golden/README.md": ROOT / "tools/golden/README.md",
         "reference/backend_facade.lua": ROOT / "src/shared/backend_facade.lua",
         "reference/simtest.lua": ROOT / "simtest.lua"}
for n in SERVER: files[f"sim_core/{n}.lua"] = ROOT / f"src/shared/sim_core/{n}.lua"
readme = """# DeadQuota sim_core -> Rust handoff (contract v1.0)

- BRIDGE_CONTRACT.md      normative description (events, queries, commands, State, PRNG, fallback)
- sim_core/*.lua          the server reference implementation to port (rng, util, adapt, hazard, screamer, campaign, outbreak, patch, core)
- golden/                 golden_vectors.json + README.md (format and comparison rules): the port is correct when every scenario matches
- reference/              optional: backend_facade.lua (how the mod calls PzRust, with the pcall fallback) and simtest.lua (pure-Lua unit tests)

Not in scope for Rust: client_core.lua, weather.lua, director.lua (the client backend stays Lua).
"""
out = OUT / "DeadQuota-sim_core-v1.0-handoff.zip"
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("README.md", readme)
    for arc, path in files.items(): z.write(path, arc)
with zipfile.ZipFile(out) as z:
    assert z.testzip() is None
    print(out, sum(i.file_size for i in z.infolist()) // 1024, "KB uncompressed;", len(z.namelist()), "files")
    for n in z.namelist(): print("  ", n)
