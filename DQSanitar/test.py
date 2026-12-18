from pathlib import Path
Path('feedback').mkdir(exist_ok=True)
from pathlib import Path
import sys
sys.path.insert(0,'lib')
from lupa.lua51 import LuaRuntime
vm=LuaRuntime()
for f in Path("src").rglob("*.lua"):
 vm.compile(f.read_text(encoding="utf8"),name=str(f))
vm.execute(Path("test.lua").read_text(encoding="utf8"))
for f in sorted(Path(".").glob("stage*.lua")):
 vm.execute(f.read_text(encoding="utf8"),name=str(f))
 print(f,"OK")

