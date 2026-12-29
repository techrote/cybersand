"""package.py OUTPUT GODOT_FOLDER [--shots CHECKS_FOLDER] [--zip].

Use the Salt Choir staging and two-process save. Optionally collect only
the named Vulkan captures from check.py CHECKS_FOLDER/JOB JOB.
"""
import argparse
import json
from pathlib import Path
import shutil
import sys
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'salt_choir'))
import package as ship_package

SHOTS = {
    '01 Hull': 'views/wide views/headworks views/concourse views/greenhouse views/machine',
    '02 Starter': 'start/opening start/contact panorama/closed start/wash start/flume start/pour',
    '03 Return': 'panorama/loaded start/result panorama/empty start/mould start/kelp',
    '04 Cut': 'panorama/bypass cut/drain cut/sump',
    '05 Gallery': 'panorama/gallery west/dropped panorama/clean west/acid west/ash',
    '06 Etch': 'panorama/etch west/assay',
    '07 Terraces': 'grow/terraces grow/cascade grow/pond',
    '08 Press': 'start/press0 start/press1 start/press2 grow/press',
    '09 Switch': 'views/loom k2/dry k2/right sever/left',
    '10 Well': 'east/before east/beam',
    '11 Recovery': 'east/intake east/melt east/flood east/steam east/basket',
    '12 Still': 'east/still east/smoke east/quenched',
    '13 Reopened': 'edit/patch',
}


def gallery(src, dest):
    from PIL import Image
    dest.mkdir()
    for group, names in SHOTS.items():
        for i, name in enumerate(names.split(), 1):
            job, shot = name.split('/')
            folder = src/job/('read' if job == 'edit' else 'run')
            shutil.copyfile(folder/(shot+'.png'), dest/f'{group} {i} {shot}.png')
    # The full ship exceeds the single-view light budget. Abut the eight
    # unscaled paused views. Lighting and parallax are local to each camera.
    for i in range(8):
        with Image.open(src/'panorama/run'/f'tile{i}.png') as tile:
            if i == 0:
                w, h = tile.size
                hull = Image.new('RGB', (4*w, 2*h))
            assert tile.size == (w, h)
            hull.paste(tile, (w*(i % 4), h*(i // 4)))
    hull.save(dest/'00 Overview.png')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('godot', type=Path)
    parser.add_argument('--shots', type=Path)
    parser.add_argument('--zip', action='store_true')
    args = parser.parse_args()
    ship_package.STARTS = {'livingmachine': 'Living-Machine'}
    ship_package.TITLES = {'1 The Living Machine': 'livingmachine', '2 Workbench': None}
    ship_package.NAME = 'SaltChoir-LivingMachine'
    ship_package.GUIDE = 'docs/operations/living-machine.md'
    ship_package.EXTRA = (
        'tools/living_machine', 'tools/matterworks', 'tools/reaction_atlas/grid_mech.py',
        'docs/operations/salt-choir.md', 'docs/operations/matterworks.md',
        'docs/operations/materials-reactions-light.md', 'docs/operations/reaction-atlas.md',
        'docs/operations/reaction-quality.md', 'tools/reaction_atlas/quality/LEDGER.md',
        'tools/reaction_atlas/index/INDEX.md', 'tools/reaction_atlas/grid_full.py',
        'tools/worlds/reaction_light.py',
    )
    # Bind the guide and gallery along with the rest of the staged files.
    sys.argv = [sys.argv[0], str(args.output), str(args.godot)]
    ship_package.main()
    base = args.output/'Evaluator'
    binding = base/'binding.json'
    manifest = json.loads(binding.read_text('utf8'))
    guide = base/'START HERE.md'
    text = guide.read_text('utf8').replace('](../../tools/', '](player/tools/')
    if args.shots:
        gallery(args.shots, base/'Views')
        text += '\n**Views** holds the raw comparisons. The lit overview joins eight paused views. The single wide shot uses the normal whole-ship view.\n'
    guide.write_text(text, 'utf8', newline='\n')
    files = manifest['files']
    for p in [guide, *sorted((base/'Views').glob('*.png'))]:
        files[p.relative_to(base).as_posix()] = ship_package.sha(p)
    binding.write_text(json.dumps(manifest, indent=1)+'\n', 'utf8', newline='\n')
    if args.zip:
        name = ship_package.NAME
        path = args.output/f"{name}-{manifest['source'][:10]}.zip"
        with zipfile.ZipFile(path, 'x', zipfile.ZIP_DEFLATED, compresslevel=5) as archive:
            for n in [*files, 'binding.json']:
                archive.write(base/n, name+'/'+n)
        path.with_suffix('.zip.sha256').write_text(ship_package.sha(path)+'  '+path.name+'\n', 'ascii')
        print(path, path.stat().st_size)


if __name__ == '__main__':
    main()
