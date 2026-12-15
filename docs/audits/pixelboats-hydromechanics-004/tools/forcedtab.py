import json, sys
print(f"{'run':24} {'P':>4} cyc | buoy: k  q  W/cyc | resist: q W/cyc | total: q W/cyc")
for l in open(sys.argv[1]):
    try: d = json.loads(l)
    except Exception: print(l.strip()[:200]); continue
    A = max(d['A'], 1e-9)
    print(f"{d['label']:24} {d['P']:4} {d['cycles']:3} | {-d['buoy']['in_phase']/A:6.1f} {d['buoy']['quadrature']:7.1f} {d['buoy']['work_per_cycle']:7.0f} | "
          f"{d['resist']['quadrature']:7.1f} {d['resist']['work_per_cycle']:7.0f} | {d['total']['quadrature']:7.1f} {d['total']['work_per_cycle']:7.0f}")
