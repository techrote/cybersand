"""Build the reaction-quality evaluator: saves, launchers, guide data and measured before/after text.
  build_quality.py OUT BEFORE.json AFTER.json      (the two files written by quality.py run ... Fire)"""
import sys, build, grid_fire, grid_quality as q
from atlas import *
FIRE, BOARD, CHAIN, SAND = 'QFire', 'QBoard', 'QChains', 'QSandbox'
def sandbox():
    return Grid('Sandbox', 'RECIPE SANDBOX', 1024, [Exp('S', 'Creative > Reaction recipe > Place, then paint the trigger', 'sandbox', [Pocket('variant', 'EMPTY ROOM', lambda c: c.rect(0, 232, 560, 8, 'red-brick'), (560, 240))], '')], ticks=600)
build.GRIDS.update({FIRE: grid_fire.build, BOARD: q.board, CHAIN: q.chains, SAND: sandbox})
build.LABEL.update({FIRE: 'Quality-1-Fire', BOARD: 'Quality-2-Board', CHAIN: 'Quality-3-Chains', SAND: 'Quality-4-Sandbox'})
build.GATED = (*build.GATED, CHAIN)
SHOW = {'C1A': 1, 'C1B': 2, 'C1C': 0, 'C2': 3, 'C3': 3, 'C4': 2, 'C5': 3}
def survey(i):
    x, y, w, h, m = i['p'].gate; st = i['p'].stages[SHOW.get(i['pocket'], SHOW.get(i['pocket'][:2]))]; (rx, ry, rw, rh), rm, n = st[1], st[2].rstrip('*'), st[3]
    return dict(label=f"{i['pocket']} {i['p'].caption}"[:48], hint=f"Paints {m} into the amber gate, then runs. Watch: {st[0]}."[:160], region=[i['x']+rx, i['y']+ry, rw, rh], material=ID[rm], change=n, gate=[i['x']+x, i['y']+y, w, h], ink=ID[m])
build.survey = survey
# what to watch, why it happens, what to try
FIRE_NOTES = {
 'Q01': ('The front walks along the beam and leaves ash. Compare the smoke and wall pockets, where nothing lights.', 'Contact lights a cell once. While it burns it offers fire to its neighbours, so the fire no longer depends on loose flames.', 'Paint fire anywhere on wood in E, F or G.'),
 'Q02': ('A short touch is enough; more fire only starts it sooner.', 'Once wood has caught it carries itself. Red-brick 43 never does.', 'Erase the flames early with Eraser and see if it had caught.'),
 'Q03': ('A gap of 8 or a brick held every time. A gap of 4 was crossed in some runs, 1 and 2 in all of them.', 'Fire crosses a gap only when a loose flame drifts over and settles.', 'Leave 8 empty cells, or 2 of red-brick 43, as a firebreak.'),
 'Q04': ('In A the front dies at the wet wood. In B to D press P, wait for the beam to burn, pause, and paint water 3 or brine 24 over it.', 'Water leaves the wood damp a few cells deep. Damp wood refuses fire until enough offers have dried it. Wood that had burned a while stays as charred-timber 90.', 'Relight a doused beam: it takes longer.'),
 'Q05': ('Cardboard and thatch race, oak-log and tar take their time, cork and charred-timber creep and may stop. Magnesium and phosphor flash.', 'Each fuel has its own catch chance, burn time, flame and ash.', 'Use charred-timber or moss-wall as a poor fuse and thatch as a quick one.'),
 'Q06': ('Everything burnable on lava 8 now burns away.', 'Lava used to restart the burn on every touch, so fuel glowed for ever.', 'Set a wooden prop in lava as a slow release.'),
 'Q07': ('Coal creeps from one end to the other and turns to dust. The two huts burn at different speeds.', 'Embers light touching coal slowly.', 'A coal trough is a slow fuse.')}
BOARD_NOTES = {
 'B1': ('Left carries, middle stops at the gap, right stops at the wet wood.', 'Fire spreads by touch; damp wood refuses it.'), 'B2': ('Same flame, three speeds.', 'Fuel sets the pace, not the size of the flame.'),
 'B3': ('A slow ember front, stopped by a wet seam.', 'Burning coal lights touching coal about once a second.'), 'B4': ('The plate goes and the sand drops. Lava does nothing to thermite. A wall stops it.', 'Flames linger on what feeds them. Lava 8 still does not light thermite-brick 116.'),
 'B5': ('The dam slumps and lets go. The flat bed only grows a skin of paste 20.', 'Softened clay runs off a wall but lies on a floor and seals it.'), 'B6': ('It sets at about 15 seconds, skin first. Over lava it never sets.', 'Melt cools from its surfaces. Lava heats through about 22 cells of melt.'),
 'B7': ('Steam at 16 cells, nothing at 48.', 'A spark loses a little charge per cell of metal 28; about 30 cells is the useful limit.'), 'B8': ('Foam leaves at 2 seconds, smoke at about 16. The vine grows both times.', 'A blocked vine sleeps with its energy. An inhibitor holds it until you erase it.'),
 'B9': ('A solid scar closes the narrow cracks only.', 'Gel can bridge 5 cells and needs feed to do it.'), 'B10': ('The branchite at the far end of the long vein keeps growing.', 'A packet loses about one unit in four cells.'),
 'B11': ('The block drinks the spill to its far side and then hardens.', 'One aerogel cell holds one oil cell. Too much oil is left over.'), 'B12': ('It eats a hole of about 55 cells from 3 and dies.', 'Every bite costs energy and goo makes none.')}
