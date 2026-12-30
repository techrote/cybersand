"""Run a Play plane in the native World, headless, and read back the cells.
SALT_PLAYER names a folder with Godot 4.7 and a godot project beside it, as for tools/salt_choir/photo.py.
run(plane, ticks, edits) -> [(tick, uint8[h, w, k])]: material low byte, state, material high byte.
edits = [(tick, x, y, w, h, material name or 'empty')], what a brush would do at that tick."""
import hashlib, json, os, shutil, struct, subprocess, sys, tempfile, zlib
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent/'exemplar_maps')]
from art import ID, RGB
def material(f): return f[..., 0].astype(int) | (f[..., 2].astype(int) << 8 if f.shape[-1] > 2 else 0)
def run(plane, ticks, edits=(), workers=4, timeout=300, probes=()):
    a = np.asarray(plane, np.uint32); h, w = a.shape; raw = a.astype('<u4').view(np.uint8).reshape(-1, 4)[:, :3].tobytes(); root = Path(os.environ['SALT_PLAYER'])
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        t = Path(t); (t/'plane').write_bytes(raw); env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
        for k in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'): (t/k).mkdir(); env[k] = str(t/k)
        cmd = [str(root/'Godot_v4.7-stable_win64.exe'), '--headless', '--path', str(root/'godot'), '--script', str(HERE/'bench.gd'), '--', str(t/'plane'), str(w), str(h), hashlib.sha256(raw).hexdigest(), str(t/'out'), str(workers), '1', ','.join(map(str, ticks)), ';'.join(f'{x},{y}' for x, y in probes) or '-']
        if edits: (t/'edits').write_text(json.dumps(sorted([k, x, y, ww, hh, 0 if m == 'empty' else ID[m]] for k, x, y, ww, hh, m in edits))); cmd.append(str(t/'edits'))
        r = subprocess.run(cmd, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout, env=env); log = r.stdout+r.stderr
        if r.returncode or 'MW DONE' not in log: raise RuntimeError(log[-1500:])
        raw = (t/'out').read_bytes()
    out, o = [], 0
    while o < len(raw):
        k, n = struct.unpack_from('<II', raw, o); o += 8; q = np.frombuffer(zlib.decompress(raw[o:o+n], 47), np.uint8); out.append((k, q.reshape(h, w, -1))); o += n
    run.log = '\n'.join(l for l in log.splitlines() if l.startswith('MW')); return out
def picture(f, scale=1, box=None):
    from PIL import Image
    m = material(f)
    if box: x, y, w, h = box; m = m[y:y+h, x:x+w]; f = f[y:y+h, x:x+w]
    c = RGB[m].copy(); lit = (f[..., 1] > 0) & np.isin(m, [ID[k] for k in ('synaptech', 'memory-mesh', 'signal-lamp', 'conductive-granules')]); c[lit] = (255, 60, 220)
    return Image.fromarray(c).resize((c.shape[1]*scale, c.shape[0]*scale), 0)
