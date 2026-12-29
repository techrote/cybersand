"""Placed lights and picture settings, in the form a map carries them."""
LIT = dict(relief=1., light=1., shadow=.85, ambient=.42, mirror=.85, foliage=.8, surface=1., bloom=.35, haze=.15, shafts=.8)
def light(kind, x, y, aim=90, **o):
    d = dict(kind=kind, name=kind.capitalize(), on=True, at=[int(x), int(y)], aim=aim, spread=50, reach=360, falloff=.8, soft=.25, strength=1.4, colour='ffd9a0', pattern='none', scale=1, drift=0, length=64, shadows=True, mounted=False); d.update(o)
    return {k: float(v) if isinstance(v, (int, float)) and not isinstance(v, bool) else v for k, v in d.items()}