CHAIN_NOTES = {
 'C1': ('The beam burns towards the powder. In A the phosphor plug above it burns out, water falls and the powder survives.', 'In B the plug is cardboard. It holds back water, so it is wet and will not burn, and the store is lost. In C the tank is dry.', 'Any store you want the player to save, or lose.'),
 'C2': ('Water eats through the clay wall, falls on sodium 25, and that fire climbs a magnesium strip and opens the brine tank.', 'C has a red-brick wall. B uses rammed-earth 109, which lets go later.', 'A lock that opens some seconds after the water arrives.'),
 'C3': ('The spark runs down the wire, sets off the powder, the plug goes, sand fills the pit and the creeper walks over it.', 'In C the wire has a 2 cell cut: the creeper stops at the edge and waits.', 'Cross a pit on a signal. Fill it by hand in C and the creeper goes on.'),
 'C4': ('The coal burns along the trough, takes out the plug at its far end, and the falling brine wakes a dry kelp.', 'C has a wet seam in the coal: the ember stops there. B has half the coal and about half the wait.', 'A clock you can read. Its length is the delay.'),
 'C5': ('The charged plate boils water. Steam goes over the wall, rains into the cup and wakes a dry kelp.', 'In C the port is closed: steam falls back and the kelp waits for ever.', 'Move water over a wall with one spark.')}
SAND_NOTE = 'Pause. Open Creative in the paint tools and pick a Reaction recipe, or search the actions for "Reaction recipes". Click to place it. The status line says which trigger to paint. Ctrl+Z takes it away again. Point at a material in the picker for Try, Watch and Limit.'
CMD = build.CMD
def main(out, before, after):
    out = Path(out); before, after = (json.loads(Path(p).read_text()) for p in (before, after))
    for d in ('Saves', 'Data', 'Captures'): (out/d).mkdir(parents=True, exist_ok=True)
    shutil.copy(HERE/'open.gd', out/'Data/open.gd')
    def fuel(p):
        r = p[0]; return f"{r['lost']} of {r['fuel']} cells gone"+(f", still burning at tick 2400" if r['burning'] else f", out by tick {r['out']}" if r['lit'] else ', never lit')
    for name, notes_ in ((FIRE, FIRE_NOTES), (BOARD, BOARD_NOTES), (CHAIN, CHAIN_NOTES), (SAND, {'S': SAND_NOTE})):
        g = build.GRIDS[name](); pk = []
        for i in g.index:
            n = notes_[i['exp'].key]; k = i['pocket']; t = ['Watch: '+n[0]]
            if name == FIRE: t += [f"Hold21: {fuel(before[k])}", f"Now: {fuel(after[k])}", 'Why: '+n[1], 'Try: '+n[2]]
            elif name == SAND: t = [n]
            elif name == BOARD: t += ['Why: '+n[1], {'A': 'This one works.', 'B': 'This is the limit.', 'C': 'This one does not work, and should not.'}[k[-1]]]
            else: t = [{'A': 'Clean start.', 'B': 'Another arrangement.', 'C': 'Interrupted.'}[k[-1]]+f" You add {i['p'].gate[4]}: press Paint + run."]+t+['Why it stops or changes: '+n[1], 'Stages: '+', '.join(s[0] for s in i['p'].stages), 'Use it for: '+n[2]]
            pk.append(dict(pocket=k, caption=i['p'].caption, title=f"{k}  {i['exp'].title}", text='\n'.join(t), frame=[i['x']-T, i['y']-T-12, i['w']+2*T, i['h']+2*T+12]))
        (out/f'Data/{build.LABEL[name]}.guide.json').write_text(json.dumps(dict(width=g.w, height=g.h, surveys=name == CHAIN, pockets=pk)), encoding='utf8')
        print(build.save(name, out))
    rev = subprocess.run(['git', 'rev-parse', 'HEAD'], capture_output=True, text=True, cwd=REPO).stdout.strip()
    for file, label, root, r in (('1 Fire', 'Quality-1-Fire', 'player', rev), ('1 Fire - before (Hold21)', 'Quality-1-Fire', r'..\ReactionAtlas22\player', build.REV), ('2 Reaction board', 'Quality-2-Board', 'player', rev),
                                 ('2 Reaction board - before (Hold21)', 'Quality-2-Board', r'..\ReactionAtlas22\player', build.REV), ('3 Chains', 'Quality-3-Chains', 'player', rev), ('4 Recipe sandbox', 'Quality-4-Sandbox', 'player', rev)):
        c = CMD.replace('@LABEL@', label).replace('@REV@', r).replace('%~dp0player', '%~dp0'+root).replace('The player folder must sit beside this file.', 'The player folder was not found: '+root)
        if root != 'player': c = c.replace('%~dp0Profile', '%~dp0Profile-before')
        (out/f'{file}.cmd').write_bytes(c.replace('\n', '\r\n').encode())
if __name__ == '__main__': main(*sys.argv[1:4])
