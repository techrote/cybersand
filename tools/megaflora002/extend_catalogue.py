#!/usr/bin/env python3
"""Explicit one-time schema-5 allocation; no simulation or runtime loading."""
from pathlib import Path
import json
ROOT = Path(__file__).resolve().parents[2]
NAMES = 'giant-redwood banyan-tree weeping-willow umbrella-acacia fern-bracken bamboo-reed water-lily hanging-epiphyte shelf-fungus puffball-colony spiral-coral living-lattice'.split()
COLORS = [(82,148,104),(109,161,71),(131,190,106),(155,176,77),(72,164,109),(160,187,89),(125,202,156),(81,185,135),(225,161,101),(213,190,222),(235,132,164),(114,235,209)]
HARD = {186,187,188,189,191,194,196,197}
def main():
    path = ROOT/'materials/catalogue/catalogue.json'
    data = json.loads(path.read_text())
    if data['schema_version'] != 4 or len(data['native']['materials']) != 186:
        raise SystemExit('Only the exact schema-4 allocation may be extended once.')
    data['schema_version'] = 5
    native = data['native']; native['identity']['allocated_slots'] = 198
    for i,(name,color) in enumerate(zip(NAMES,COLORS),186):
        native['materials'].append(dict(id=i,name=name,state=1,density=600,rgba=[*color,255],movable=False,valid=True,current_rule_available=True,kernel=33,initial_state_a=224,initial_state_b=0,maximum_write_radius=1,density_motion=0,accepts_density_exchange=False,lateral_flow=0,viscosity_index=0))
        native['capabilities'][i] = dict(id=i,valid=True,current_rule=True,hard_surface=i in HARD,granular_support=False,free_leveling_liquid=False,pair_participant=False)
        native['appearance'][i]['visual_state_source'] = 2
    path.write_text(json.dumps(data,indent=2)+'\n')
    path=ROOT/'tools/material_catalogue/compiler.py'; text=path.read_text().replace('SCHEMA_VERSION = 4','SCHEMA_VERSION = 5').replace('GENERATOR_VERSION = 4','GENERATOR_VERSION = 5')
    text=text.replace('weave-flora lantern-bloom\n','weave-flora lantern-bloom\n'+' '.join(NAMES)+'\n').replace('Schema 4 appends nineteen megaflora IDs to the retained\nschema-3 laboratory catalogue','Schema 5 appends twelve botanical IDs to the retained\nschema-4 megaflora catalogue').replace('Append-only schema-4 registry; the first 167 names preserve schema 3.','Append-only schema-5 registry; the first 186 names preserve schema 4.')
    path.write_text(text)
    path=ROOT/'tools/material_catalogue/native_capabilities.py';path.write_text(path.read_text().replace('GENERATOR_VERSION = 4','GENERATOR_VERSION = 5'))
    path=ROOT/'godot/scripts/cell_world.gd';text=path.read_text().replace('const LAST_MATERIAL: int = 185','const LAST_MATERIAL: int = 197')
    text=text.replace('const LANTERN_BLOOM: int = 185','const LANTERN_BLOOM: int = 185\n'+'\n'.join(f'const {name.replace("-","_").upper()}: int = {i}' for i,name in enumerate(NAMES,186)))
    text=text.replace('\t"lantern bloom",','\t"lantern bloom",\n'+''.join('\t"'+name.replace('-',' ')+'",\n' for name in NAMES).rstrip());path.write_text(text)
    path=ROOT/'godot/scripts/material_appearance_lut.gd';text=path.read_text().replace('MATERIAL_COUNT: int = 186','MATERIAL_COUNT: int = 198')
    text=text.replace('\t0xF5C25DFF, # 185 lantern-bloom','\t0xF5C25DFF, # 185 lantern-bloom\n'+''.join(f'\t0x{r:02X}{g:02X}{b:02X}FF, # {i} {name}\n' for i,(name,(r,g,b)) in enumerate(zip(NAMES,COLORS),186)).rstrip())
    marker='\t'+', '.join(['0.06']*19)+','
    assert marker in text
    text=text.replace(marker,marker+'\n\t'+', '.join(['0.06']*12)+',').replace('range(167, 186)','range(167, 198)').replace('[172, 183, 184, 185]','[172, 183, 184, 185, 196, 197]');path.write_text(text)
    path=ROOT/'native/include/cybersand/material_appearance.hpp';text=path.read_text().replace('        VisualStateSource::StateB, // lantern-bloom structural role','        VisualStateSource::StateB, // lantern-bloom structural role\n'+''.join('        VisualStateSource::StateB, // '+n+' structural role\n' for n in NAMES).rstrip());path.write_text(text)
if __name__ == '__main__': main()
