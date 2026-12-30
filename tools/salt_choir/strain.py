"""strain.py MODULE [x,y,r ...]   what works hard in a district as drawn, and what comes down after each cut (each is tried on its own).
Runs the engine's own load field through strain.cpp, compiled once with the compiler in WSL."""
import importlib, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
HERE = Path(__file__).resolve().parent


def wsl(p): p = Path(p).resolve(); return '/mnt/'+p.drive[0].lower()+p.as_posix()[2:]


def run(m, cuts=()):
    tmp = Path(tempfile.gettempdir()); exe, plane = tmp/'salt-strain', tmp/f'salt-strain-{os.getpid()}.u16'
    if not exe.exists() or exe.stat().st_mtime < (HERE/'strain.cpp').stat().st_mtime: subprocess.run(['wsl', '-d', 'Ubuntu-24.04', '--', 'g++', '-std=c++20', '-O2', '-I', wsl(HERE.parents[1]/'native/include'), wsl(HERE/'strain.cpp'), '-o', wsl(exe)], check=True)
    (m.P.a & 65535).astype('<u2').tofile(plane); h, w = m.P.a.shape
    go = lambda c: subprocess.run(['wsl', '-d', 'Ubuntu-24.04', '--', 'env', 'PROBE='+os.environ.get('PROBE', ''), wsl(exe), wsl(plane), str(w), str(h), *map(str, c)], capture_output=True, text=True, check=True).stdout.splitlines()
    try:
        with ThreadPoolExecutor(4) as pool: return list(pool.map(go, [()]+[tuple(c) for c in cuts]))
    finally: plane.unlink()


if __name__ == '__main__':
    m = importlib.import_module(sys.argv[1]).draw(); cuts = [tuple(int(v) for v in a.split(',')) for a in sys.argv[2:]]; first, *rest = run(m, cuts)
    print(first[0], 'contacts work past their strength as drawn; the worst:'); print('\n'.join('  '+q[2:] for q in first[1:26]))
    for c, q in zip(cuts, rest): print('CUT', c); print('\n'.join(v for v in q if not v.startswith(('h ', 'hot'))))
