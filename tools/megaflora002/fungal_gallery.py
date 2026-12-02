#!/usr/bin/env python3
"""Assemble labelled figures from actual native fungal-suite PPM captures.

No cells, colors or shapes are synthesized. Full-resolution images are copied
losslessly to PNG; contact sheets crop the same recorded rectangle in both
implementations. Provenance records every input and output digest.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageDraw
SPECIES = {180:'Myco Network',181:'Tower Fungus',182:'Fan Coral',183:'Prism Flora',
           184:'Weave Flora',185:'Lantern Bloom',194:'Shelf Fungus',
           195:'Puffball Colony',196:'Spiral Coral',197:'Living Lattice'}
def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()
def exists_capture(folder: Path,stem: str) -> bool:
    return any((folder/(stem+suffix)).is_file() for suffix in ('.ppm','.png'))
def source_capture(folder: Path,stem: str) -> tuple[Path,dict]:
    ppm=folder/(stem+'.ppm')
    if ppm.is_file():
        return ppm,{'input':ppm.name,'input_format':'PPM','input_sha256':sha(ppm)}
    png=folder/(stem+'.png')
    if not png.is_file():raise FileNotFoundError(ppm)
    # A consolidated PNG is a distinct input, never relabelled as its former
    # PPM. Verify both its recorded digest and the native P6 reconstruction.
    for base in (folder,folder.parent):
        for receipt_path in sorted(base.glob('*consolid*.json')):
            receipt=json.loads(receipt_path.read_text())
            for record in receipt.get('records',[]):
                if 'png' not in record or (base/record['png']).resolve()!=png.resolve():continue
                if sha(png)!=record.get('png_sha256'):
                    raise ValueError(f'PNG differs from consolidation receipt: {png}')
                with Image.open(png) as pixels:
                    pixels.load()
                    if pixels.mode!='RGB':raise ValueError(f'non-RGB consolidated capture: {png}')
                    original=b'P6\n'+f'{pixels.width} {pixels.height}\n255\n'.encode()+pixels.tobytes()
                if hashlib.sha256(original).hexdigest()!=record.get('ppm_sha256'):
                    raise ValueError(f'PNG cannot reproduce recorded native PPM bytes: {png}')
                return png,{'input':png.name,'input_format':'PNG','input_sha256':sha(png),
                    'original_ppm_sha256':record['ppm_sha256'],
                    'lossless_receipt':receipt_path.name,'lossless_receipt_sha256':sha(receipt_path),
                    'native_ppm_reconstruction_verified':True}
    raise ValueError(f'PNG fallback requires its retained lossless-consolidation receipt: {png}')
def main() -> None:
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--baseline',type=Path,required=True)
    ap.add_argument('--candidate',type=Path,required=True)
    ap.add_argument('--output',type=Path,required=True)
    ap.add_argument('--candidate-manifest',type=Path,required=True)
    ap.add_argument('--candidate-binary',type=Path,required=True)
    ap.add_argument('--ticks',type=int,default=1536)
    ap.add_argument('--mature-ticks',type=int,default=4096)
    args=ap.parse_args();args.output.mkdir(parents=True,exist_ok=True)
    manifest=json.loads(args.candidate_manifest.read_text())
    if sha(args.candidate_binary)!=manifest['binary_sha256']:
        raise SystemExit('candidate executable differs from its source manifest')
    crop=(0,0,512,470)
    panel_height=crop[3]-crop[1]+32
    receipt={'kind':'actual native World RGBA diagnostic captures; not application screenshots',
        'baseline_source':'19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d',
        'candidate_build':manifest,
        'fixture':{'world':[512,512],'seed':[256,429],
            'finite_soil':[1,430,510,40],'seed_method':'World::set; native initial state',
            'ticks':args.ticks,'worker_threads':1,'contact_sheet_crop':list(crop)},
        'captures':[],'outputs':{}}
    gallery=Image.new('RGB',(5*512,2*panel_height),(15,19,27));draw=ImageDraw.Draw(gallery)
    comparison=Image.new('RGB',(2*1024,3*panel_height),(15,19,27));compare_draw=ImageDraw.Draw(comparison)
    for i,(mid,name) in enumerate(SPECIES.items()):
        candidate_path,candidate_record=source_capture(args.candidate,f'fungal-{mid}-tick{args.ticks}')
        with Image.open(candidate_path) as source:
            source.load();assert source.size==(512,512)
            output=args.output/f'fungal-{mid}-native-tick{args.ticks}.png'
            source.save(output)
            x=(i%5)*512;y=(i//5)*panel_height
            gallery.paste(source.crop(crop),(x,y+32))
            draw.text((x+10,y+10),f'{name} | MEGAFLORA-002 | {args.ticks} ticks',fill=(235,235,240))
            entry={'material':mid,'name':name,**candidate_record,'output':output.name}
            if mid<=185:
                baseline_path,baseline_record=source_capture(args.baseline,f'fungal-{mid}-tick{args.ticks}')
                with Image.open(baseline_path) as baseline:
                    baseline.load();assert baseline.size==(512,512)
                    pair=i;x=(pair%2)*1024;y=(pair//2)*panel_height
                    comparison.paste(baseline.crop(crop),(x,y+32))
                    comparison.paste(source.crop(crop),(x+512,y+32))
                    compare_draw.text((x+10,y+10),f'{name} | MEGAFLORA-001 | {args.ticks} ticks',fill=(235,235,240))
                    compare_draw.text((x+522,y+10),f'{name} | MEGAFLORA-002 | {args.ticks} ticks',fill=(235,235,240))
                    entry['baseline_input']=baseline_record
            receipt['captures'].append(entry)
    mature=Image.new('RGB',(5*512,2*panel_height),(15,19,27));mature_draw=ImageDraw.Draw(mature)
    mature_count=0
    for i,(mid,name) in enumerate(SPECIES.items()):
        stem=f'fungal-{mid}-tick{args.mature_ticks}'
        if not exists_capture(args.candidate,stem):continue
        path,record=source_capture(args.candidate,stem)
        with Image.open(path) as source:
            source.load();assert source.size==(512,512)
            output=args.output/f'fungal-{mid}-native-tick{args.mature_ticks}.png'
            source.save(output)
            x=i%5*512;y=i//5*panel_height
            mature.paste(source.crop(crop),(x,y+32))
            mature_draw.text((x+10,y+10),f'{name} | mature window | {args.mature_ticks} ticks',fill=(235,235,240))
            receipt.setdefault('mature_captures',[]).append({'material':mid,'ticks':args.mature_ticks,
                **record,'output':output.name})
            mature_count+=1
    if mature_count==len(SPECIES):mature.save(args.output/'fungal-mature-specimens.png')
    for mid in (180,181,185):
        frames=[];frame_receipts=[]
        has_mature=exists_capture(args.candidate,f'fungal-{mid}-tick{args.mature_ticks}')
        stages=sorted(set([0,128,512,args.ticks]+([args.mature_ticks] if has_mature else [])))
        for tick in stages:
            stem=f'fungal-{mid}-tick0000' if tick==0 else f'fungal-{mid}-tick{tick}'
            path,record=source_capture(args.candidate,stem)
            with Image.open(path) as source:
                source.load();frame=Image.new('RGB',(512,544),(15,19,27));frame.paste(source,(0,32))
                ImageDraw.Draw(frame).text((10,10),f'{SPECIES[mid]} | actual native capture | tick {tick}',fill=(235,235,240))
                frames.append(frame)
                frame_receipts.append({'tick':tick,**record})
        animation=args.output/f'fungal-{mid}-growth.gif'
        frames[0].save(animation,save_all=True,append_images=frames[1:],duration=[700]*(len(frames)-1)+[1800],loop=0)
        receipt.setdefault('animations',[]).append({'material':mid,'frames':frame_receipts,
            'output':animation.name,'note':'GIF palette quantization; exact colors remain in native PNG captures.'})
    gallery.save(args.output/'fungal-exotic-specimens.png')
    comparison.save(args.output/'fungal-predecessor-comparison.png')
    stems={p.stem for p in args.candidate.iterdir() if p.suffix in ('.ppm','.png')}
    for stem in sorted(stems):
        if stem.startswith('fungal-') and stem.split('-')[1].isdigit():continue
        path,record=source_capture(args.candidate,stem)
        with Image.open(path) as source:
            output=args.output/(path.stem+'.png');source.save(output)
            receipt.setdefault('controlled_witnesses',[]).append({**record,
                'output':output.name,'size':list(source.size)})
    for path in sorted(args.output.iterdir()):
        if path.suffix in ('.png','.gif'):receipt['outputs'][path.name]=sha(path)
    (args.output/'fungal-image-provenance.json').write_text(json.dumps(receipt,indent=2)+'\n')
    print(json.dumps({'images':len(receipt['outputs']),'output':str(args.output)},sort_keys=True))
if __name__=='__main__':main()
