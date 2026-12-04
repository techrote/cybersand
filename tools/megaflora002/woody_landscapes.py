#!/usr/bin/env python3
"""Retain actual woody landscape captures and their seed-only authored starts."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageDraw
from woody_gallery import BACKGROUND, existing, label, sha

SCENES = {
    'redwood-forest': ('Ancient Redwood Forest', 32768),
    'tree-sanctuary': ('Giant Tree Sanctuary', 32768),
    'temperate-woodland': ('Temperate Woodland', 16384),
    'tropical-megaforest': ('Tropical Megaforest', 16384),
}

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    for name in ('input', 'binary', 'manifest', 'output'):
        ap.add_argument('--' + name, type=Path, required=True)
    ap.add_argument('--provider', type=Path)
    ap.add_argument('--authored-exports', type=Path)
    args = ap.parse_args(); args.output.mkdir(parents=True, exist_ok=True)
    assert bool(args.provider) == bool(args.authored_exports)
    manifest = json.loads(args.manifest.read_text())
    assert sha(args.binary) == manifest['binary_sha256']
    receipt = {'kind': 'actual native World captures; not application screenshots',
        'core_manifest': manifest, 'scenes': {},
        'timing_scope': 'Concurrent capture jobs; cumulative timing is not an active/rest performance acceptance result.'}
    overview = Image.new('RGB', (2048, 1156), BACKGROUND)
    draw = ImageDraw.Draw(overview)
    label(draw, (12, 10), 'Woody landscapes | actual native growth from seed-only authored starts', 24)
    for index, (scene, (title, final_tick)) in enumerate(SCENES.items()):
        source = args.input / scene; out = args.output / scene; out.mkdir(exist_ok=True)
        scene_manifest = json.loads((source/'source-inputs.json').read_text())
        assert scene_manifest['binary_sha256'] == manifest['binary_sha256']
        if args.authored_exports:
            assert sha(args.authored_exports/f'megaflora002-{scene}.rects') == sha(source/'authored.rects')
        rects = (source/'authored.rects').read_text().splitlines()
        width, height, declared_rectangles = map(int, rects[0].split())
        assert declared_rectangles == len(rects)-1
        seeds = []
        for line in rects[1:]:
            x, y, w, h, material = map(int, line.split())
            assert x >= 0 and y >= 0 and w > 0 and h > 0 and x+w <= width and y+h <= height
            if 167 <= material <= 197:
                assert w == h == 1, 'living authored geometry is not seed-only'
                seeds.append({'x': x, 'y': y, 'material': material})
        assert len(rects)-1 <= 32768
        log = source.with_suffix('.log')
        census = [json.loads(line.partition(' ')[2]) for line in log.read_text().splitlines()
                  if line.startswith('MEGAFLORA_GALLERY_CENSUS ')]
        result = [json.loads(line.partition(' ')[2]) for line in log.read_text().splitlines()
                  if line.startswith('MEGAFLORA_GALLERY_RESULT ')]
        assert len(result) == 1 and not result[0]['failed']
        assert census[-1]['tick'] == final_tick and sum(census[0]['species']) == len(seeds)
        assert result[0]['configured_workers'] == 4
        for name, path in (('authored.rects', source/'authored.rects'),
                           ('source-inputs.json', source/'source-inputs.json'), ('native-census.txt', log)):
            (out/name).write_bytes(path.read_bytes())
        record = {'title': title, 'dimensions': [width, height],
            'authored_seed_count': len(seeds), 'authored_seeds': seeds,
            'authored_rectangles_sha256': sha(source/'authored.rects'),
            'authored_rectangle_count': len(rects)-1, 'census': census, 'run': result[0], 'frames': []}
        final = None
        for row in census:
            tick = row['tick']; stem = 'tick-000000' if tick == 0 else f'tick-{tick}'
            path = existing(source, stem); im = Image.open(path).convert('RGB')
            target = out/f'tick-{tick}.png'; im.save(target, optimize=True)
            assert Image.open(target).convert('RGB').tobytes() == im.tobytes()
            record['frames'].append({'tick': tick, 'file': f'{scene}/{target.name}',
                'source_sha256': sha(path), 'png_sha256': sha(target),
                'rgb_sha256': hashlib.sha256(im.tobytes()).hexdigest(), 'transform': 'exact decoded RGB'})
            if tick == final_tick: final = im
        assert final is not None
        x, y = (index % 2)*1024, 52+(index//2)*552
        label(draw, (x+8, y), f'{title} / {final_tick} ticks', 18)
        label(draw, (x+8, y+24), f'{sum(census[-1]["species"]):,} living cells / active {census[-1]["active_blocks"]} / visited {census[-1]["last_tick_visits"]}', 15)
        scale = min(1024/width, 500/height)
        preview = final.resize((round(width*scale), round(height*scale)), Image.Resampling.NEAREST)
        overview.paste(preview, (x+(1024-preview.width)//2, y+50))
        receipt['scenes'][scene] = record
    target = args.output/'woody-landscape-contact.png'; overview.save(target, optimize=True)
    receipt['contact_sheet'] = {'file': target.name, 'sha256': sha(target),
        'transform': 'whole native frames fit into panels by nearest-neighbor reduction; panel scales differ; full-resolution PNGs are retained'}
    if args.provider:
        receipt['authoring_provider'] = {'file': str(args.provider), 'sha256': sha(args.provider),
            'check': 'fresh exported rectangles match all four captured authored starts byte-for-byte'}
    (args.output/'landscape-provenance.json').write_text(json.dumps(receipt, indent=2)+'\n')
    print(json.dumps({'output': str(args.output), 'scenes': len(receipt['scenes'])}))

if __name__ == '__main__': main()
