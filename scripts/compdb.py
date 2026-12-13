"""Merge kernel Kbuild commands, external modules and ARM userspace flags for clangd."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path.cwd()
build = root / "out" / os.environ.get("BOARD", "imx6ull") / "linux"
generator = root / "third_party/linux_mainline/scripts/clang-tools/gen_compile_commands.py"
gcc = os.environ["CROSS_COMPILE"] + "gcc"
sysroot = subprocess.check_output([gcc, "-print-sysroot"], text=True).strip()


def kbuild(directory):
    with tempfile.TemporaryDirectory(dir=build) as tmp:
        db = Path(tmp) / "commands.json"
        subprocess.run([sys.executable, generator, "-d", directory, "-o", db], check=True)
        return json.loads(db.read_text())


commands = kbuild(build)
# New files have no .cmd yet. Borrow flags from an ARM kernel C file until built.
sample = next(c for c in commands if c["file"].endswith("/init/main.c"))
for folder in sorted((root / "drivers").glob("*/Makefile")):
    module = folder.parent
    actual = {Path(c["file"]): c for c in kbuild(module)}
    for src in module.rglob("*.c"):
        if src.name.endswith(".mod.c"):
            continue
        if src in actual:
            commands.append(actual[src])
            continue
        flags = sample["command"].split(" -DKBUILD_MODFILE=")[0]
        name = src.stem.replace("-", "_")
        commands.append(dict(directory=str(build), file=str(src),
            command=f"""{flags} -DMODULE -DKBUILD_MODNAME='"{name}"' -DKBUILD_BASENAME='"{name}"' -D__KBUILD_MODNAME={name} -c {src}"""))

for src in sorted((root / "apps").glob("*/*.c")):
    commands.append(dict(directory=str(root), file=str(src),
                         arguments=[gcc, "--sysroot=" + sysroot, *sys.argv[1:], "-c", str(src)]))

with tempfile.NamedTemporaryFile(mode="w", dir=root / "out", delete=False) as output:
    json.dump(commands, output, indent=2)
os.replace(output.name, root / "compile_commands.json")
print(f"clangd 已更新 {len(commands)} 条编译命令")
