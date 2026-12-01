#!/usr/bin/env python3
"""Independently compare archived post-observation values across two hosts."""
import argparse,hashlib,json,struct,subprocess
from pathlib import Path
from datetime import datetime,timezone
EXCLUDED={'godot','thread_environment','thread_name_counts'}
VARIANTS=['stock','anchor-lifetime','anchor-and-placement','anchor-placement-refresh']
CASES=['contact-anchor','contact-nonanchor']
WORDS=[0x443bd54a,0x45008e91,0x450ad569,0x451a2555,0x45297541,0x4537bfd9,0x456e8519,0,0x80000000]
MARKER='BACKEND_FORENSICS_ADDON_RESULT '
BITS='BACKEND_FORENSICS_ADDON_BITS '
def sha(p):
    with p.open('rb')as f:return hashlib.file_digest(f,'sha256').hexdigest()
def load(p):return json.loads(p.read_text(encoding='utf-8'))
def canonical(v):return json.dumps(v,sort_keys=True,separators=(',',':'))
def physics(v):return {k:x for k,x in v.items()if k not in EXCLUDED}
def fields(v,p='$'):
    if isinstance(v,float):yield p,v
    elif isinstance(v,dict):
        for k in sorted(v):
            if p!='$'or k not in EXCLUDED:yield from fields(v[k],p+'.'+k)
    elif isinstance(v,list):
        for i,x in enumerate(v):yield from fields(x,p+'['+str(i)+']')
