"""Copy the look surface functions from the palette shader into the relief compute shader.   --check fails if they differ."""
import sys
from pathlib import Path
R = Path(__file__).resolve().parents[2]/'godot/shaders'; src = (R/'material_palette.gdshader').read_text('utf8'); path = R/'material_relief.compute.txt'; text = path.read_text('utf8')
def fn(name): i = src.index(f'float {name}('); return src[i:src.index('\n}\n', i)+3]
want = ''.join(fn(n) for n in ('cheap_hash', 'triangle_wave', 'value_noise', 'fbm3'))+src[src.index('float look_surface(int pattern'):src.index('vec4 look_colour(')]
a = text.index('// BEGIN SURFACE\n')+len('// BEGIN SURFACE\n'); b = text.index('// END SURFACE'); same = text[a:b] == want
if '--check' in sys.argv: print('surface current' if same else 'surface STALE'); sys.exit(0 if same else 1)
path.write_text(text[:a]+want+text[b:], 'utf8', newline='\n'); print('synced')
