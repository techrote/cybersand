"""Reaction Atlas core: materials, labelled pocket layout, native lab runs and cell counts.

Nothing here simulates a material. Pockets are drawn into a uint16 plane; the
native World is run by lab.gd and only its published cells are measured."""
import gzip, hashlib, json, os, re, shutil, struct, subprocess, zlib
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]

def catalogue():
    text = (REPO/'native/include/cybersand/material.hpp').read_text(encoding='utf-8')
    table = text[text.index('kMaterialDefinitions{{'):]
    row = re.compile(r'\{"([^"]+)",\s*MaterialState::(\w+),\s*([\d\']+),\s*\{([^}]*)\},\s*(\w+),\s*(\w+),\s*(\w+),\s*'
                     r'RuleKernel::(\w+),\s*([^,]+),\s*(static_cast<[^>]*>\([^)]*\)|[^,]+),', re.S)
    out = []
    for i, m in enumerate(row.finditer(table)):
        out.append(dict(id=i, name=m[1], state=m[2], density=int(m[3].replace("'", '')),
                        rgba=[int(v) for v in m[4].split(',')], movable=m[5] == 'true', valid=m[6] == 'true',
                        kernel=m[8], a=m[9], b=m[10]))
    if (len(out) != 329 or out[6]['name'] != 'fire' or
            [m['name'] for m in out[234:]] != ['swollen-clay', 'alloy-filings', 'trellis-bud', 'latch-relay',
                'lime-mortar', 'kiln-brick', 'tempered-pane', 'quench-tile', 'felt-board', 'pitch-pine', 'fire-door', 'salt-plaster',
                'dock-moss', 'salt-vine', 'ash-fern', 'lantern-cap', 'spark-fuse', 'float-switch', 'smoke-eye', 'trip-bolt',
                'hydraulic-lime', 'sand-cast', 'boiler-scale', 'ceramic-fibre', 'bitumen-roll', 'straw-bale', 'frost-block', 'cast-wax',
                'foam-concrete', 'tempering-clay', 'oilcloth', 'sea-cement', 'slag-glass', 'copper-laminate', 'bloom-steel', 'shock-grout',
                'smoke-baffle', 'steam-trap', 'salt-screen', 'cullet-chute', 'filings-grate', 'oil-wick', 'ember-screen', 'soot-bed',
                'reed-knot', 'salt-fan', 'brick-ivy', 'cinder-cup', 'rust-root', 'silk-pod', 'salt-bladder', 'ash-mat',
                'oil-float', 'brine-probe', 'frost-stat', 'steam-bell', 'glass-counter', 'ore-pickup', 'root-tap', 'flue-stat',
                'diode-plate', 'fork-relay', 'coincidence-gate', 'odd-gate', 'seal-relay', 'tick-relay', 'drop-glass', 'flood-patch',
                'fireclay', 'kiln-shelf', 'char-board', 'drench-pad', 'drain-cord', 'slip-grout', 'stitch-plate', 'ash-cement',
                'blast-laminate', 'mesh-concrete', 'ablative-tile', 'brine-seal', 'jacket-cable', 'retained-glass', 'bare-mesh', 'cable-core',
                'lava-crust', 'cladding-panel', 'cladding-core', 'ladle-lining', 'enamel-steel', 'condenser-fin', 'lagged-pipe', 'powered-louvre',
                'shade-glass', 'sentry-plate', 'sentry-tripped']): raise SystemExit('material table changed; review catalogue()')
    return out
MAT = catalogue()
import sys; sys.path.insert(0, str(REPO/'tools/material_finish'))
import finishes
class Names(dict):
    """'granite-block@granite-faceted' is that material with that authored look (look number in the high byte)."""
    def __missing__(self, k):
        base, _, look = k.partition('@'); row = next((r for r in finishes.ROWS if r[1] == look), None)
        if row is None or row[2] != self.get(base): raise KeyError(k)
        return row[2] | row[0] << 8
ID = Names({m['name']: m['id'] for m in MAT if m['valid']})
NAME = {v: k for k, v in ID.items()}
RGB = np.array([m['rgba'][:3] for m in MAT], np.uint8)
def tag(name): return f'{name} {ID[name]}'

