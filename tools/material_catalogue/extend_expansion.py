#!/usr/bin/env python3
"""One-time registry transition 198 -> 235 (MATERIAL-EXPANSION-23). Not a runtime loader.

`ROWS` is the single place that lists the additions; every registry that must agree is
written from it. Appended only: no older ID, name or meaning changes. Run once from a tree
whose last material is living-lattice; it refuses to run twice."""
import json, re
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
S, P, A = 'Solid', 'Powder', 'Agent'
Z, VA, VB = 0, 1, 2
# name, C++ name, state, density, rgb, initial a, b, hard surface, visual source, family
ROWS = [
 ('slow-match', 'SlowMatch', S, 500, (196, 170, 120), 0, 0, 1, VB, 'ordinary'),
 ('quick-match', 'QuickMatch', S, 400, (214, 92, 70), 0, 0, 1, VB, 'ordinary'),
 ('swell-board', 'SwellBoard', S, 700, (206, 202, 214), 0, 0, 1, Z, 'ordinary'),
 ('fire-char', 'FireChar', S, 300, (58, 56, 66), 0, 0, 1, VA, 'ordinary'),
 ('peat-block', 'PeatBlock', S, 800, (84, 58, 44), 0, 0, 1, VB, 'ordinary'),
 ('smother-sand', 'SmotherSand', P, 1650, (120, 160, 196), 8, 0, 0, VA, 'ordinary'),
 ('hearthstone', 'Hearthstone', S, 2900, (112, 84, 88), 0, 0, 1, VA, 'ordinary'),
 ('chill-stone', 'ChillStone', S, 2700, (92, 120, 148), 160, 0, 1, VA, 'ordinary'),
 ('fusible-plate', 'FusiblePlate', S, 8200, (172, 178, 160), 0, 0, 1, Z, 'ordinary'),
 ('fusible-beads', 'FusibleBeads', P, 8100, (214, 196, 160), 90, 0, 0, VA, 'ordinary'),
 ('powder-sieve', 'PowderSieve', S, 3000, (150, 136, 100), 0, 0, 1, VB, 'ordinary'),
 ('gas-vent', 'GasVent', S, 1400, (120, 150, 142), 0, 0, 1, VB, 'ordinary'),
 ('glazed-lining', 'GlazedLining', S, 2500, (64, 128, 116), 0, 0, 1, Z, 'ordinary'),
 ('soda-ash', 'SodaAsh', P, 1500, (232, 236, 240), 0, 0, 0, Z, 'ordinary'),
 ('shatter-panel', 'ShatterPanel', S, 2450, (150, 206, 190), 0, 0, 1, VA, 'ordinary'),
 ('cullet', 'Cullet', P, 2300, (170, 222, 208), 0, 0, 0, Z, 'ordinary'),
 ('rich-loam', 'RichLoam', S, 1300, (72, 50, 40), 240, 0, 1, VA, 'biological'),
 ('spent-loam', 'SpentLoam', S, 1200, (160, 138, 112), 0, 0, 1, Z, 'biological'),
 ('thirst-moss', 'ThirstMoss', S, 420, (150, 160, 84), 28, 0, 1, VB, 'biological'),
 ('ember-bloom', 'EmberBloom', S, 620, (150, 60, 62), 0, 0, 1, VB, 'biological'),
 ('rust-lichen', 'RustLichen', S, 560, (126, 188, 176), 64, 0, 1, VA, 'biological'),
 ('silkling', 'Silkling', A, 640, (232, 214, 150), 96, 0, 0, VA, 'biological'),
 ('silk', 'Silk', S, 90, (226, 230, 238), 0, 0, 1, Z, 'biological'),
 ('desalt-reed', 'DesaltReed', S, 600, (96, 176, 128), 0, 0, 1, VA, 'biological'),
 ('delay-cell', 'DelayCell', S, 2400, (112, 96, 160), 0, 0, 1, VA, 'smart'),
 ('pair-cell', 'PairCell', S, 2400, (96, 110, 178), 0, 0, 1, VA, 'smart'),
 ('moist-cell', 'MoistCell', S, 2400, (70, 122, 160), 0, 0, 1, VB, 'smart'),
 ('thermo-cell', 'ThermoCell', S, 2400, (168, 92, 82), 0, 0, 1, VB, 'smart'),
 ('load-cell', 'LoadCell', S, 2400, (158, 142, 88), 0, 0, 1, VB, 'smart'),
 ('glow-plug', 'GlowPlug', S, 3400, (186, 130, 84), 12, 0, 1, VA, 'smart'),
 ('shutter-cell', 'ShutterCell', S, 5200, (96, 116, 128), 0, 1, 1, VB, 'smart'),
 ('shutter-slat', 'ShutterSlat', S, 5200, (146, 162, 170), 0, 48, 1, Z, 'smart'),
 ('auger-head', 'AugerHead', S, 6400, (190, 154, 82), 24, 0, 1, VB, 'smart'),
 ('signal-lamp', 'SignalLamp', S, 2500, (92, 96, 104), 0, 0, 1, VA, 'smart'),
 ('charge-bank', 'ChargeBank', S, 5600, (98, 86, 122), 192, 0, 1, VA, 'smart'),
 ('swell-clay', 'SwellClay', P, 1900, (176, 150, 128), 0, 0, 0, Z, 'ordinary'),
 ('swollen-clay', 'SwollenClay', S, 1700, (128, 104, 92), 0, 255, 1, VB, 'ordinary'),
]
FIRST = 198
STATE = {'Solid': 1, 'Powder': 2, 'Agent': 5}

