"""trials.py OUT [--lit] [MODEL ...]     does every machine spawn, answer its pilot, do its signature move, draw and reset?
One Workbench session each, real key presses, no body is ever moved by the script. Writes roster.json and a film strip for each."""
import sys, json, re
from concurrent.futures import ThreadPoolExecutor
from yard import *
import yard as Y
F, ROOF = 400, 334
def course(key, model, wet=False):
    """a run of floor, a low step, a wall to climb, a roof to hook, a soft bank to dig, and for boats a basin"""
    wing = model.startswith('pxf_') and model not in ('pxf_wisp', 'pxf_helix'); W = 2048 if wing else 1024
    m = Map(key, 'Trial bay', W, 512); P, D, B = m.P, m.D, m.B; P.rect(0, F, W, 112, SOOT).rect(0, F, W, 3, PALE).rect(0, 0, 8, 512, SOOT).rect(W-8, 0, 8, 512, SOOT).rect(0, 0, W, 8, SOOT)
    B.rect(0, 0, W, F, MATTE); [B.rect(x, 200, 30, F-240, 'signal-lamp') for x in range(10, W-34, 34)]; B.rect(0, F-26, W, 26, SOOT); [D.rect(x-10, F-94, 20, 3, (AM, CY)[i % 2]).rect(x-12, F-97, 24, 3, 'steel-plate') for i, x in enumerate(range(60, 1000, 120))] if model not in ('swinger', 'winchbug', 'lineshank') else None
    if wet: k = P.a == P.a; k[:F-4] = False; k[F+84:] = False; k[:, :120] = False; k[:, 900:] = False; P.mask(k, 0); P.mask(k & (np.arange(512)[:, None] >= F+16), 'water'); m.actor(model, 330, F+6)
    elif wing: m.actor(model, 90, 170, assist='attitude')     # aircraft arrive flying, with room to stay up
    else:
        if model in ('swinger', 'winchbug', 'lineshank'): P.rect(120, ROOF, 700, 8, MATTE)
        P.rect(720, F-60, 40, 60, SOOT); b = Y.size_of()[model]; m.actor(model, 330, round(F-b[1]-b[3]-1), **(dict(assist='attitude') if model.startswith('pxf_') else {}))
        if model == 'digger': P.rect(360, F-24, 60, 24, 'sand')
    m.view = [90, F-190, 480, 270]; m.lighting = LIT; return m
