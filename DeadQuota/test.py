from pathlib import Path
Path('feedback').mkdir(exist_ok=True)
from pathlib import Path
import sys
sys.path.insert(0,'lib')
from lupa.lua51 import LuaRuntime
vm=LuaRuntime()
for f in Path("src").rglob("*.lua"):
 vm.compile(f.read_text(encoding="utf8"),name=str(f))
import re
FORBIDDEN=["getPlayer","getCell","getWorld","getSpecificPlayer","ZombRand","Events","ModData","getGameTime","addSound","sendServerCommand",
 "sendClientCommand","instanceItem","getTimestampMs","IsoObject","IsoPlayer","IsoZombie","getOnlinePlayers","getClimateManager","getText","isServer","isClient"]
for f in Path("src/shared/sim_core").glob("*.lua"):
 code=re.sub(r"--[^\n]*","",f.read_text(encoding="utf8"))
 for name in FORBIDDEN:
  assert not re.search(r"\b"+name+r"\b",code),f"{f}: PZ API '{name}' is forbidden in sim_core"
print("sim_core purity OK")
# the backend owns the State: server adapter code must change it only through D.patch / events, never by assignment
WRITE=re.compile(r"(\bs\.[A-Za-z_]\w*(\.\w+|\[[^\]]*\])*|D\.state\(\)(\.\w+|\[[^\]]*\])+)\s*=(?!=)")
for f in Path("src/server").rglob("*.lua"):
 for n,line in enumerate(f.read_text(encoding="utf8").splitlines(),1):
  assert not WRITE.search(line.split("--")[0]),f"{f}:{n}: direct State write, use D.patch: {line.strip()}"
print("adapter State writes OK")
import subprocess
r=subprocess.run([sys.executable,"tools/golden/make_golden.py","--check"],capture_output=True,text=True)
assert r.returncode==0,r.stdout+r.stderr
print(r.stdout.strip())
pure=LuaRuntime()
pure.execute(Path("simtest.lua").read_text(encoding="utf8"))
vm.execute(Path("test.lua").read_text(encoding="utf8"))
for f in sorted(Path(".").glob("stage*.lua")):
 vm.execute(f.read_text(encoding="utf8"),name=str(f))
 print(f,"OK")

