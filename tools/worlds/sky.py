"""Every solid dark or dusky enough for a sky, painted flat on the far layer: which ones show no pattern over a wide field?"""
from kit import *
SKIP = ('glass', 'neon', 'led', 'signal', 'glow', 'lamp')
def patch(name): return lambda m, x, y: m.F.rect(x-8, y-78, 104, 78, name)
def lum(n): c = RGB[ID[n] & 255]; return float(.3*c[0]+.59*c[1]+.11*c[2])
C = sorted([r['name'] for r in MAT if r and r.get('valid') and not r['movable'] and r['kernel'] in ('None', 'Combustible', 'Megaflora', 'LivingLaboratory') and lum(r['name']) < 125 and not any(k in r['name'] for k in SKIP)], key=lum)
SHEETS = [(f'sky-{chr(97+j)}', f'Sky tones {j+1}', [(n, patch(n), 16+(i % 9)*111, 84+(i//9)*84, 88, 72) for i, n in enumerate(C[j*72:(j+1)*72])]) for j in range((len(C)+71)//72)]
