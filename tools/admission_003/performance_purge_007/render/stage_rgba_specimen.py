#!/usr/bin/env python3
"""Stage exact-source 007 render controls without the full Main dependency graph."""
import argparse,hashlib,json,re,shutil,subprocess
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--repo',type=Path,required=True);p.add_argument('--source',default='HEAD');p.add_argument('--destination',type=Path,required=True);p.add_argument('--native',type=Path);a=p.parse_args()
def git(*args):return subprocess.check_output(['git',*args],cwd=a.repo)
source=git('rev-parse',a.source+'^{commit}').decode().strip();root=a.destination.resolve();root.mkdir(parents=True,exist_ok=True);records=[]
def write(path,data,origin):
 dst=root/path;dst.parent.mkdir(parents=True,exist_ok=True);dst.write_bytes(data);records.append(dict(path=path,source=origin,sha256=hashlib.sha256(data).hexdigest()))
files=['scripts/material_appearance_lut.gd','scripts/palette_shader_selector.gd','scripts/palette_material_domain_variant.gd','scripts/palette_material_domain_certificate.gd','scripts/palette_presentation_cache.gd','scripts/palette_static_region_cache.gd','scripts/vapour_source_certificate.gd','shaders/material_palette.gdshader','tests/hdr_framebuffer_readback.gd','tests/probe_foundation_palette_prepass.gd','tests/probe_foundation_palette_prepass_ldr.gd','tests/probe_foundation_palette_sampling.gd','tests/probe_foundation_viewport_history.gd','tests/probe_foundation_palette_full_history.gd','tests/probe_foundation_palette_crossfade_reference.gd','tests/probe_foundation_palette_crossfade.gd','tests/full_crossfade_reference.gd','tests/probe_palette_rgba_cache_007.gd','tests/test_palette_material_domain.gd','tests/palette_qualification_context.gd','tests/support/ci_execution_policy.gd','tests/support/ci_execution_policy.json']
optional=['scripts/exact_material_upload.gd','scripts/emission_presentation_reuse.gd','shaders/material_emission.gdshader','tests/test_exact_material_upload_006c.gd','tests/probe_graphical_006c_emission_reuse.gd','tests/test_selective_render_union_007.gd']
if b'preload("res://scripts/palette_compact_program.gd")' in git('show',source+':godot/scripts/palette_shader_selector.gd'):
 files.append('scripts/palette_compact_program.gd')
for name in optional:
 if subprocess.run(['git','cat-file','-e',source+':godot/'+name],cwd=a.repo,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode==0:files.append(name)
for name in files:write(name,git('show',source+':godot/'+name),source+':godot/'+name)
perf='tools/admission_003/performance_purge_007/render/probe_rgba_performance.gd';write('probe_performance.gd',git('show',source+':'+perf),source+':'+perf)
p3='fdcf4f6ae761a148efed41cd722ab8d75d6922cd';data=git('show',p3+':godot/shaders/material_palette.gdshader');assert hashlib.sha256(data).hexdigest()=='d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b';write('shaders/p3_reference.gdshader',data,p3)
if a.native:
 name='addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so';pointer=git('show',source+':godot/'+name).decode();match=re.search(r'^oid sha256:([0-9a-f]{64})$',pointer,re.M);assert match,'native input must be the selected source LFS object';data=a.native.read_bytes();assert hashlib.sha256(data).hexdigest()==match[1],'native bytes differ from selected source pointer';write(name,data,source+':godot/'+name)
 for name in ['addons/cybersand_native/cybersand_native.gdextension','addons/cybersand_native/runtime-provenance.json']:write(name,git('show',source+':godot/'+name),source+':godot/'+name)
 write('.godot/extension_list.cfg',b'res://addons/cybersand_native/cybersand_native.gdextension\n','minimal fixture bootstrap; native only')
write('project.godot',b'''config_version=5
[application]
config/name="CyberSand007 exact render specimen"
config/features=PackedStringArray("4.7")
[display]
window/size/viewport_width=1920
window/size/viewport_height=1080
window/size/window_width_override=1920
window/size/window_height_override=1080
[rendering]
renderer/rendering_method="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
''','minimal rendering specimen, not Main or an evaluator')
(root/'SOURCE-IDENTITY.json').write_text(json.dumps(dict(schema='cybersand007-rgba-specimen-v3',source=source,files=records,scope='Exact production renderer and original controls staged without Main; does not replace actual-application or physical-GPU qualification.'),indent=2)+'\n');print(root)