# keys, ticks, pointer; then what must be seen: rise in cells, dx in cells, charge, rope, grip, speed
S = lambda keys, ticks, **o: dict(keys=keys, ticks=ticks, **o)
HOP, LEAP, SPIN = [S(['Space'], 14), S([], 60)], [S(['Space'], 42), S([], 60)], [S(['D', 'Space'], 95), S(['D', 'Shift'], 20), S([], 60)]
def moves():
    t = {}
    for k in 'runner scout crawler rocker'.split(): t[k] = (S(['D'], 90), HOP, dict(rise=4))
    for k in 'scrabbler dropbot walljumper clamberer claude magpie'.split(): t[k] = (S(['D'], 90), [S(['Space'], 12, point=[20, -30]), S([], 60)], dict(rise=4))
    for k in 'pouncer bonsai inchworm'.split(): t[k] = (S(['D'], 110), [dict(LEAP[0], point=[20, -30]), LEAP[1]], dict(rise=4))
    for k in 'gyrocrate monowheel pendulum gyrosled'.split(): t[k] = (S(['D'], 90), SPIN, dict(rise=6, charge=.6))
    for k in 'swinger winchbug'.split(): t[k] = (S(['D'], 90), [S(['Space'], 10, point=[14, -90]), S(['Z'], 70, point=[14, -90])], dict(rope=1))
    for k in 'skimmer astra luna qwen gemini copter tandem tricopter tiltrotor heavylift needlejet groundeffect rocketblade'.split(): t[k] = (S(['W', 'D'], 90), [S(['W', 'Space'], 70, point=[4, -60])], dict(speed=25))
    for k in '4ly_trainer 4ly_hauler 4ly_drifter 4ly_dart'.split(): t[k] = (S(['W', 'D'], 90), [S(['D'], 60), S([], 50)], dict(speed=20))
    t.update(ripper=(S(['D'], 90), [S(['D', 'Space'], 40)], dict(speed=45)), hammerhead=(S(['D'], 110), [S(['Shift'], 40), S(['D', 'Space'], 30)], dict(dx=6)), digger=(S(['D'], 90, point=[40, 0]), [S(['D', 'Space'], 90, point=[40, 0])], dict(dx=14)), lineshank=(S([], 20), [S(['Space'], 10, point=[14, -80]), S(['D', 'Z'], 80, point=[14, -80])], dict(rope=1)),
        rocketjumper=(S(['D'], 90), [S(['Space'], 8, point=[0, 40]), S([], 70)], dict(rise=8)), springjack=(S(['D'], 110, tap={'Space': [30, 16]}), [S(['Shift'], 50), S(['Space'], 20), S([], 60)], dict(rise=10)), bellows=(S(['D', 'Space'], 110, point=[30, -20]), [S(['Shift'], 60), S(['Space'], 10, point=[14, -40]), S([], 60)], dict(rise=6)), skatesail=(S(['D'], 90), [S(['D', 'Shift'], 60), S(['D', 'Shift', 'Space'], 14), S(['D', 'Shift'], 50)], dict(speed=45, rise=3)), jev=(S(['D'], 90), [S(['Space'], 8, point=[30, -30]), S(['Shift'], 70)], dict(rise=6)),
        stuntbuggy=(S(['W'], 110), [S(['W', 'Space'], 14), S(['W'], 60)], dict(rise=5, speed=50)), trialsbike=(S(['W'], 110), [S(['W', 'Space'], 34), S(['W', 'A'], 60)], dict(rise=6, speed=50)), acrobat=(S(['D'], 60), [S(['D', 'Space'], 12), S(['D'], 14), S(['D', 'Space'], 12), S(['D'], 50)], dict(rise=16, speed=70)), arcadelander=(S(['W'], 40), [S(['W', 'D'], 12), S(['W'], 40), S(['Shift'], 40)], dict(rise=30, speed=50)), jetbarrel=(S(['W'], 40), [S(['W', 'D'], 10), S(['W', 'C'], 40), S(['C'], 60)], dict(rise=25, speed=50)), gyrocube=(S(['D'], 80), [S(['Space'], 60), S([], 20), S(['W', 'Space'], 12), S([], 50)], dict(rise=16)))
    t['gemini'] = (S(['Space', 'Shift'], 60), [S(['Space', 'Shift', 'D'], 40), S(['C', 'Space', 'Shift'], 20), S([], 40)], dict(speed=25)); t['lineshank'] = (S(['Space'], 10, point=[14, -80]), [S(['D', 'Z'], 80, point=[14, -80])], dict(rope=1)); t['pxf_zephyr'] = (S(['A'], 40), [S(['D'], 30), S([], 120)], dict(speed=60, dx=60))
    for k in SETS['fleet'].split(): t[k] = (S(['W', 'D'], 90), [S(['D'], 60)], dict(speed=15))
    for k in (SETS['tanks']+' '+SETS['plant']+' '+SETS['plant2']).split(): t[k] = (S(['D'], 150), [S(['A'], 260), S(['S'], 40)], dict(dx=15))
    for k in (SETS['flyers']+' '+SETS['air']).split(): t[k] = (S(['W'], 90), [S(['W', 'A'], 24), S(['W'], 60)], dict(speed=60, dx=60))
    for k in (SETS['boats']+' '+SETS['hulls']).split(): t[k] = (S(['W'], 200), [S(['W', 'Ctrl'], 60), S(['Space', 'W'], 50)], dict(dx=25))
    for k in 'pxf_wisp pxf_helix'.split(): t[k] = (S(['W'], 60), [S(['W', 'D'], 14), S(['W'], 40), S(['A'], 20)], dict(speed=25))
    return t
