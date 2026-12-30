"""Would the building stand while the machine runs? Loose matter weighs in Breakable, so a pile that lands somewhere new can break a floor.
check(plane, frames): plane is the drawing, frames are bench.run()'s. Compiled in WSL, as tools/salt_choir/strain.py is."""
import os, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE.parent/'salt_choir')]
from bench import material
from strain import wsl
def live(plane, folder):
    """the same for planes dumped from the running Workbench: OUT/<turn>.u16"""
    files = sorted(Path(folder).glob('*.u16'), key=lambda p: int(p.stem)); return check(plane, [(int(p.stem), np.fromfile(p, '<u2').reshape(plane.shape)) for p in files])
def check(plane, frames):
    t = Path(tempfile.gettempdir()); exe, data = t/'mw-follow', t/f'mw-follow-{os.getpid()}.u16'; go = ['wsl', '-d', 'Ubuntu-24.04', '--']
    if not exe.exists() or exe.stat().st_mtime < (HERE/'follow.cpp').stat().st_mtime: subprocess.run([*go, 'g++', '-std=c++20', '-O2', '-I', wsl(HERE.parents[1]/'native/include'), wsl(HERE/'follow.cpp'), '-o', wsl(exe)], check=True)
    h, w = plane.shape
    with data.open('wb') as f: [np.asarray(a).astype('<u2').tofile(f) for a in [plane & 65535]+[q if q.ndim == 2 else material(q) for _, q in frames]]
    try: r = subprocess.run([*go, wsl(exe), wsl(data), str(w), str(h)], capture_output=True, text=True, check=True).stdout.splitlines()
    finally: data.unlink()
    return [(' '.join([f't{frames[int(l.split()[1])-1][0]}', *l.split()[2:]]) if l.startswith('frame') else l) for l in r]