def sub(path, pairs):
    p = ROOT/path; s = p.read_text(encoding='utf8')
    for a, b in pairs:
        if s.count(a) != 1: raise SystemExit(f'{path}: expected exactly one {a[:70]!r}, found {s.count(a)}')
        s = s.replace(a, b)
    p.write_text(s, encoding='utf8', newline='\n')

def main():
    rows = list(enumerate(ROWS, FIRST)); last = rows[-1][0]; n = last+1
    H = 'native/include/cybersand/material.hpp'
    if 'SlowMatch' in (ROOT/H).read_text(encoding='utf8'): raise SystemExit('already extended')
    kernel = lambda r: 'None' if r[0] == 'glazed-lining' else 'Expansion'
    table = ''.join(f'''    {{"{r[0]}", MaterialState::{r[2]}, {r[3]}, {{{r[4][0]},{r[4][1]},{r[4][2]},255}}, {'true' if r[2] != S else 'false'}, true, true,
     RuleKernel::{kernel(r)}, {r[5]}, {r[6]}, {0 if kernel(r) == 'None' else 1}, DensityMotion::{'Down' if r[2] == P else 'None'}, {'true' if r[2] == P else 'false'}, LateralFlowMode::None, 0}},
''' for _, r in rows)
    sub(H, [('    LivingLattice = 197,\n', '    LivingLattice = 197,\n    // MATERIAL-EXPANSION-23: append-only, compact-state content.\n'+''.join(f'    {r[1]} = {i},\n' for i, r in rows)),
            ('    Megaflora,\n};', '    Megaflora,\n    Expansion,\n};'),
            ('std::array<MaterialDefinition, 198>', f'std::array<MaterialDefinition, {n}>'),
            ('kLastMaterial = Material::LivingLattice;', f'kLastMaterial = Material::{rows[-1][1][1]};')])
    s = (ROOT/H).read_text(encoding='utf8'); i = s.index('}};\n\n[[nodiscard]] constexpr const MaterialDefinition& material_definition')
    (ROOT/H).write_text(s[:i]+table+s[i:], encoding='utf8', newline='\n')
    sub('native/include/cybersand/material_appearance.hpp', [('        VisualStateSource::StateB, // living-lattice structural role\n', '        VisualStateSource::StateB, // living-lattice structural role\n'+''.join(f"        VisualStateSource::{('Zero', 'StateA', 'StateB')[r[8]]}, // {r[0]}\n" for _, r in rows))])
    p = ROOT/'materials/catalogue/catalogue.json'; d = json.loads(p.read_text(encoding='utf8')); m = d['native']; m['identity']['allocated_slots'] = n
    for i, r in rows:
        k = 0 if kernel(r) == 'None' else 34; pw = r[2] == P
        m['materials'].append(dict(id=i, name=r[0], state=STATE[r[2]], density=r[3], rgba=[*r[4], 255], movable=r[2] != S, valid=True, current_rule_available=True, kernel=k, initial_state_a=r[5], initial_state_b=r[6],
            maximum_write_radius=1 if k else 0, density_motion=1 if pw else 0, accepts_density_exchange=pw, lateral_flow=0, viscosity_index=0))
        m['capabilities'][i] = dict(id=i, valid=True, current_rule=True, hard_surface=bool(r[7]), granular_support=pw, free_leveling_liquid=False, pair_participant=False)
        m['appearance'][i]['visual_state_source'] = r[8]
    p.write_text(json.dumps(d, indent=2)+'\n', encoding='utf8', newline='\n')
    up = lambda s: s.replace('-', '_').upper()
    g = 'godot/scripts/cell_world.gd'
    sub(g, [('const LIVING_LATTICE: int = 197\n', 'const LIVING_LATTICE: int = 197\n'+''.join(f'const {up(r[0])}: int = {i}\n' for i, r in rows)+f'const FIRST_EXPANSION_MATERIAL: int = {FIRST}\n'),
            ('const LAST_MATERIAL: int = 197', f'const LAST_MATERIAL: int = {last}'),
            ('\t"living lattice",\n', '\t"living lattice",\n'+''.join(f'\t"{r[0].replace("-", " ")}",\n' for _, r in rows)),
            ('SPIRAL_CORAL, LIVING_LATTICE:', 'SPIRAL_CORAL, LIVING_LATTICE, '+', '.join(up(r[0]) for _, r in rows if r[7])+':')])
    sub('godot/scripts/material_appearance_lut.gd', [('MATERIAL_COUNT: int = 198', f'MATERIAL_COUNT: int = {n}'),
            ('\t0x72EBD1FF, # 197 living-lattice\n', '\t0x72EBD1FF, # 197 living-lattice\n'+''.join('\t0x%02X%02X%02XFF, # %d %s\n' % (*r[4], i, r[0]) for i, r in rows)),
            ('\t0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06,\n]', '\t0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06, 0.06,\n\t# Expansion: quiet bases so live and spent states carry the contrast.\n\t'+' '.join('%.3f,' % (.09 if r[2] == P else .05) for _, r in rows)+'\n]')])
    sub('godot/native_extension/material_lab_inspection.inc', [('"LivingLaboratory", "Megaflora"}', '"LivingLaboratory", "Megaflora", "Expansion"}'), ('RuleKernel::Megaflora) + 1U', 'RuleKernel::Expansion) + 1U')])
    sub('godot/scripts/workbench_paint_editor_shapes.gd', [('MAX_ACCEPTED_NATIVE_MATERIAL_ID: int = 197', f'MAX_ACCEPTED_NATIVE_MATERIAL_ID: int = {last}'), ('enumerates 0..197', f'enumerates 0..{last}')])
    for f in ('material_audition_profile', 'material_gameplay_lab_scenes', 'material_lab_world_panel'):
        q = ROOT/f'godot/scripts/{f}.gd'; t = q.read_text(encoding='utf8'); q.write_text(re.sub(r'(?<![\d.])197(?!\d)', str(last), t), encoding='utf8', newline='\n')
    print('extended to', n)
if __name__ == '__main__': main()