def one(a):
    out, k, lit = a; go, sig, want = moves()[k]; boat = k.startswith('pixelboat'); m = course('trial-'+k.replace('_', '-').replace('pixeltank', 'pt').replace('pixelboat', 'pb').replace('virtual', 'v'), k, boat); write(m, lab_core.player()/'godot/data/exemplar_maps'); d = Path(out)/k; big = k.startswith('pixel') or k.startswith('pxf'); view = [160, 90] if big else [96, 54]
    steps = [dict(ticks=60, name='settle'), dict(shot='a_rest', size=view), {**go, 'name': 'go', 'every': max(go['ticks']//3, 1), 'size': view}]+[{**s, 'name': f's{i}', 'every': max(s['ticks']//2, 1), 'size': view} for i, s in enumerate(sig)]+[dict(reset=1), dict(ticks=40, name='after', size=view), dict(shot='z_reset', size=view)]
    s = job(d, dict(map=m.key, steps=steps), lit, 120); film(d, k, '*.png', 6, (320, 180)); line = next((l for l in s.splitlines() if l.startswith('YARD trace')), None); err = [l[:160] for l in s.splitlines() if 'ERROR' in l or 'rror:' in l][:3]; r = dict(model=k, spawns=False, pilots=False, signature=False, resets=False, errors=err)
    if line is None: r['note'] = said(s)[-300:]; return r
    T = json.loads(line[11:]); by = {}; [by.setdefault(t[0], []).append(t[1:]) for t in T]; at = lambda n: np.array([[*v, 0, 0, 0, 0][:10] for v in by.get(n, [])], float); rest, g = at('settle'), at('go'); q = np.concatenate([at(n) for n in by if re.fullmatch(r's\d+', n)] or [g]); allq = np.concatenate([g, q]); z = at('after')
    got = dict(dx=float(np.abs(q[:, 1]-q[0, 1]).max()), rise=float(q[0, 2]-q[:, 2].min()), speed=float(np.hypot(allq[:, 4], allq[:, 5]).max()), charge=float(allq[:, 6].max()), rope=float(allq[:, 8].max()), grip=float(allq[:, 9].max())); moved = float(np.hypot(g[:, 1]-g[0, 1], g[:, 2]-g[0, 2]).max())
    home = rest[0, 1:3] if len(rest) else [0, 0]; back = float(np.hypot(*(z[0, 1:3]-home))) if len(z) else 999
    r.update(spawns=len(rest) > 5 and bool(np.isfinite(rest).all()), pilots=moved > 6, signature=all(got[n] >= v for n, v in want.items()), resets=back < 6 and 'healthy true' in s, moved=round(moved, 1), want=want, got={n: round(v, 2) for n, v in got.items()}, back=round(back, 1)); return r
if __name__ == '__main__':
    art.latch = lambda m: None; lit = '--lit' in sys.argv; a = [v for v in sys.argv[1:] if v != '--lit']; Y.size_of(); pick = a[1:] or list(moves()); rows = []; miss = [k for v in SETS.values() for k in v.split() if k not in moves() and k != 'reference_barrel']; assert not miss, miss
    with ThreadPoolExecutor(3) as ex:
        for r in ex.map(one, [(a[0], k, lit) for k in pick]): rows.append(r); print(r['model'].ljust(34), *('ok ' if r[n] else 'NO ' for n in ('spawns', 'pilots', 'signature', 'resets')), r.get('moved'), r.get('want'), r.get('got'), r.get('back'), ' '.join(r['errors'])[:200], flush=True)
    f = Path(a[0])/'roster.json'; old = {r['model']: r for r in json.loads(f.read_text('utf8'))} if f.is_file() else {}; old.update({r['model']: r for r in rows}); f.write_text(json.dumps(list(old.values()), indent=0), 'utf8')
