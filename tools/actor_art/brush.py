"""Pixel brush for machine art. A sprite is painted in cells, three texels to a cell, on top of the real collider it belongs to.
It keeps colour, height, polish and glow apart: the engine lights the height, so a rolling crate is lit from above all the way round."""
import numpy as np
from scipy import ndimage as nd
K = 3
def _lab(rgb):
    c = np.asarray(rgb, float); c = np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)
    m = np.cbrt(c @ np.array([[.4122214708, .2119034982, .0883024619], [.5363325363, .6806995451, .2817188376], [.0514459929, .1073969566, .6299787005]]))
    return m @ np.array([[.2104542553, 1.9779984951, .0259040371], [.7936177850, -2.4285922050, .7827717662], [-.0040720468, .4505937099, -.8086757660]])
def _rgb(lab):
    m = (np.asarray(lab) @ np.array([[1, 1, 1], [.3963377774, -.1055613458, -.0894841775], [.2158037573, -.0638541728, -1.2914855480]]))**3
    c = m @ np.array([[4.0767416621, -1.2684380046, -.0041960863], [-3.3077115913, 2.6097574011, -.7034186147], [.2309699292, -.3413193965, 1.7076147010]]); c = np.clip(c, 0, 1)
    return np.where(c <= .0031308, c*12.92, 1.055*c**(1/2.4)-.055)
def hexed(h): h = h.lstrip('#'); return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)])
def ramp(colour, chroma=1., low=.17, high=.93):
    """seven tones of one paint: shadows lean blue, lights lean warm, 3 is the paint itself"""
    L, a, b = _lab(hexed(colour)); out = []
    for t in (0, 1, 2, 3, 4, 5, 6):
        q = L+(t-3)/3*(L-low) if t < 3 else L+(t-3)/3*(high-L); d = (t-3)/3; c = chroma*(1-.35*max(d, 0)-.15*max(-d, 0)); out.append(_rgb([q, a*c+.006*d, b*c+.030*d]))
    return np.array(out)
GUN, IRON, STEEL, RUBBER = ramp('#4a586a'), ramp('#2b3340', low=.10), ramp('#8b9aa8'), ramp('#24272f', low=.08, high=.62)
BRASS, HAZARD, BONE, INK = ramp('#b98a3c'), ramp('#e8b52a'), ramp('#d9d2bf'), ramp('#151a24', low=.07, high=.55)
GLASS, RED, AMBER, CYAN, WHITE, GREEN = ramp('#2f7f96'), ramp('#d8412f'), ramp('#ffb347'), ramp('#58e6ff'), ramp('#eef6ff'), ramp('#5fe08a')
DIGITS = dict(zip('0123456789-ABCDEFGHJKLMNPRSTUVWXYZ', '757 262 717 717 551 747 747 711 757 757 0'.split()+['']*30))
FONT3 = {'0': '75557', '1': '26227', '2': '71747', '3': '71717', '4': '55711', '5': '74717', '6': '74757', '7': '71122', '8': '75757', '9': '75717', '-': '00700', 'A': '25755', 'B': '65656', 'C': '34443', 'E': '74647', 'F': '74644', 'G': '34553', 'H': '55755', 'I': '72227',
         'K': '55655', 'L': '44447', 'M': '57755', 'N': '65555', 'O': '25552', 'P': '65644', 'R': '65655', 'S': '34216', 'T': '72222', 'U': '55557', 'V': '55552', 'W': '55775', 'X': '55255', 'Y': '55222', 'Z': '71247'}
