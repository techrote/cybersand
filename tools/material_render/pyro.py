"""pyro.py OUT   every set-piece going off at once under the relief pass, at several ticks"""
import sys, bench
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'exemplar_maps'))
import art; from props import *
import lab_core
def draw():
    m = Map('pyro', 'Set-piece yard', 1024, 576); P, D, B = m.P, m.D, m.B; B.rect(0, 0, 1024, 576, MATTE); [B.rect(x, 0, 14, 576, KILN) for x in range(0, 1024, 90)]
    for y in (190, 380, 560): slab(P, 0, y, 1024, 12)
    go = lambda x, y: P.rect(x, y, 1, 1, 'spark').rect(x-1, y-1, 1, 3, 'wall').rect(x, y-1, 1, 1, 'wall').rect(x, y+1, 1, 1, 'wall')
    chase(P, [40, 100, 160, 220, 280], 30); go(39, 30); chase(P, [360, 420, 480, 540], 30, 'oil', 15, 9); go(359, 30)
    c, t = hopper(P, 600, 30, 70, 34, 'lava'); wire(P, (590, t), (c, t)); go(589, t); c, t = dump(P, 720, 30, 70, 34, 'sodium'); wire(P, (710, t), (c, t)); go(709, t); P.rect(700, 170, 4, 20, SOOT).rect(806, 170, 4, 20, SOOT).rect(704, 172, 102, 18, 'water')
    cage(P, 860, 90, 60, 70); wire(P, (852, 100), (855, 100)); P.rect(856, 100, 1, 1, 'glow-plug'); go(851, 100)
    for k, (x, ms) in enumerate(((60, (CY, MG, AM)), (200, (CY, CY, MG, MG)))): rockets(P, x, 340, ms); wire(P, (x-10, 340), (x-1, 340)); go(x-11, 340)
    curtain(P, 330, 210, 160); wire(P, (320, 210), (328, 210)); go(319, 210); curtain(P, 400, 210, 160, 'thermite-brick', 6); wire(P, (390, 210), (398, 210)); go(389, 210)
    c, t = dump(P, 480, 214, 90, 30, 'toxic-sludge'); wire(P, (468, t), (c, t)); go(467, t); c, t = hopper(P, 620, 214, 90, 30, 'acid'); wire(P, (610, t), (c, t)); go(609, t); P.rect(640, 340, 60, 40, 'metal')
    P.rect(770, 230, 10, 150, 'ice').rect(790, 372, 60, 8, 'lava').rect(788, 360, 2, 20, SOOT).rect(850, 360, 2, 20, SOOT); c, t = hopper(P, 790, 214, 60, 24, 'water'); wire(P, (780, t), (c, t)); go(779, t)
    P.rect(900, 300, 90, 80, 'thatch').rect(890, 372, 10, 8, 'fire'); crystals(D, 60, 560, 7, 90, 1); crystals(D, 180, 560, 6, 70, 2, URAN, 'led-white'); reactor(D, 320, 470, 54); mech(D, 480, 560, 90); drill(D, 580, 560, 130); crane(D, 700, 560, 120, 90); turbine(D, 830, 560, 90, 70); gear(D, 960, 500, 40); [floodlamp(D, x, 400, drop=8) for x in range(60, 1000, 130)]
    return m
if __name__ == '__main__':
    art.latch = lambda m: None; write(draw(), lab_core.player()/'godot/data/exemplar_maps'); on = dict(relief=1, light=1, shadow=1, ambient=.55, mirror=1, foliage=1); im = []
    for t in (90, 170, 300): d, e = bench.run(sys.argv[1], 'forward', dict(map='pyro', pan=[0, 0, 0, 480, 270], shots=[[0, 0, 1024, 576, 'all']], cool=.2, warm=.3, ticks=t, **on), t); print(t, d.get('failed', 'ok')[-300:], e, d.get('healthy'))
