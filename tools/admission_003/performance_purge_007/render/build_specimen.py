#!/usr/bin/env python3
"""Build bounded pure-render specimens from exact recorded production sources."""
import argparse,hashlib,json,subprocess
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--repo',type=Path,required=True);p.add_argument('--destination',type=Path,required=True);a=p.parse_args()
root=a.destination;root.mkdir(parents=True,exist_ok=True)
main='05e8049054bc3b7ef8c87a809ffd1c57fcba972e';base='cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
files=['scripts/material_appearance_lut.gd','scripts/palette_shader_selector.gd','scripts/palette_material_domain_variant.gd','scripts/palette_presentation_cache.gd','shaders/material_palette.gdshader']
records=[]
for name in files:
 data=subprocess.check_output(['git','show',f'{base}:godot/{name}'],cwd=a.repo)
 path=root/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
 records.append(dict(path=name,source=base,sha256=hashlib.sha256(data).hexdigest()))
data=subprocess.check_output(['git','show',f'{main}:godot/shaders/material_palette.gdshader'],cwd=a.repo)
(root/'shaders/accepted_main.gdshader').write_bytes(data)
records.append(dict(path='shaders/accepted_main.gdshader',source=main,sha256=hashlib.sha256(data).hexdigest()))
shader=(root/'shaders/material_palette.gdshader').read_text()
needle='''\tint flair;
\tvec4 colour = material_base_colour(material_id, condition, world_pixel, flair);'''
assert shader.count(needle)==1
start=shader.index(needle);end=shader.index('\n#ifdef CYBER_FULL_HISTORY_TRANSPORT\n// Make side RGB',start)
body_end=shader.rfind('\n}',start,end)
base_shader=shader[:start]+'''\tint flair;
\treturn material_base_colour(material_id, condition, world_pixel, flair);'''+shader[body_end:]
(root/'shaders/base_finish.gdshader').write_text(base_shader)
records.append(dict(path='shaders/base_finish.gdshader',source='experimental base-colour-only material_colour body replacement over B; all procedural material finishes and neighbour relief omitted, water coverage and ambient path retained',sha256=hashlib.sha256(base_shader.encode()).hexdigest()))
script=Path(__file__).with_name('probe_render_ablation.gd').read_bytes();(root/'probe.gd').write_bytes(script)
records.append(dict(path='probe.gd',source='007 observer',sha256=hashlib.sha256(script).hexdigest()))
(root/'project.godot').write_text('''config_version=5
[application]
config/name="CyberSand007 pure-render ablation"
config/features=PackedStringArray("4.7")
[display]
window/size/viewport_width=1920
window/size/viewport_height=1080
window/size/window_width_override=1920
window/size/window_height_override=1080
[rendering]
renderer/rendering_method="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
''')
(root/'SOURCE-IDENTITY.json').write_text(json.dumps(dict(schema='cybersand007-render-specimen-v1',files=records,scope='Pure rendering, fixed RG8 planes, no native work, no performance claim for physical GPU or actual gameplay.'),indent=2)+'\n')
print(root)