# 5x7 glyphs, one byte per column, bit 0 at the top.
_F = ('0000000000 00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649552250 0005030000 001C224100 0041221C00 '
      '14083E0814 08083E0808 0050300000 0808080808 0060600000 2010080402 3E5149453E 00427F4000 4261514946 2141454B31 '
      '1814127F10 2745454539 3C4A494930 0171090503 3649494936 064949291E 0036360000 0056360000 0814224100 1414141414 '
      '0041221408 0201510906 324979413E 7E1111117E 7F49494936 3E41414122 7F4141221C 7F49494941 7F09090901 3E4149497A '
      '7F0808087F 00417F4100 2040413F01 7F08142241 7F40404040 7F020C027F 7F0408107F 3E4141413E 7F09090906 3E4151215E '
      '7F09192946 4649494931 01017F0101 3F4040403F 1F2040201F 3F4038403F 6314081463 0708700807 6151494543').split()
FONT = {chr(32+i): [int(c[j:j+2], 16) for j in range(0, 10, 2)] for i, c in enumerate(_F)}

WALL, ENERGY = ID['wall'], {}
T = 4          # shell thickness; a Rocket jumps two cells

class Pocket:
    """One isolated chamber. draw(c) receives a Canvas in interior coordinates."""
    def __init__(self, role, caption, draw, size=(56, 40), goal=None, shell='wall'):
        self.role, self.caption, self.draw = role, caption, draw
        self.w, self.h = size
        self.goal, self.shell = goal, shell

class Exp:
    """One numbered comparison: working case, matched controls and variants side by side."""
    def __init__(self, key, title, family, pockets, note, rules=(), ticks=600, columns=None, goal=None):
        self.key, self.title, self.family, self.pockets = key, title, family, pockets
        self.note, self.rules, self.columns = note, list(rules), columns
        for p in pockets: p.goal = p.goal or goal

class Canvas:
    def __init__(self, a): self.a = a; self.h, self.w = a.shape
    def rect(self, x, y, w, h, m):
        if x < 0 or y < 0 or x+w > self.w or y+h > self.h or w < 1 or h < 1: raise ValueError(f'rect {x,y,w,h} outside {self.w}x{self.h}')
        self.a[y:y+h, x:x+w] = ID[m]; return self
    def dot(self, x, y, m): return self.rect(x, y, 1, 1, m)
    def disc(self, cx, cy, r, m):
        yy, xx = np.ogrid[:self.h, :self.w]
        self.a[(xx-cx)**2+(yy-cy)**2 <= r*r+r*.4] = ID[m]; return self
    def box(self, x, y, w, h, m, t=2):
        self.rect(x, y, w, t, m); self.rect(x, y+h-t, w, t, m); self.rect(x, y, t, h, m); return self.rect(x+w-t, y, t, h, m)
    def line(self, pts, m, t=1):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(abs(x1-x0), abs(y1-y0), 1)
            for i in range(n+1):
                x, y = round(x0+(x1-x0)*i/n), round(y0+(y1-y0)*i/n)
                self.rect(x, y, t, t, m)
        return self

def text(a, x, y, s, ink, scale=1):
    for ch in s.upper():
        for i, col in enumerate(FONT.get(ch, FONT['?'])):
            for j in range(7):
                if col >> j & 1: a[y+j*scale:y+(j+1)*scale, x+i*scale:x+(i+1)*scale] = ID[ink]
        x += 6*scale

def wrap(s, n):
    def fill(words):
        lines, cur = [], ''
        for word in words:
            if cur and len(cur)+(cur[-1] != '-')+len(word) > n: lines.append(cur); cur = word
            else: cur = (cur+(' ' if cur and cur[-1] != '-' else '')+word)
        return lines+[cur]
    whole = fill(s.split()); parts = []
    for word in s.split():
        cut = word.rfind('-', 0, n)+1 if len(word) > n else 0
        parts += [word[:cut], word[cut:]] if cut else [word]
    split = fill(parts)                        # a long name breaks at its hyphen when that costs no extra line
    return split if len(split) == len(whole) else whole

