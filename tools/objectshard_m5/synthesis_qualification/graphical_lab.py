#!/usr/bin/env python3
"""Actual rendered Linux laboratory capture after exact-source engine success."""
import argparse
import base64
import json
import os
from pathlib import Path
import struct
import build_and_run as campaign


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot-archive',type=Path,required=True)
    p.add_argument('--qualification',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    args=p.parse_args();require=campaign.require
    identity=campaign.source();q=json.loads(args.qualification.read_text())
    require(q.get('ok') is True and q.get('platform')=='linux' and q.get('source')==identity['commit']
        and q.get('tree')==identity['tree'],'Passing exact-source Linux engine campaign required')
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    godot,engine=campaign.qualify.prepare_engine(args.godot_archive.resolve())
    runtime=json.loads((args.qualification.parent/'runtime-identity.json').read_text())
    require(campaign.digest(godot)==runtime['engine']['binary_sha256'],'Rendered engine differs from qualified bytes')
    native=campaign.ROOT/'godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so'
    require(campaign.digest(native)==q['native_runtime_sha256'],'Rendered native extension differs from qualified bytes')
    captures=out/'captures'
    prior={key:os.environ.get(key) for key in ('CYBERSAND_PRODUCTION_CAPTURE','LIBGL_ALWAYS_SOFTWARE')}
    os.environ['CYBERSAND_PRODUCTION_CAPTURE']=str(captures)
    os.environ['LIBGL_ALWAYS_SOFTWARE']='1'
    try:
        row=campaign.qualify.execute('actual-linux-rendered-laboratory',[
            'xvfb-run','-a','-s','-screen 0 1920x1080x24',str(godot),'--audio-driver','Dummy',
            '--path',str(campaign.ROOT/'godot'),'--rendering-method','gl_compatibility','--resolution','1920x1080',
            'res://object_shard_m5_destruction.tscn','--','--m5-renaissance-smoke'],out,600,
            'M5_RENAISSANCE_LAB_RESULT',cwd=campaign.ROOT)
    finally:
        for key,value in prior.items():
            if value is None:os.environ.pop(key,None)
            else:os.environ[key]=value
    require(row['status']=='pass','Actual rendered scene failed; original log retained')
    terminal=campaign.terminal((out/'actual-linux-rendered-laboratory.log').read_text(),'M5_RENAISSANCE_LAB_RESULT')
    require(terminal.get('display')!='headless','Rendered witness unexpectedly headless')
    require(Path(terminal['executable_path']).resolve()==Path(godot).resolve(),'Actual rendered executable identity')
    require(Path(terminal['project_path']).resolve()==(campaign.ROOT/'godot').resolve(),'Actual rendered project identity')
    actual=[]
    for item in terminal.get('captures',[]):
        path=Path(item['path']).resolve();require(path.parent==captures,'Capture outside admitted evidence directory')
        data=path.read_bytes();require(data[:8]==b'\x89PNG\r\n\x1a\n','Actual capture is not PNG')
        width,height=struct.unpack('>II',data[16:24]);require((width,height)==(1920,1080),'Rendered capture dimensions')
        actual.append({'case':item['case'],'file':path.name,'bytes':len(data),'sha256':campaign.digest(path),'width':width,'height':height})
    require(len(actual)==4,'Expected capacity/static/native/mixed actual captures')
    require(campaign.source()==identity,'Source changed during rendered capture')
    report={'schema':'cybersand.m5.renaissance-graphical-lab.v1','ok':True,'source':identity['commit'],
        'tree':identity['tree'],'platform':'linux','process':row,'captures':actual,
        'scope':'Actual hosted software OpenGL Compatibility display; no owner GPU or throughput acceptance',
        'owner_physical_acceptance':False,'production_admission':False}
    campaign.write(out/'graphical-lab.json',report)
    # One unchanged rendered PNG permits independent visual review even when a
    # review executor is offline. The complete original stays in the artifact.
    if actual:
        preview=captures/actual[-1]["file"]
        raw=preview.read_bytes()
        if len(raw)<=500000:
            print("M5_GRAPHICAL_PREVIEW_BASE64 "+json.dumps({"case":actual[-1]["case"],
                "sha256":campaign.digest(preview),"mime":"image/png","bytes":len(raw),
                "data":base64.b64encode(raw).decode("ascii")}),flush=True)

    print('M5_GRAPHICAL_LAB '+json.dumps(report,sort_keys=True),flush=True)


if __name__=='__main__':main()
