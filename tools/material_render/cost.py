"""cost.py OUT   frame cost of the lit picture by view size and multisampling, one run at a time"""
import sys, bench
full = dict(relief=1, light=1, shadow=.8, ambient=.6, mirror=.8, foliage=.8, surface=1)
for view, on in (((480, 270), {}), ((480, 270), full), ((480, 270), dict(full, msaa=2)), ((800, 450), dict(full, msaa=2)), ((1536, 864), {}), ((1536, 864), dict(full, msaa=2))):
    d, e = bench.run(sys.argv[1], 'forward', dict(map='kernel', pan=[0, 1100, max(0, 1536-view[0]), *view], shots=[[100, 1100, *view, 'p']], cool=1, warm=6, **on), f'cost{view[0]}{len(on)}'); print(view, on.get('msaa', 0), 'lit' if on else 'plain', 'frame', d.get('warm', {}).get('frame'), 'gpu', d.get('warm', {}).get('gpu'), 'vram', d.get('vram_mb'), repr(d.get('refused')), d.get('failed', ''), e, flush=True)
