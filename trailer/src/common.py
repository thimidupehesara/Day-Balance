from pathlib import Path
import os
import shutil

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'out'
OUT.mkdir(exist_ok=True)

def binary(name):
    explicit = os.environ.get(name.upper())
    found = explicit or shutil.which(name)
    if found:
        return found
    matches = list((ROOT / 'tools').rglob(name + '.exe'))
    if not matches:
        raise RuntimeError(f'{name} is required: install it on PATH or unpack it into trailer/tools')
    return str(matches[0])
