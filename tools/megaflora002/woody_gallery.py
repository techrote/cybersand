#!/usr/bin/env python3
"""Assemble actual native woody captures without synthesizing vegetation pixels."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

BASELINE = '19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d'
SPECIES = {
    167: ('Broad Oak', 'broad-oak'), 168: ('Spire Tree', 'spire-tree'),
    169: ('Blue Conifer', 'blue-conifer'), 170: ('Drywood Tree', 'drywood-tree'),
    171: ('Mangrove Tree', 'mangrove-tree'), 172: ('Lattice Tree', 'lattice-tree'),
    186: ('Giant Redwood', 'giant-redwood'), 187: ('Banyan Tree', 'banyan-tree'),
    188: ('Weeping Willow', 'weeping-willow'), 189: ('Umbrella Acacia', 'umbrella-acacia'),
}
BACKGROUND = (16, 20, 27)

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def label(draw, at, text, size=15):
    path = Path('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
    font = ImageFont.truetype(str(path), size) if path.exists() else ImageFont.load_default()
    draw.text(at, text, font=font, fill=(230, 236, 238))

def existing(folder, stem):
    for suffix in ('.ppm', '.png'):
        path = folder / (stem + suffix)
        if path.exists(): return path
    raise FileNotFoundError(folder / stem)

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    for name in ('baseline', 'suite', 'specimens', 'giants', 'probe', 'probe-manifest',
                 'suite-binary', 'suite-manifest', 'output'):
        ap.add_argument('--' + name, type=Path, required=True)
    ap.add_argument('--ticks', type=int, default=32768)
    ap.add_argument('--suite-ticks', type=int, default=4096)
    ap.add_argument('--older', type=Path)
    ap.add_argument('--variation-root', type=Path)
    ap.add_argument('--variation-ticks', type=int, default=16384)
    ap.add_argument('--development-root', type=Path)
    args = ap.parse_args(); args.output.mkdir(parents=True, exist_ok=True)
    pm = json.loads(args.probe_manifest.read_text()); sm = json.loads(args.suite_manifest.read_text())
    for binary, manifest in ((args.probe, pm), (args.suite_binary, sm)):
        if sha(binary) != manifest['binary_sha256']:
            raise SystemExit(f'binary does not match source manifest: {binary}')
    if pm['input_key'] != sm['input_key']: raise SystemExit('native core input keys differ')
    receipt = {'kind':'actual native World captures; not application screenshots',
        'predecessor_commit':BASELINE, 'candidate_input_key':pm['input_key'],
        'probe_manifest':pm, 'suite_manifest':sm, 'captures':[], 'figures':[]}
    receipt['timing_scope']='Capture jobs may run concurrently. Cumulative timings are not active/rest acceptance benchmarks.'
    for folder,title in ((args.suite,'qualification'),(args.specimens,'established'),(args.giants,'new-families')):
        logfile=folder.with_suffix('.log')
        if not logfile.exists(): continue
        (args.output/('woody-'+title+'.txt')).write_bytes(logfile.read_bytes())
        if title!='qualification':
            rows=[]
            for line in logfile.read_text().splitlines():
                if line.startswith('MEGAFLORA002_WOODY '):
                    row=json.loads(line.partition(' ')[2])
                    if row['tick']==args.ticks: rows.append(row)
            receipt.setdefault('final_native_census',[]).extend(rows)
    def retain(folder, stem, output, tick, authority):
        source=existing(folder,stem); im=Image.open(source).convert('RGB')
        out=args.output/(output+'.png'); im.save(out,optimize=True)
        assert Image.open(out).convert('RGB').tobytes()==im.tobytes()
        receipt['captures'].append({'source':str(source),'source_sha256':sha(source),
            'output':out.name,'png_sha256':sha(out),'rgb_sha256':hashlib.sha256(im.tobytes()).hexdigest(),
            'dimensions':list(im.size),'tick':tick,'implementation':authority,
            'transform':'decoded RGB pixels preserved exactly'})
        return im
    comparison=Image.new('RGB',(1536,1696),BACKGROUND); draw=ImageDraw.Draw(comparison)
    label(draw,(12,12),f'Woody development | same authored conditions | equal {args.suite_ticks}-tick windows',20)
    for i,material in enumerate(range(167,173)):
        name,slug=SPECIES[material]; x,y=i%3*512,52+i//3*816
        label(draw,(x+8,y),name,17)
        for side,folder,stem,title,authority in (
            (0,args.baseline,slug+'-mature','MEGAFLORA-001',BASELINE),
            (1,args.suite,slug+'-growth-window','MEGAFLORA-002',pm['input_key'])):
            im=retain(folder,stem,f'{slug}-{"predecessor" if side==0 else "successor"}-{args.suite_ticks}',
                      args.suite_ticks,authority)
            assert im.size==(256,768)
            label(draw,(x+side*256+8,y+24),f'{title} / {args.suite_ticks} ticks',12)
            comparison.paste(im,(x+side*256,y+46))
    comparison.save(args.output/'woody-predecessor-comparison.png',optimize=True)
    receipt['figures'].append({'image':'woody-predecessor-comparison.png',
        'conditions':'same original 256x768 authored fixture, seed 128,640, finite soil, one worker, equal growth ticks',
        'transform':'full native frames with labels; no resizing'})
    damage=Image.new('RGB',(768,806),BACKGROUND); dd=ImageDraw.Draw(damage)
    for i,(stem,title,tick) in enumerate((
        ('broad-oak-mature-hazard-base','Actually resting control',None),
        ('broad-oak-crown-fire-tick1024','4 Fire parcels / +1024 ticks',1024),
        ('broad-oak-acid-spill-tick1024','48 Acid parcels / +1024 ticks',1024))):
        im=retain(args.suite,stem,stem,tick,pm['input_key'])
        label(dd,(i*256+6,10),title,13); damage.paste(im,(i*256,36))
    damage.save(args.output/'woody-hazard-comparison.png',optimize=True)
    receipt['figures'].append({'image':'woody-hazard-comparison.png',
        'scope':'same mature native state restored into finite fire/acid arms; unprotected fire mortality retained'})
    for stem in ('broad-oak-severed','broad-oak-regrowth',
                 'broad-oak-isolated-reserve-control-tick1024','broad-oak-isolated-reserve-fire-tick1024'):
        retain(args.suite,stem,stem,None,pm['input_key'])
    for materials,folder,extent,output,title in (
        (range(167,173),args.specimens,(256,768),'woody-established-atlas.png','Established woody families'),
        (range(186,190),args.giants,(512,1024),'woody-new-family-atlas.png','New woody families')):
        atlas=Image.new('RGB',(len(materials)*extent[0],extent[1]+72),BACKGROUND)
        draw=ImageDraw.Draw(atlas)
        label(draw,(12,10),f'{title} | finite native development window / {args.ticks} ticks',20)
        for i,material in enumerate(materials):
            name,slug=SPECIES[material]
            im=retain(folder,f'{material}-tick{args.ticks}',f'{slug}-native-{args.ticks}',args.ticks,pm['input_key'])
            assert im.size==extent
            label(draw,(i*extent[0]+8,45),name,16)
            atlas.paste(im,(i*extent[0],70))
        atlas.save(args.output/output,optimize=True)
    roots=Image.new('RGB',(1536,274),BACKGROUND); draw=ImageDraw.Draw(roots)
    for i,material in enumerate((186,187,188)):
        name,slug=SPECIES[material]
        im=Image.open(args.output/f'{slug}-native-{args.ticks}.png').convert('RGB')
        label(draw,(i*512+8,9),name+' / actual roots and collar',15)
        roots.paste(im.crop((0,784,512,1024)),(i*512,34))
    roots.save(args.output/'woody-root-cross-sections.png',optimize=True)
    receipt['figures'].append({'image':'woody-root-cross-sections.png',
        'transform':'native crop [0,784,512,1024]; no scaling'})
    for material in (186,187):
        name,slug=SPECIES[material]; frames=[]; sources=[]
        for tick in sorted({0,128,512,2048,4096,8192,args.ticks}):
            source=existing(args.giants,f'{material}-tick{tick}')
            im=retain(args.giants,f'{material}-tick{tick}',f'{slug}-stage-{tick}',tick,pm['input_key'])
            frame=Image.new('RGB',(512,1056),BACKGROUND)
            label(ImageDraw.Draw(frame),(8,7),f'{name} / actual native tick {tick}',16)
            frame.paste(im,(0,32)); frames.append(frame)
            sources.append({'tick':tick,'source':source.name,'sha256':sha(source)})
        out=args.output/(slug+'-growth.gif')
        frames[0].save(out,save_all=True,append_images=frames[1:],
            duration=[500]*(len(frames)-1)+[1800],loop=0,disposal=2)
        receipt['figures'].append({'image':out.name,'frames':sources,
            'transform':'actual captured stages plus labels; GIF palette is a derivative; native PNG is color authority'})
    if args.older:
        crops={187:(120,640,400,890),188:(140,700,380,890)}
        close=Image.new('RGB',(1120,1150),BACKGROUND); draw=ImageDraw.Draw(close)
        label(draw,(10,8),'Canopy refinement | same native habitats | identical pixel crops',19)
        for row,(material,crop) in enumerate(crops.items()):
            name,_=SPECIES[material]; y=46+row*560
            for side,folder,caption in ((0,args.older,'Earlier development'),(1,args.giants,'Selected successor')):
                source=existing(folder,f'{material}-tick{args.ticks}')
                piece=Image.open(source).convert('RGB').crop(crop)
                label(draw,(side*560+8,y),name+' / '+caption,15)
                close.paste(piece.resize((piece.width*2,piece.height*2),Image.Resampling.NEAREST),(side*560,y+28))
        close.save(args.output/'woody-canopy-refinement.png',optimize=True)
        receipt['figures'].append({'image':'woody-canopy-refinement.png','crops':crops,
            'transform':'identical source crops enlarged2x by nearest-neighbor; labels only'})
        older_sheet=args.older/'sheet.png'
        if older_sheet.exists():
            Image.open(older_sheet).save(args.output/'woody-development-union6.png')
            receipt['figures'].append({'image':'woody-development-union6.png',
                'source_sha256':sha(older_sheet),'transform':'preserved earlier labelled native development sheet'})
    if args.variation_root:
        variants=[]; sheet=Image.new('RGB',(1152,844),BACKGROUND); draw=ImageDraw.Draw(sheet)
        label(draw,(10,8),'Broad Oak | identical finite habitats | different seed locations',19)
        for i,position in enumerate(('left','center','right')):
            folder=args.variation_root/('variation-'+position)
            log=folder.with_suffix('.log')
            rows=[json.loads(line.partition(' ')[2]) for line in log.read_text().splitlines()
                  if line.startswith('MEGAFLORA002_WOODY ')]
            row=next(r for r in rows if r['tick']==args.variation_ticks)
            assert row['width']==384 and row['height']==768 and row['id']==167
            im=retain(folder,f'167-tick{args.variation_ticks}',f'broad-oak-variation-{position}',
                      args.variation_ticks,pm['input_key'])
            background=im.getpixel((2,2)); pixels=im.load(); points=[]
            for y in range(1,row['ground']+1):
                for x in range(1,im.width-1):
                    if pixels[x,y]!=background: points.append((x-row['seed_x'],y-row['ground']))
            assert len(points)==row['cells']-row['roles'][1], 'aerial mask disagrees with native census'
            row['translated_aerial_occupancy_sha256']=hashlib.sha256(json.dumps(points).encode()).hexdigest()
            row['translated_aerial_cells']=len(points); variants.append(row)
            label(draw,(i*384+8,36),f'Seed x={row["seed_x"]} / {row["aerial_height"]} cells tall / {row["cells"]} tissue',14)
            label(draw,(i*384+8,56),f'{args.variation_ticks} ticks / active {row["active_blocks"]} / visited {row["visited_last"]}',13)
            sheet.paste(im,(i*384,76))
            (args.output/f'woody-variation-{position}.txt').write_bytes(log.read_bytes())
        assert len({r['translated_aerial_occupancy_sha256'] for r in variants})==3
        sheet.save(args.output/'woody-individual-variation.png',optimize=True)
        receipt['variation']={'conditions':'384x768; same finite bed; ground 640; one worker; only seed x differs',
            'normalization':'aerial occupied coordinates translated by seed x and ground; exact native aerial census checked',
            'claim':'distinct translated aerial occupancy, beyond position or color differences',
            'specimens':variants}
        receipt['figures'].append({'image':'woody-individual-variation.png',
            'transform':'full native frames at identical scale, labels only'})
    if args.development_root:
        root=args.development_root; history=args.output/'history'; history.mkdir(exist_ok=True)
        history_receipt={'scope':'retained development failures and rejected habitat; not current qualification',
            'files':[],'core_manifest':json.loads((root/'union3/probe.inputs.json').read_text()),
            'harness_limit':'Union3 diagnostic harnesses were relinked against the frozen core; exact historical harness source was not separately retained.'}
        for relative,name in (
            ('union3/test-hazard-arms.log','failed-acid-percentage.txt'),
            ('union3/test-fixtures2.log','failed-unprotected-fire.txt'),
            ('temperate-iteration1.log','rejected-crowded-woodland.txt')):
            source=root/relative; target=history/name; target.write_bytes(source.read_bytes())
            history_receipt['files'].append({'source':str(source),'file':name,'sha256':sha(target)})
        for folder,stem,name in (
            ('union3/hazard-arms','broad-oak-control-tick1024','union3-control'),
            ('union3/hazard-arms','broad-oak-acid-spill-tick1024','union3-acid-48-parcels'),
            ('union3/hazard-arms','broad-oak-crown-fire-tick1024','union3-unprotected-fire'),
            ('temperate-iteration1','tick-4096','rejected-crowded-woodland')):
            source=existing(root/folder,stem); im=Image.open(source).convert('RGB')
            target=history/(name+'.png'); im.save(target,optimize=True)
            assert Image.open(target).convert('RGB').tobytes()==im.tobytes()
            history_receipt['files'].append({'source':str(source),'file':target.name,
                'sha256':sha(target),'rgb_sha256':hashlib.sha256(im.tobytes()).hexdigest()})
        target=history/'development-provenance.json'
        target.write_text(json.dumps(history_receipt,indent=2)+'\n')
        receipt['historical_evidence']={'file':'history/development-provenance.json','sha256':sha(target)}
        target=args.output/'woody-planner-sanitized.txt'
        target.write_bytes((root/'planner-dense-sanitized.log').read_bytes())
        receipt['planner_sanitizer_log']={'file':target.name,'sha256':sha(target),
            'scope':'pure planner AddressSanitizer/UndefinedBehaviorSanitizer run; leak detection disabled'}
    for path in sorted(args.output.iterdir()):
        if path.suffix in ('.png','.gif'): receipt.setdefault('outputs',{})[path.name]=sha(path)
    (args.output/'woody-image-provenance.json').write_text(json.dumps(receipt,indent=2)+'\n')
    print(json.dumps({'output':str(args.output),'images':len(receipt['outputs'])}))

if __name__=='__main__': main()