class Grid:
    def __init__(self, name, title, width, exps, ink='led-white', gap=8, height=None, ticks=None):
        self.name, self.title, self.exps, self.ink = name, title, exps, ink
        self.ticks = ticks
        x, y, rowh = gap, gap+20, 0
        self.places = []
        for e in exps:
            cols = e.columns or len(e.pockets)
            rows = [e.pockets[i:i+cols] for i in range(0, len(e.pockets), cols)]
            ew = max(sum(p.w+2*T for p in r)+gap//2*(len(r)-1) for r in rows)
            head = wrap(f'{e.key} {e.title}', max(ew//6, 6))
            capn = [max(len(wrap(p.caption, (p.w+2*T)//6)) for p in r) for r in rows]
            eh = 9*len(head)+2+sum(9*(n)+2+max(p.h for p in r)+2*T+4 for n, r in zip(capn, rows))
            if x+ew+gap > width: x = gap; y += rowh+gap; rowh = 0
            if x+ew+gap > width: raise ValueError(f'{e.key} is {ew} wide')
            self.places.append((e, x, y, ew, eh, head, rows, capn)); x += ew+gap; rowh = max(rowh, eh)
        need = y+rowh+gap
        self.w, self.h = width, height or max(512, -(-need//64)*64)
        a = np.zeros((self.h, self.w), np.uint16)
        text(a, gap, gap, title, ink, 2)
        self.index = []
        for e, x, y, ew, eh, head, rows, capn in self.places:
            for s in head: text(a, x, y, s, ink); y += 9
            y += 2; n = 0
            for r, cn in zip(rows, capn):
                px = x
                for p in r:
                    num = e.key+chr(65+n); n += 1
                    for k, s in enumerate(wrap(p.caption, (p.w+2*T)//6)): text(a, px, y+9*k, s, ink)
                    top = y+9*cn+2
                    a[top:top+p.h+2*T, px:px+p.w+2*T] = ID[p.shell]
                    inner = a[top+T:top+T+p.h, px+T:px+T+p.w]; inner[:] = 0
                    p.draw(Canvas(inner))
                    self.index.append(dict(pocket=num, exp=e, p=p, x=px+T, y=top+T, w=p.w, h=p.h,
                                           start=counts(inner)))
                    px += p.w+2*T+gap//2
                y += 9*cn+2+max(p.h for p in r)+2*T+4
        self.a = a
        self.bytes = a.astype('<u2').tobytes()
        self.sha = hashlib.sha256(self.bytes).hexdigest()
    def shifted(self, dx, dy):
        """The identical layout moved on a larger canvas: outcomes that change were position luck."""
        import copy
        q = copy.copy(self); q.w, q.h = self.w+64, self.h+64
        q.a = np.zeros((q.h, q.w), np.uint16); q.a[dy:dy+self.h, dx:dx+self.w] = self.a
        q.index = [dict(i, x=i['x']+dx, y=i['y']+dy) for i in self.index]
        q.bytes = q.a.astype('<u2').tobytes(); q.sha = hashlib.sha256(q.bytes).hexdigest(); return q
    def pocket(self, num): return next(i for i in self.index if i['pocket'] == num)

def counts(m):
    m = m & 255 if m.dtype != np.uint8 else m             # a look is not another material
    v, n = np.unique(m, return_counts=True)
    return {NAME[int(k)]: int(c) for k, c in zip(v, n) if k}

def schedule(end, fine=64, step=4, grow=1.06):
    """Dense early, then geometric; always even and ends exactly on `end`."""
    t, out = 0, [0]
    while t < end:
        t = t+step if t < fine else max(t+step, int(t*grow)//4*4)
        out.append(min(t, end))
    return out

def player():
    p = Path(os.environ.get('REACTION_ATLAS_PLAYER', ''))
    if not (p/'godot/project.godot').is_file(): raise SystemExit('Set REACTION_ATLAS_PLAYER to a Workbench player folder (a private copy)')
    return p

def engine():
    return os.environ.get('GODOT_BIN') or str(player()/'Godot_v4.7-stable_win64.exe')

def play(cmd, timeout, **k):
    """Run one player. At most three run at once on this computer, over all atlas tools and their worker processes."""
    if os.name != 'nt': return subprocess.run(cmd, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout, **k)
    import msvcrt, tempfile, time
    while True:
        for n in range(3):
            f = open(Path(tempfile.gettempdir())/f'reaction-atlas-slot{n}.lock', 'a+b'); f.seek(0)
            try: msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
            except OSError: f.close(); continue
            try: return subprocess.run(cmd, capture_output=True, text=True, encoding='utf8', errors='replace', timeout=timeout, **k)
            finally: f.seek(0); msvcrt.locking(f.fileno(), msvcrt.LK_UNLCK, 1); f.close()
        time.sleep(.2)

def lab(grid, ticks, out, workers=2, wave=True, probes=(), timeout=900):
    """Run the native headless World; returns [(accepted tick, uint8[h,w,2])]."""
    out = Path(out); shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True)
    (out/'plane.u16').write_bytes(grid.bytes)
    env = {k: v for k, v in os.environ.items() if not k.startswith('CYBERSAND_')}
    for k in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'):
        d = out/'profile'/k; d.mkdir(parents=True); env[k] = str(d)
    root = player()
    cmd = [str(root/'Godot_v4.7-stable_win64.exe'), '--headless', '--path', str(root/'godot'), '--script', str(HERE/'lab.gd'), '--',
           str(out/'plane.u16'), str(grid.w), str(grid.h), grid.sha, str(out/'frames.bin'), str(workers), '1' if wave else '0',
           ','.join(map(str, ticks)), ';'.join(f'{x},{y}' for x, y in probes) or '-']      # an empty argument would be dropped
    edits = sorted([t, i['x']+x, i['y']+y, w, h, ID[m]] for i in grid.index for t, x, y, w, h, m in getattr(i['p'], 'edits', ()))
    if edits: (out/'edits.json').write_text(json.dumps(edits)); cmd.append(str(out/'edits.json'))
    r = play(cmd, timeout, env=env)
    log = r.stdout+r.stderr; (out/'console.log').write_text(log, encoding='utf8')
    if r.returncode or 'RA DONE' not in log: raise RuntimeError(log[-1500:])
    raw = (out/'frames.bin').read_bytes(); (out/'frames.bin').unlink()
    shutil.rmtree(out/'profile', ignore_errors=True)
    if (out/'frames.bin.energy').exists():
        e = np.fromfile(out/'frames.bin.energy', '<u2').reshape(-1, 4); (out/'frames.bin.energy').unlink()
        ENERGY[grid.sha] = e                            # x, y, material, state_a at the last tick
    frames, o = [], 0
    while o < len(raw):
        t, n = struct.unpack_from('<II', raw, o); o += 8
        frames.append((t, np.frombuffer(zlib.decompress(raw[o:o+n], 47), np.uint8).reshape(grid.h, grid.w, 2))); o += n
    return frames, log

def series(frames, i):
    """Per-material cell counts of one pocket at every captured tick."""
    s = np.s_[i['y']:i['y']+i['h'], i['x']:i['x']+i['w']]
    return [(t, counts(f[s][..., 0])) for t, f in frames]

def image(f, grid, i=None, scale=3, pad=T):
    from PIL import Image
    m = f if i is None else f[max(i['y']-pad, 0):i['y']+i['h']+pad, max(i['x']-pad, 0):i['x']+i['w']+pad]
    rgb = RGB[m[..., 0] if m.ndim == 3 else m]
    return Image.fromarray(rgb).resize((rgb.shape[1]*scale, rgb.shape[0]*scale), 0)

def _camel(s): return re.sub(r'(?<!^)(?=[A-Z])', '-', s).lower()
def pair_rules():
    """Every authored pair rule, read from the native table rather than retyped."""
    t = (REPO/'native/include/cybersand/interaction_rules.hpp').read_text(encoding='utf-8')
    r = re.findall(r'"(int\.pair\.[\w.\-]+)".*?UnorderedRolePreserving,\s*Material::(\w+), Material::(\w+), Material::(\w+), Material::(\w+), (\d+)', t, re.S)
    out = [dict(id=i, s=_camel(a), t=_camel(b), ps=_camel(c), pt=_camel(d), p=int(p)) for i, a, b, c, d, p in r]
    if len(out) != 56 or any(v[k] not in ID for v in out for k in ('s', 't', 'ps', 'pt')): raise SystemExit(f'pair table changed: {len(out)}')
    return out