class Sprite:
    def __init__(s, w, h, pad=1.4, cx=0., cy=0.):
        """w x h cells about (cx, cy) in the part's own coordinates, with room round it for an outline and trim"""
        s.W, s.H = 2*int(np.ceil((w/2+pad)*K)), 2*int(np.ceil((h/2+pad)*K)); s.cx, s.cy = cx, cy; s.w, s.h = w, h
        s.X, s.Y = np.meshgrid((np.arange(s.W)+.5-s.W/2)/K+cx, (np.arange(s.H)+.5-s.H/2)/K+cy)
        s.rgb = np.zeros((s.H, s.W, 3)); s.a = np.zeros((s.H, s.W), bool); s.z = np.zeros((s.H, s.W)); s.spec = np.zeros((s.H, s.W)); s.glow = np.zeros((s.H, s.W)); s.lined = True
    # ---- shapes, in cells
    def box(s, x0, y0, x1, y1, r=0.):
        dx, dy = np.maximum(np.maximum(x0+r-s.X, s.X-x1+r), 0), np.maximum(np.maximum(y0+r-s.Y, s.Y-y1+r), 0); return dx*dx+dy*dy <= r*r+1e-9 if r else (s.X > x0) & (s.X < x1) & (s.Y > y0) & (s.Y < y1)
    def ell(s, cx, cy, rx, ry=None): return ((s.X-cx)/rx)**2+((s.Y-cy)/(ry or rx))**2 <= 1
    def ring(s, cx, cy, r, inner): d = np.hypot(s.X-cx, s.Y-cy); return (d <= r) & (d > inner)
    def poly(s, *pts):
        p = np.array(pts, float); q = np.roll(p, -1, 0); k = np.zeros_like(s.a)
        for (x0, y0), (x1, y1) in zip(p, q):
            if y0 != y1: k ^= ((y0 <= s.Y) != (y1 <= s.Y)) & (s.X < x0+(s.Y-y0)*(x1-x0)/(y1-y0))
        return k
    def line(s, x0, y0, x1, y1, t=.34):
        d = np.array([x1-x0, y1-y0], float); n = max(d @ d, 1e-9); u = np.clip(((s.X-x0)*d[0]+(s.Y-y0)*d[1])/n, 0, 1); return np.hypot(s.X-x0-u*d[0], s.Y-y0-u*d[1]) <= t/2+.02
    def spokes(s, cx, cy, r, n, t, turn=0., inner=0.):
        k = np.zeros_like(s.a)
        for i in range(n): a = turn+2*np.pi*i/n; k |= s.line(cx+inner*np.cos(a), cy+inner*np.sin(a), cx+r*np.cos(a), cy+r*np.sin(a), t)
        return k
    # ---- paint
    def put(s, k, tones, tone=3., up=None, bevel=0., spec=.25, glow=0., grain=0., seed=1, only=False):
        """up: absolute height of the face in cells; bevel: how far in from its edge the face rises to it"""
        if only: k = k & s.a
        if not k.any(): return s
        t = np.full(s.a.shape, float(tone))
        if grain: g = np.random.default_rng(seed); t += (g.random((s.H//2+1, s.W//2+1)).repeat(2, 0).repeat(2, 1)[:s.H, :s.W]-.5)*2*grain
        s.rgb[k] = tones[np.clip(np.round(t[k]), 0, 6).astype(int)]
        if up is not None:
            if bevel: d = nd.distance_transform_edt(np.pad(k, 1))[1:-1, 1:-1]/K; low = up-bevel; s.z[k] = (low+bevel*np.clip((d-.17)/bevel, 0, 1))[k]
            else: s.z[k] = up
        s.a |= k; s.spec[k] = spec; s.glow[k] = glow; return s
    def cut(s, k): s.a &= ~k; s.z[k] = 0; return s
    def shade(s, k, by, tint=None):
        """darken or lighten what is already there, by tones"""
        k = k & s.a; s.rgb[k] = np.clip(s.rgb[k]*(1+.17*by), 0, 1); return s
    # ---- fittings
    def seam(s, x0, y0, x1, y1): k = s.line(x0, y0, x1, y1, .3) & s.a; s.rgb[k] *= .52; s.z[k] -= .35; return s
    def bolts(s, *pts, tones=STEEL):
        for x, y in pts: k = s.box(x-.17, y-.17, x+.17, y+.17); s.put(k, tones, 5, up=None, spec=.8, only=True); s.z[k] += .25
        return s
    def grille(s, x0, y0, x1, y1, step=.67, across=False):
        s.put(s.box(x0, y0, x1, y1), INK, 2, up=.2, only=True); n = int(((x1-x0) if across else (y1-y0))/step)
        for i in range(n):
            q = (x0 if across else y0)+(i+.3)*step; k = s.box(q, y0, q+.36, y1) if across else s.box(x0, q, x1, q+.36); s.put(k & s.box(x0, y0, x1, y1), GUN, 4, up=.6, only=True)
        return s
    def stripes(s, k, a=HAZARD, b=INK, pitch=1.4, slant=1.):
        k = k & s.a; q = np.floor((s.X+s.Y*slant)/pitch*2).astype(int) % 2 == 0; z = s.z.copy(); s.put(k & q, a, 4, spec=.2); s.put(k & ~q, b, 2, spec=.2); s.z = z; return s
    def text(s, x, y, t, tones=BONE, tone=5):
        i0, j0 = round((x-s.cx)*K+s.W/2), round((y-s.cy)*K+s.H/2); z = s.z.copy()
        for ch in t:
            for j, row in enumerate(FONT3.get(ch, '00000')):
                for i in range(3):
                    if int(row) >> (2-i) & 1 and 0 <= j0+j < s.H and 0 <= i0+i < s.W and s.a[j0+j, i0+i]: s.rgb[j0+j, i0+i] = tones[tone]
            i0 += 4
        s.z = z; return s
    def lamp(s, x0, y0, x1, y1, tones, glow=.9):
        k = s.box(x0-.33, y0-.33, x1+.33, y1+.33); s.put(k, INK, 2, up=.9, only=False); return s.put(s.box(x0, y0, x1, y1), tones, 5, up=1.1, spec=.6, glow=glow)
    def pane(s, k, tones=GLASS, up=.7, glow=.12):
        """glass: dark at the bottom, one slanting reflection"""
        ys = s.Y[k & (s.a | True)]; lo, hi = ys.min(), ys.max(); s.put(k, tones, 2, up=up, bevel=.3, spec=1., glow=glow); f = (s.Y-lo)/max(hi-lo, .1); s.put(k & (f < .45), tones, 4, spec=1., glow=glow); b = np.mod(s.X-s.Y*.8+40, 3.4)
        return s.put(k & (b < .55) & (f < .85), tones, 6, spec=1., glow=glow)
    def wear(s, seed, much=.35, tones=STEEL):
        """rubbed corners: bare metal on the raised edges, soot low down"""
        r = np.random.default_rng(seed); edge = s.a & ~nd.binary_erosion(s.a, iterations=1); n = r.random(s.a.shape); up = s.z > .55
        s.rgb = np.where((edge & up & (n < much*.55))[..., None], tones[5], s.rgb); g = np.clip((s.Y-(s.cy-s.h*.05))/max(s.h*.55, .1), 0, 1)*.17+(n-.5)*.05; s.rgb *= (1-g*(s.glow < .05))[..., None]; return s
    def done(s, line=INK):
        """dark outline just outside the shape, occlusion where the height steps down, colour bled under the edge for clean filtering"""
        z = nd.gaussian_filter(s.z, .8); drop = np.clip(z-s.z, 0, 1); s.rgb *= (1-.38*np.clip(drop*1.6, 0, 1)*(s.glow < .05))[..., None]
        if s.lined: k = nd.binary_dilation(s.a, np.ones((3, 3), bool)*nd.generate_binary_structure(2, 1)) & ~s.a; s.rgb[k] = line[0]; s.z[k] = -.2; s.spec[k] = 0; s.glow[k] = 0; s.a |= k
        zz = np.where(s.a, s.z, 0); gx, gy = np.gradient(np.pad(zz, 1, mode='edge'), axis=(1, 0)); s.n = np.stack([np.clip(-gx[1:-1, 1:-1]*1.35, -1, 1), np.clip(-gy[1:-1, 1:-1]*1.35, -1, 1)], -1)
        i = nd.distance_transform_edt(~s.a, return_distances=False, return_indices=True); s.rgb = s.rgb[i[0], i[1]]; return s
    def pixels(s):
        a = np.dstack([s.rgb, s.a.astype(float)]); b = np.dstack([s.n*.5+.5, s.spec, s.glow*s.a]); return (np.clip(a, 0, 1)*255+.5).astype(np.uint8), (np.clip(b, 0, 1)*255+.5).astype(np.uint8)
def spun(a, b):
    """the same wheel turning too fast to follow: every ring averaged round the hub"""
    H, W = a.shape[:2]; y, x = np.mgrid[:H, :W]; d = np.hypot(x-(W-1)/2, y-(H-1)/2); A, B = a.astype(float), b.astype(float); n = np.round(d*1.0).astype(int)
    for q in range(n.max()+1):
        k = n == q; w = A[k][:, 3:]/255
        if w.sum() > 0: A[k] = np.r_[(A[k][:, :3]*w).sum(0)/w.sum(), A[k][:, 3].mean()]; B[k] = np.r_[127.5, 127.5, B[k][:, 2:].mean(0)]
    return A.astype(np.uint8), B.astype(np.uint8)
