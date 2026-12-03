#!/usr/bin/env python3
"""Read-only review of the original final Windows consumer artifact and receipt links."""
import argparse, datetime, hashlib, json, zipfile
from pathlib import Path, PurePosixPath

SOURCE = '6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b'
ARTIFACT = {'id': 15687761134, 'bytes': 33029320, 'sha256': '73b4630e3bd139cd4fed326f00247618baf68eb932bc01781dfbeeef5f6f5991'}
INNER = '0f59789b6d2cff923a89e82d057353b8b7f8d4a0f7aacbfebd0144e7b8fdb0bf'
MANIFEST = 'ea1f5a0f08f8573d4147b87d326cc140d35430cff81e428e2216130f3645e6a7'
NATIVE = '0c72ef2bffa9b83cdd85743f9d0dec8535faaeab7d5bfacfb4f642f2be5df7fc'
def digest(data): return hashlib.sha256(data).hexdigest()
def require(ok, message):
    if not ok: raise ValueError(message)
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ('archive', 'inventory', 'output'):
        parser.add_argument('--'+name, type=Path, required=True)
    args=parser.parse_args()
    raw=args.archive.read_bytes()
    require(len(raw)==ARTIFACT['bytes'] and digest(raw)==ARTIFACT['sha256'], 'Original provider artifact identity differs')
    expected=json.loads(args.inventory.read_text())
    require(len(expected)==343 and len({x['path'] for x in expected})==343, 'Retained inventory is not unique and complete')
    base='evidence/independent-windows/'
    with zipfile.ZipFile(args.archive) as archive:
        names=archive.namelist()
        require(len(names)==len(set(names))==343, 'Original ZIP inventory differs')
        require(all(not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts for n in names), 'Noncanonical archive member')
        rows=[]
        for name in names:
            data=archive.read(name)
            rows.append({'path':name,'bytes':len(data),'sha256':digest(data)})
        require(sorted(rows,key=lambda x:x['path'])==sorted(expected,key=lambda x:x['path']), 'Original payload hashes differ')
        receipt_raw=archive.read(base+'independent-execution.json')
        receipt=json.loads(receipt_raw)
        require(receipt['status']=='passed' and receipt['source_commit']==SOURCE, 'Receipt source or status differs')
        require(receipt['archive_sha256']==INNER and receipt['archive_bytes']==2196277725, 'Inner evaluator identity differs')
        require(receipt['package_manifest_sha256']==MANIFEST and receipt['native_sha256']==NATIVE, 'Manifest or DLL identity differs')
        require(receipt['physical_owner_acceptance'] is False and receipt['disposition']=='Draft/HOLD', 'Admission scope differs')
        require(receipt['fresh_extraction_path_contains_spaces'] and receipt['unrelated_working_directory'] and receipt['shipped_launcher_natural_shutdown'], 'Required execution boundary absent')
        revalidation=receipt['archive_revalidation']
        require(revalidation['status']=='passed' and revalidation['all_original_members_rehashed'] is True, 'Post-use revalidation absent')
        require(revalidation['archive_sha256']==INNER and revalidation['package_manifest_sha256']==MANIFEST and revalidation['source_commit']==SOURCE, 'Post-use identity differs')
        require(revalidation['payload_files']==31363 and revalidation['payload_bytes']==3260552848, 'Post-use payload count differs')
        links={'botanical_execution_sha256':'botanical/execution.json', 'legacy_execution_sha256':'legacy-botanical/execution.json', 'mature_application_sha256':'mature-application/execution.json', 'native_comparison_sha256':'native-comparison/report.json'}
        linked=[]
        for field, path in links.items():
            data=archive.read(base+path)
            require(digest(data)==receipt[field], 'Linked execution receipt differs: '+path)
            linked.append({'path':path,'bytes':len(data),'sha256':digest(data)})
        process_rows=[]
        mapping={'botanical':'botanical','diagnostics':'diagnostics','legacy_botanical':'legacy-botanical','mature_application':'mature-application','native_comparison':'native-comparison','verify':'verify'}
        require(set(receipt['processes'])==set(mapping), 'Unexpected process inventory')
        for role, stem in mapping.items():
            process=receipt['processes'][role]
            require(json.loads(archive.read(base+stem+'.receipt.json'))==process, 'Process receipt differs: '+role)
            require(process['status']=='passed' and process['exit_code']==0 and 0<=process['elapsed_seconds']<process['timeout_seconds'], 'Process failed or exceeded original timeout: '+role)
            require(digest(archive.read(base+stem+'.log'))==process['log_sha256'], 'Process log differs: '+role)
            process_rows.append({'role':role,'elapsed_seconds':process['elapsed_seconds'],'exit_code':process['exit_code'],'timeout_seconds':process['timeout_seconds'],'log_sha256':process['log_sha256']})
        launch=receipt['shipped_launcher']['process']
        require(json.loads(archive.read(base+'shipped-launcher.receipt.json'))==launch, 'Launcher receipt differs')
        require(launch['exit_code']==0 and launch['status']=='passed' and launch['elapsed_seconds']<launch['timeout_seconds'], 'Launcher failed')
        require(digest(archive.read(base+'shipped-launcher.log'))==launch['log_sha256'], 'Launcher log differs')
    out={'schema':'cybersand.material-convergence.principal-final-consumer-review.v1', 'status':'passed', 'observed_at_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(), 'source_commit':SOURCE, 'run_id':47004333542, 'run_attempt':1, 'job_id':143965664130, 'original_artifact':ARTIFACT, 'payload_files':len(rows), 'payload_bytes':sum(x['bytes'] for x in rows), 'original_execution_receipt_sha256':digest(receipt_raw), 'receipt_links':linked, 'processes':process_rows, 'shipped_launcher':launch, 'archive_revalidation':revalidation, 'physical_owner_acceptance':False, 'disposition':'Draft/HOLD', 'native_or_graphical_execution_repeated':False, 'full_owner_archive_downloaded_by_this_review':False, 'scope':'Original consumer ZIP bytes, all retained members, process/log and four execution-receipt links. The separate frozen two-consumer validator and standalone native raw reduction remain distinct reviews.', 'observer_sha256':digest(Path(__file__).read_bytes())}
    args.output.write_text(json.dumps(out,indent=2,sort_keys=True)+'\n')
    print(json.dumps(out,sort_keys=True))
if __name__=='__main__': main()