def main():
    parser=argparse.ArgumentParser()
    for n in ['linux-root','windows-root','linux-original','windows-original','repository-root','output']:parser.add_argument('--'+n,type=Path,required=True)
    parser.add_argument('--source-commit',required=True);a=parser.parse_args()
    errors=[];checks=[];observed={};meta={};reports={}
    def check(n,c):
        checks.append(n)
        if not c:errors.append(n)
    expected={(v,c,t)for v in VARIANTS for c in CASES for t in [1,4]}
    for host,root,oldroot in [('Linux',a.linux_root,a.linux_original),('Windows',a.windows_root,a.windows_original)]:
        report=load(root/'results.json');reports[host]=report;build=load(oldroot/'build-receipt.json');observed[host]={};constants=[]
        check(host+'/verdict',report['verdict']=='REPLAY_AND_BIT_CAPTURE_PASS'and not report['errors'])
        check(host+'/commit',report['source_commit']==a.source_commit and report['target']==host)
        check(host+'/rows',len(report['rows'])==16 and {(r['variant'],r['case'],r['workers'])for r in report['rows']}==expected)
        check(host+'/original-build',sha(oldroot/'build-receipt.json')==report['original_build_receipt_sha256'])
        check(host+'/Godot-executable',report['godot_executable_sha256']==build['godot_sha256'])
        for name,digest in report['source_sha256'].items():
            raw=subprocess.check_output(['git','show',a.source_commit+':research/rapier-backend-forensics-001/platform-bit-export/'+name],cwd=a.repository_root)
            check(host+'/source/'+name,hashlib.sha256(raw).hexdigest()==digest)
        check(host+'/preparation',load(root/'preparation.json')==report['preparation'])
        check(host+'/diff',sha(root/'observation-only.patch')==report['preparation']['patch_sha256'])
        for name,pin in report['preparation']['files'].items():check(host+'/prepared/'+name,sha(root/'prepared-fixture'/name)==pin['after_sha256'])
        for command in report['commands']:
            variant=command['command'][command['command'].index('--label')+1].removesuffix('-post-observation-bits');case=command['command'][-1];label=variant+'-'+case
            check(host+'/driver/'+label,command['returncode']==0)
            for kind in ['stdout','stderr']:check(host+'/driver/'+label+'/'+kind,sha(root/(label+'.'+kind))==command[kind+'_sha256'])
        for row in report['rows']:
            variant,case,workers=row['variant'],row['case'],row['workers'];key=(variant,case,workers);label=host+'/'+variant+'/'+row['id'];d=root/'observations'/variant/case
            campaign=load(d/'campaign.json');stored=next(x for x in campaign['rows']if x['id']==row['id']);oldpath=oldroot/variant/'campaign.json';old=next(x for x in load(oldpath)['rows']if x['id']==row['id'])
            check(label+'/campaign',sha(d/'campaign.json')==row['replay_campaign_sha256'] and sha(oldpath)==row['original_campaign_sha256'])
            check(label+'/library',row['library_sha256']==campaign['library_sha256']==build[variant]['library_sha256'])
            check(label+'/apparatus',row['execution_ok']and stored['execution_ok']and stored['returncode']==0 and not stored['timed_out']and not stored['diagnostics']and not row['errors']and row['attempt']==0)
            for kind in ['stdout','stderr']:check(label+'/'+kind,sha(d/(row['id']+'.'+kind))==stored[kind+'_sha256']==row[kind+'_sha256'])
            text=(d/(row['id']+'.stdout')).read_text(encoding='utf-8');markers={m:[line[len(m):]for line in text.splitlines()if line.startswith(m)]for m in [MARKER,BITS]}
            check(label+'/markers',all(len(x)==1 for x in markers.values()));result=json.loads(markers[MARKER][0]);bits=json.loads(markers[BITS][0])
            check(label+'/original-raw',canonical(result)==canonical(stored['result']))
            check(label+'/bits-raw',canonical(bits)==canonical(row['bits']))
            check(label+'/original-equality',canonical(physics(result))==canonical(physics(old['result'])) and row['original_fields_match'])
            check(label+'/topology',row['topology_correct']==stored['topology_correct']==old['topology_correct'])
            check(label+'/Godot',result['godot']['hash']=='5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88' and bits['precision_double']is False)
            check(label+'/pool',result['thread_environment']==str(workers))
            numbers=list(fields(result));captured=bits['fields'];check(label+'/complete-paths',[p for p,_ in numbers]==[x['path']for x in captured]and len(captured)==row['numeric_field_count'])
            for (path,value),field in zip(numbers,captured):
                f32=bytes.fromhex(field['f32_le_hex']);f64=bytes.fromhex(field['f64_le_hex'])
                check(label+'/width/'+path,len(f32)==4 and len(f64)==8)
                check(label+'/projection/'+path,struct.pack('<f',struct.unpack('<d',f64)[0])==f32)
                check(label+'/json/'+path,struct.pack('<f',value)==f32 or(value==0 and struct.unpack('<f',f32)[0]==0))
            known=bits['known_f32_constants'];check(label+'/known-set',[x['input_u32']for x in known]==WORDS)
            for x in known:
                f32=struct.pack('<I',x['input_u32']);f64=struct.pack('<d',struct.unpack('<f',f32)[0]);check(label+'/known/'+str(x['input_u32']),x['f32_le_hex']==f32.hex()and x['f64_le_hex']==f64.hex())
            constants.append(canonical(known));observed[host][key]={'original':physics(result),'fields':captured,'known':known}
        check(host+'/constant-repeatability',len(set(constants))==1)
        meta[host]={'results_sha256':sha(root/'results.json'),'process_observations':len(report['rows']),'verified_runtime_streams':len(report['rows'])*2,'numeric_fields':sum(r['numeric_field_count']for r in report['rows']),'source_tree':report['source_tree'],'original_artifact':report['original_artifact'],'original_fields_all_match':all(r['original_fields_match']for r in report['rows'])}
    check('same-source-tree',reports['Linux']['source_tree']==reports['Windows']['source_tree'])
    check('same-source-files',reports['Linux']['source_sha256']==reports['Windows']['source_sha256'])
    rows=[]
    for key in sorted(expected):
        left,right=observed['Linux'][key],observed['Windows'][key];check(str(key)+'/same-paths',[x['path']for x in left['fields']]==[x['path']for x in right['fields']])
        delta={k:[{'path':x['path'],'linux':x[k],'windows':y[k]}for x,y in zip(left['fields'],right['fields'])if x[k]!=y[k]]for k in ['f32_le_hex','f64_le_hex']}
        rows.append({'variant':key[0],'case':key[1],'workers':key[2],'numeric_fields':len(left['fields']),'exact_original_json_equal':canonical(left['original'])==canonical(right['original']),'f32_projection_equal':not delta['f32_le_hex'],'direct_variant_f64_equal':not delta['f64_le_hex'],'differences':delta})
    first=sorted(expected)[0];left,right=observed['Linux'][first]['known'],observed['Windows'][first]['known']
    known=[{'input_u32':x['input_u32'],'f32_bytes_equal':x['f32_le_hex']==y['f32_le_hex'],'f64_bytes_equal':x['f64_le_hex']==y['f64_le_hex'],'linux_default_json':x['default_json'],'windows_default_json':y['default_json'],'full_precision_equal':x['full_precision_json']==y['full_precision_json'],'full_precision_json':x['full_precision_json']}for x,y in zip(left,right)]
    output={'schema':'rapier-addon-bit-export-cross-host-review/v1','reviewed_utc':datetime.now(timezone.utc).isoformat(),'source_commit':a.source_commit,'source_sha256':reports['Linux']['source_sha256'],'review_script_sha256':sha(Path(__file__)),'hosts':meta,'checks':len(checks),'errors':errors,'excluded_original_fields':sorted(EXCLUDED),'compared_process_pairs':len(rows),'numeric_field_pairs':sum(x['numeric_fields']for x in rows),'exact_original_json_equal_pairs':sum(x['exact_original_json_equal']for x in rows),'f32_projection_equal_pairs':sum(x['f32_projection_equal']for x in rows),'direct_variant_f64_equal_pairs':sum(x['direct_variant_f64_equal']for x in rows),'comparisons':rows,'known_constant_comparison':known,'verdict':'ARTIFACT_REVIEW_FAILURES'if errors else('DIRECT_OBSERVED_BITS_EQUAL'if all(x['f32_projection_equal']and x['direct_variant_f64_equal']for x in rows)else'DIRECT_OBSERVED_BITS_DIFFER'),'limits':['Only retained numeric API observations were captured, not all internal engine state or every physics tick.','f64 records retained Variant doubles directly; f32 is a projection for general fields.','Original decimal-JSON inequality is preserved and independently compared.','This does not diagnose the earlier synthesis coupled-platform campaign.']}
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(output,indent=2)+'\n')
    print(json.dumps({k:output[k]for k in ['verdict','checks','errors','compared_process_pairs','numeric_field_pairs','exact_original_json_equal_pairs','f32_projection_equal_pairs','direct_variant_f64_equal_pairs']}));return int(bool(errors))
if __name__=='__main__':raise SystemExit(main())
