#!/usr/bin/env python3
"""One-time explicit schema-4 metadata transition. Not a runtime loader."""
import json
import re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
NAMES='broad-oak spire-tree blue-conifer drywood-tree mangrove-tree lattice-tree meadow-grass marsh-reed bramble-shrub climbing-vine carpet-moss giant-kelp floating-fern myco-network tower-fungus fan-coral prism-flora weave-flora lantern-bloom'.split()
COLORS=[(81,153,70),(112,173,103),(63,142,156),(160,134,85),(66,149,94),(102,217,171),(132,187,65),(169,185,93),(111,152,71),(94,176,89),(99,162,71),(50,175,160),(100,192,120),(196,162,217),(211,124,171),(240,143,120),(126,211,243),(102,240,192),(245,194,93)]
def main():
 p=ROOT/'materials/catalogue/catalogue.json';data=json.loads(p.read_text());assert data['schema_version']==3
 data['schema_version']=4;n=data['native'];n['identity']['allocated_slots']=186
 for i,(name,color) in enumerate(zip(NAMES,COLORS),167):
  n['materials'].append(dict(id=i,name=name,state=1,density=600,rgba=[*color,255],movable=False,valid=True,current_rule_available=True,kernel=33,initial_state_a=224,initial_state_b=0,maximum_write_radius=1,density_motion=0,accepts_density_exchange=False,lateral_flow=0,viscosity_index=0))
  n['capabilities'][i]=dict(id=i,valid=True,current_rule=True,hard_surface=i in [167,168,169,170,171,172,175,176,181,182,183,184],granular_support=False,free_leveling_liquid=False,pair_participant=False)
  n['appearance'][i]['visual_state_source']=2
 p.write_text(json.dumps(data,indent=2)+'\n')
 p=ROOT/'tools/material_catalogue/compiler.py';s=p.read_text().replace('SCHEMA_VERSION = 3','SCHEMA_VERSION = 4').replace('GENERATOR_VERSION = 3','GENERATOR_VERSION = 4').replace('crystal-solution wick-fibre reactive-foam edge-weaver memory-mesh nutrient-vein\n','crystal-solution wick-fibre reactive-foam edge-weaver memory-mesh nutrient-vein\n'+' '.join(NAMES)+'\n').replace('"ArtisticMatter", "LivingLaboratory",','"ArtisticMatter", "LivingLaboratory", "Megaflora",');s=s.replace('schema 3 admits','schema 4 admits');p.write_text(s)
 p=ROOT/'tools/material_catalogue/native_capabilities.py';p.write_text(p.read_text().replace('GENERATOR_VERSION = 3','GENERATOR_VERSION = 4'))
 p=ROOT/'godot/scripts/cell_world.gd';s=p.read_text().replace('const LAST_MATERIAL: int = 166','const LAST_MATERIAL: int = 185');constants='\n'.join(f'const {name.replace("-","_").upper()}: int = {i}' for i,name in enumerate(NAMES,167));s=s.replace('const NUTRIENT_VEIN: int = 166','const NUTRIENT_VEIN: int = 166\n'+constants+'\nconst FIRST_MEGAFLORA_MATERIAL: int = 167');s=s.replace('\t"nutrient vein · experimental",','\t"nutrient vein · experimental",\n'+''.join('\t"'+name.replace('-',' ')+'",\n' for name in NAMES).rstrip());p.write_text(s)
 p=ROOT/'godot/scripts/material_appearance_lut.gd';s=p.read_text().replace('MATERIAL_COUNT: int = 167','MATERIAL_COUNT: int = 186');s=s.replace('\t0x459067FF, # 166 nutrient-vein','\t0x459067FF, # 166 nutrient-vein\n'+''.join(f'\t0x{r:02X}{g:02X}{b:02X}FF, # {i} {name}\n' for i,(name,(r,g,b)) in enumerate(zip(NAMES,COLORS),167)).rstrip());s=s.replace('\t0.045, 0.085, 0.055, 0.040, 0.035, 0.060,','\t0.045, 0.085, 0.055, 0.040, 0.035, 0.060,\n\t'+', '.join(['0.06']*19)+',');p.write_text(s)
if __name__=='__main__':main()
