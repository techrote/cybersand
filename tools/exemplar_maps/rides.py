"""rides.py OUT [models]   what can each machine do? The same yard, real key presses: top speed, climb by steps, gap, lift."""
import sys, re, importlib
from concurrent.futures import ThreadPoolExecutor
from art import *
import maps, lab_core, art
PICK = 'acrobat arcadelander jetbarrel stuntbuggy trialsbike gyrocrate gyrosled monowheel springjack rocketjumper rocketblade hammerhead skimmer groundeffect needlejet tricopter tandem dropbot copter 4ly_dart 4ly_drifter pxf_wisp pouncer walljumper'.split()
def yard():
    m = Map('ridetest', 'Ride test', 2048, 512); P = m.P; P.rect(0, 400, 2048, 112, SOOT).rect(0, 0, 8, 512, SOOT).rect(2040, 0, 8, 512, SOOT).rect(0, 0, 2048, 8, SOOT); y = 400
    for k, h in enumerate((3, 5, 8, 12, 17, 23, 30)): y -= h; P.rect(1000+k*90, y, 1040-k*90, 400-y, SOOT)
    m.actor('acrobat', 120, 380); m.view = [100, 200, 480, 270]; return m
if __name__ == '__main__':
    art.latch = lambda m: None; write(yard(), lab_core.player()/'godot/data/exemplar_maps'); out = Path(sys.argv[1]); pick = sys.argv[2].split(',') if len(sys.argv) > 2 else PICK
    tries = dict(roll=[dict(keys=['D'], until='x>1900', max=900, unstick=True)], drive=[dict(keys=['W', 'D'], until='x>1900', max=900, unstick=True)], lift=[dict(keys=['W'], max=240)], hop=[dict(keys=['Space'], max=40), dict(keys=[], max=90), dict(keys=['Shift'], max=30), dict(keys=[], max=90)])
    def go(a):
        r, t = a
        try: s = maps.session(out/f'{r}-{t}', dict(map='ridetest', ride=r, spawn=[120, 380], say=6, drive=tries[t]), timeout=60)
        except Exception as x: return r, t, 'TIMED OUT'
        v = [(int(a), float(b), float(c)) for a, b, c in re.findall(r'MAP t (\d+) pos \((-?[\d.]+), (-?[\d.]+)\)', s)]
        if len(v) < 5: return r, t, 'NO DATA '+maps.said(s)[-300:]
        sp = max((b[1]-a_[1])/(b[0]-a_[0])*60 for a_, b in zip(v, v[5:])); rest = max(q[2] for q in v[:12]); return r, t, f'far {max(q[1] for q in v):.0f} top speed {sp:.0f}/s rose {rest-min(q[2] for q in v):.0f} end ({v[-1][1]:.0f},{v[-1][2]:.0f}) t {v[-1][0]}'
    with ThreadPoolExecutor(3) as ex:
        for r, t, w in ex.map(go, [(r, t) for r in pick for t in tries]): print(f'{r:13s} {t:6s} {w}', flush=True)
