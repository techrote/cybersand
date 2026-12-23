"""review.py OUT [off]   every material on a shelf under mixed lamps, photographed in the real Workbench with the relief pass on (Forward+)"""
import sys, bench
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'exemplar_maps'))
import art; from art import *
import finishes
def draw():
    m = Map('review', 'Material review', 1152, 1984); P, D = m.P, m.D; names = [q['name'] for q in MAT[1:] if q['valid']]+[f'{r[3]}@{r[1]}' for r in finishes.ROWS]; info = {q['name']: q for q in MAT}
    for k, n in enumerate(names):
        x, y = (k % 16)*72, (k//16)*108; q = info[n.split('@')[0]]; c = (AM, CY, WH, MG)[(k//3) % 4]
        P.rect(x, y+84, 72, 6, SOOT); D.rect(x, y, 72, 84, MATTE); D.rect(x+5, y+14, 8, 4, c) if q['id'] not in range(77, 81) else None
        lab = str(q['id'])+('.'+str(ID[n] >> 8) if '@' in n else ''); D.text(x+26, y+3, lab, 'aluminium-panel', 1)
        if q['state'] == 'Solid': P.rect(x+18, y+34, 40, 50, n)
        elif q['state'] == 'Powder': P.rect(x+12, y+62, 2, 22, SOOT).rect(x+60, y+62, 2, 22, SOOT); [P.rect(x+14+j, y+84-22+abs(j-23)*3//4, 1, 22-abs(j-23)*3//4, n) for j in range(46)]
        elif q['state'] == 'Liquid': P.rect(x+10, y+50, 3, 34, SOOT).rect(x+60, y+50, 3, 34, SOOT).rect(x+13, y+58, 47, 26, n)
        elif q['state'] == 'Gas': P.rect(x+10, y+22, 3, 62, 'glass').rect(x+60, y+22, 3, 62, 'glass').rect(x+10, y+20, 53, 3, 'glass').rect(x+13, y+23, 47, 40, n)
        else: [P.rect(x+16+j*7, y+80, 2, 2, n) for j in range(6)]
    return m, len(names)
if __name__ == '__main__':
    m, n = draw(); import lab_core; art.latch = lambda m: None; write(m, lab_core.player()/'godot/data/exemplar_maps'); pages = -(-n//48)
    shots = [[c*576, r*324, 576, 324, f'p{r*2+c}'] for r in range(6) for c in range(2) if r*324 < m.h]
    on = {} if 'off' in sys.argv else dict(relief=1, light=1, shadow=1, ambient=.55, mirror=1, foliage=1, surface=1)
    d, e = bench.run(sys.argv[1], 'forward', dict(map='review', pan=[0, 0, 0, 480, 270], shots=shots, cool=.3, warm=1, ticks=6, **on), 'off' if not on else 'on'); print(d.get('failed', 'ok'), repr(d.get('refused')), e)
