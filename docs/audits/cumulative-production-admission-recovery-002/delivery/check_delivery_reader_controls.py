#!/usr/bin/env python3
"""Challenge the delivery reader using preserved originals and in-memory alterations."""
import argparse, importlib.util, sys, zipfile, json, io, struct, zlib
from pathlib import Path
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--repository',type=Path,required=True)
parser.add_argument('--originals',type=Path,required=True,help='Preserved predecessor c_windows_evidence directory')
parser.add_argument('--output',type=Path,required=True)
args=parser.parse_args()
root=args.repository.resolve()
reader=root/'docs/audits/cumulative-production-admission-recovery-002/delivery/verify_recovery_delivery.py'
spec=importlib.util.spec_from_file_location('delivery_reader',reader)
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
sys.path.insert(0,str(root/'tools/rapier_production'));import review_evaluator as review
base=args.originals.resolve()
source='9c80df0d4db2a2ce9b74885b5ee097030e82531f';tree='b1460de6784da98757ac67146b5b12cd247cc1bf'
observer='7cfdb4af57761a3df820eccfca1f568afeee2693'
stem='CyberSand-Cumulative-Production-Admission-001-Windows-'+source
with zipfile.ZipFile(base/'T2-delivered-windows-outer.zip') as z:
    receipt_raw=z.read(stem+'.json'); receipt=json.loads(receipt_raw); inner_raw=z.read(stem+'.zip')
    with zipfile.ZipFile(io.BytesIO(inner_raw)) as inner:
        manifest=json.loads(inner.read('physics-package.json')); qraw=inner.read('hosted-qualification.json');q=json.loads(qraw)
record={'archive':stem+'.zip','archive_sha256':m.sha(inner_raw),'archive_bytes':len(inner_raw),'delivery_receipt_sha256':m.sha(receipt_raw),'manifest_sha256':receipt['manifest_sha256'],'payload_count':len(manifest['files_sha256']),'application_qualification_sha256':m.sha(qraw),'case_registry':q['plan']}
del inner_raw

class OriginalView:
    def __init__(self,bundle,overrides=None,omit=None):
        self.bundle=bundle;self.overrides=overrides or {};self.omit=set(omit or [])
    def read(self,name):
        return self.overrides[name] if name in self.overrides else self.bundle.read(name)
    def namelist(self):
        return [n for n in self.bundle.namelist() if n not in self.omit]

results=[]
def refuses(name,call):
    try:
        call()
    except (ValueError,zlib.error) as error:
        results.append({'control':name,'rejected':True,'reason':str(error)})
    else:
        raise AssertionError(name+' accepted')

with zipfile.ZipFile(base/'T2-extracted-registry.zip') as registry:
    positive=m.registry_original(registry,record,root,source,tree,review)
    report=json.loads(registry.read('execution/replay.json'))
    row=next(r for r in report['rows'] if r['label']=='cumulative-worker-lease')
    row['command'].remove('--all-segments')
    overrides={'execution/replay.json':json.dumps(report).encode(),
               'execution/cumulative-worker-lease.process.json':json.dumps(row).encode()}
    refuses('self-consistent worker lease receipt omits original all-segments workload',
            lambda:m.registry_original(OriginalView(registry,overrides),record,root,source,tree,review))

with zipfile.ZipFile(base/'D3-independent-delivery-review.zip') as original:
    positive_review=m.review_original(original,record,root,source,tree,review,observer_source=observer)
    target='review/execution/missing-payload'
    report=json.loads(original.read('review/independent-review.json'))
    process=json.loads(original.read(target+'.process.json'))
    log=original.read(target+'.log')+b'\nGodot Engine v4.7 started despite refusal\n'
    old_hash=process['log_sha256'];process['log_sha256']=m.sha(log)
    report=json.loads(json.dumps(report).replace(old_hash,process['log_sha256']))
    overrides={'review/independent-review.json':json.dumps(report).encode(),
               target+'.process.json':json.dumps(process).encode(),target+'.log':log}
    refuses('self-consistent negative receipt starts engine after integrity refusal',
            lambda:m.review_original(OriginalView(original,overrides),record,root,source,tree,review,observer_source=observer))
    png=next(n for n in original.namelist() if n.endswith('.png'))
    refuses('one original capture omitted while aggregate claims all routes',
            lambda:m.review_original(OriginalView(original,omit=[png]),record,root,source,tree,review,observer_source=observer))
    raw=bytearray(original.read(png));offset=8
    while raw[offset+4:offset+8]!=b'IDAT':
        offset+=struct.unpack_from('>I',raw,offset)[0]+12
    length=struct.unpack_from('>I',raw,offset)[0]
    raw[offset+8]=0
    struct.pack_into('>I',raw,offset+8+length,zlib.crc32(raw[offset+4:offset+8+length])&0xffffffff)
    changed=bytes(raw)
    report=original.read('review/independent-review.json').decode().replace(m.sha(original.read(png)),m.sha(changed))
    overrides={png:changed,'review/independent-review.json':report.encode()}
    refuses('PNG valid CRC and self-consistent declared hash but invalid compressed image rows',
            lambda:m.review_original(OriginalView(original,overrides),record,root,source,tree,review,observer_source=observer))

result={'schema':'cybersand.cumulative-recovery.delivery-reader-controls.v1','verifier_sha256':m.digest(reader),
        'positive_original_registry_processes':len(positive['original_processes']),
        'positive_original_archive_review_processes':len(positive_review['original_processes']),
        'positive_original_fully_decoded_captures':len(positive_review['captures']),
        'counterexamples':results,'original_files_modified':False,'new_engine_executions':0,
        'recovery_package_execution_claimed':False}
args.output.write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result))
