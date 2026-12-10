#!/usr/bin/env python3
"""Replay all seven original B native-Wave cohorts; retain dated-pair failure separately."""
from pathlib import Path,PurePosixPath
import contextlib,csv,hashlib,importlib.util,io,itertools,json,math,re,subprocess,sys,tempfile,zipfile

ROOT=Path(__file__).resolve().parent.parent
REPO=ROOT/'wt-correctness'
EVIDENCE=ROOT/'correctness-evidence/B-wave-native'
B='cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
TREE='907bb921f42375afae6b2b909019b5682c7a3ecc'
COHORTS=[('normal',16346703704,148761093321),('asan-ubsan',16346309610,148761093544),
    ('tsan',16349011874,148761093436),('dam',16350460238,148761093382),
    ('wave',16349867523,148761093604),('sparse',16349641433,148761093630),('idle',16349090006,148761093697)]
READERS=['tools/wave_mt/run_matrix.py','tools/wave_mt/summarise.py','tools/wave_mt/test_matrix.py']

def require(value,message):
    if not value:raise ValueError(message)
def digest(data):return hashlib.sha256(data).hexdigest()
def sha(path):
    with Path(path).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def git(*args):return subprocess.check_output(['git','-C',str(REPO),*args],timeout=60)
def blob(path):return git('show',B+':'+path)
def load_module(name,path):
    spec=importlib.util.spec_from_file_location(name,path);module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module

def verify_retained_summary(expected,raw):
    """Retain the actual lossy presentation while checking every table byte.

    The original workflow requires the unmodified reducer's zero exit.  Its
    Out-File summary is descriptive Markdown, not a byte-identity acceptance
    input.  These original four artifacts preserve exactly the named glyph
    losses below.  No CSV, source identity, numerical value or original byte
    is modified.  The codepage transformation is a complete reproduction,
    not proof of the producer's unrecorded stream-encoding configuration.
    """
    glyphs={'\u00b2':3,'\u00d7':24,'\u2014':3}
    require({c:expected.count(c) for c in set(expected) if ord(c)>127}==glyphs,
        'Original summary non-ASCII population differs')
    projection=expected.encode('cp1252').decode('utf-8',errors='replace')
    require(projection.replace('\n','\r\n').encode('utf-8')==raw,
        'Retained summary differs outside the exact historical glyph losses')
    actual=raw.decode('utf-8').replace('\r\n','\n')
    require(len(actual)==len(expected) and sum(a!=b for a,b in zip(actual,expected))==30
        and all(a==b or (b in glyphs and a=='\ufffd') for a,b in zip(actual,expected)),
        'Retained summary altered numerical or identity data')
    return {'original_reducer_exit':0,'literal_UTF8_summary_equality':'FAIL',
        'retained_sha256':digest(raw),'replayed_UTF8_summary_sha256':digest(expected.encode('utf-8')),
        'exact_lossy_presentation_reproduction':'PASS','all_ASCII_table_and_identity_characters_unchanged':True,
        'glyph_losses':glyphs,'replacement_characters':30,
        'reproduction':'cp1252 encoding, UTF-8 decoding with replacement, CRLF output; reproduces the complete original summary bytes',
        'cause_limit':'Consistent with the original Python-to-PowerShell Out-File pipeline; original stream encoding was not retained, so its causal configuration is not independently established',
        'scope':'Presentation-only discrepancy retained; original reducer, source, CSV, raw processes and all numerical acceptance fields are unchanged'}

def main():
    require(git('rev-parse',B+'^{tree}').decode().strip()==TREE,'Actual B tree differs')
    for path in READERS:require((REPO/path).read_bytes()==blob(path),'Original reader differs '+path)
    runner=load_module('original_B_wave_matrix',REPO/READERS[0]);reducer=load_module('original_B_wave_summary',REPO/READERS[1])
    provider=json.loads((ROOT/'delivery-evidence/B-terminal-provider-complete.json').read_bytes())
    campaign=next(x for x in provider['runs'] if x['run']['id']==48432084494)
    require(campaign['run']['head_sha']==B and campaign['run']['run_attempt']==1
        and campaign['run']['conclusion']=='failure' and campaign['jobs']['total_count']==len(campaign['jobs']['rows'])==8,
        'Original Wave run/attempt/pagination differs')
    jobs={j['id']:j for j in campaign['jobs']['rows']};artifacts={a['id']:a for a in campaign['artifacts']['rows']}
    test_source=blob('native/tests/test_wave_flow.cpp').decode('utf-8')
    section=test_source.split('const Test tests[] = {',1)[1].split('\n    };',1)[0]
    tests=re.findall(r'\{"([^"]+)",\s*[a-zA-Z0-9_]+\}',section)
    require(len(tests)==34,'Original registered native population changed')
    source_paths=[]
    for raw in git('ls-tree','-r','--name-only',B,'--','native/include/cybersand','native/src','native/bench/wave_mt_matrix.cpp','Makefile','tools/wave_mt/run_matrix.py').decode().splitlines():
        p=PurePosixPath(raw)
        if ((str(p.parent) in ('native/include/cybersand','native/src') or raw in ('native/bench/wave_mt_matrix.cpp','Makefile','tools/wave_mt/run_matrix.py'))
                and (p.name=='Makefile' or p.suffix in ('.cpp','.inc','.hpp','.h','.py'))):source_paths.append(raw)
    require(len(source_paths)==120,'Original benchmark source population differs')
    source_files={p:digest(blob(p)) for p in source_paths}
    # B explicitly assigns text=auto to Makefile; all C++/Python inputs are eol=lf.
    attributes=blob('.gitattributes').decode('utf-8')
    require('* text=auto\n' in attributes and '*.cpp text eol=lf\n' in attributes and '*.py text eol=lf\n' in attributes,
        'Original checkout text-byte contract differs')
    makefile_git=source_files['Makefile'];source_files['Makefile']=digest(blob('Makefile').replace(b'\n',b'\r\n'))
    source_digest=digest(json.dumps(source_files,sort_keys=True,separators=(',',':')).encode())
    report={'schema':'cybersand.completion005.B-native-Wave-original-cohorts.v1','application_source':B,'application_tree':TREE,
        'run':48432084494,'attempt':1,'original_run_conclusion':'failure','seven_current_source_cohorts':'running',
        'dated_default_off':'FAIL retained separately; owner-authorized bounded policy-domain applicability and actualB reconciliation do not relabel the original comparison',
        'replayer_sha256':sha(Path(__file__)),'original_reader_sha256':{p:digest(blob(p)) for p in READERS},
        'original_workflow_sha256':digest(blob('.github/workflows/wave-flow.yml')),
        'original_test_source_sha256':digest(blob('native/tests/test_wave_flow.cpp')),'registered_native_tests':tests,
        'cohorts':[],'adverse_reader_controls':[],
        'scope':'Original current-source native Wave regression, sanitizer and Windows complete-tick matrix obligations only. No graphical, Main60, runtime publication or physical hardware credit.'}
    for cohort,aid,jid in COHORTS:
        artifact=artifacts[aid];job=jobs[jid];path=EVIDENCE/(str(aid)+'.zip')
        require(job['conclusion']=='success' and job['started_at']<=artifact['created_at']<=job['completed_at']
            and artifact['workflow_run']['head_sha']==B and artifact['digest']=='sha256:'+sha(path)
            and artifact['size_in_bytes']==path.stat().st_size,'Original cohort provider/artifact identity differs')
        custody=json.loads((EVIDENCE/(str(aid)+'-custody.json')).read_bytes())
        entry={'cohort':cohort,'artifact':aid,'job':jid,'bytes':path.stat().st_size,'sha256':sha(path),'status':'PASS'}
        with zipfile.ZipFile(path) as z:
            require(len(z.namelist())==len(set(z.namelist())),'Duplicate original member')
            actual_members=[]
            for name in z.namelist():
                p=PurePosixPath(name);require(not p.is_absolute() and '..' not in p.parts and '\\' not in name,'Unsafe original member')
                raw=z.read(name);actual_members.append({'path':name,'bytes':len(raw),'sha256':digest(raw)})
            require(actual_members==custody['members'],'Original complete member manifest differs')
            require(z.read('source.txt').decode('utf-8').splitlines()==[B,TREE],'Original source receipt differs')
            native=z.read('native.log').decode('utf-8');lines=native.splitlines()
            require([line[5:] for line in lines if line.startswith('PASS ')]==tests
                and [line for line in lines if line.startswith('WAVE_FLOW:')]==['WAVE_FLOW: 34 tests; 0 failures (34 registered)']
                and not any(line.startswith('FAIL ') for line in lines),'Original native suite incomplete or failed')
            require(not re.search(r'(ERROR: AddressSanitizer|runtime error:|WARNING: ThreadSanitizer|FATAL: ThreadSanitizer|SUMMARY: .*Sanitizer)',native),
                'Actual sanitizer error retained')
            compiler=z.read('compiler.txt').decode('utf-8');entry.update(native_tests=34,native_log_sha256=digest(z.read('native.log')),
                compiler=compiler.splitlines()[0],compiler_sha256=digest(z.read('compiler.txt')),members=len(actual_members),
                termination_evidence='Original shell success and complete unfiltered native34/34 terminal record; no independent executable archive retained by this original route')
            if cohort in ('normal','asan-ubsan','tsan'):
                apparatus=z.read('apparatus.log').decode('utf-8')
                require(re.search(r'Ran 9 tests in [0-9.]+s\s+OK\s*$',apparatus),'Original9 apparatus controls missing')
                require(native.splitlines()[0].startswith('g++-13 -std=c++20 ') and 'native/tests/test_wave_flow.cpp' in native.splitlines()[0],
                    'Actual original source compilation command differs')
                if cohort=='normal':require('-O2 -g -pthread -DCYBERSAND_PHYSICAL_HASH_ORACLE' in native.splitlines()[0],'Original normal oracle build differs')
                if cohort=='asan-ubsan':require('-fsanitize=address,undefined -DCYBERSAND_PHYSICAL_HASH_ORACLE' in native.splitlines()[0]
                    and 'UBSAN_OPTIONS=halt_on_error=1 ./build/test_wave_flow_sanitized' in native,'Original ASan/UBSan route differs')
                if cohort=='tsan':require('-fsanitize=thread' in native.splitlines()[0]
                    and 'TSAN_OPTIONS=halt_on_error=1 ./build/test_wave_flow_tsan' in native,'Original TSan route differs')
                entry['apparatus_controls']=9
            else:
                require('Compiler Version 19.44.35230 for x64' in compiler,'Actual MSVC identity differs')
                metadata=json.loads(z.read('matrix.metadata.json'));raw_runs=[json.loads(line) for line in z.read('matrix.runs.jsonl').decode().splitlines()]
                table=list(csv.DictReader(io.StringIO(z.read('matrix.csv').decode('utf-8'))))
                args=metadata['arguments'];expected_args={'exe':'build/wave_mt_matrix.exe','out':'build/wave-evidence/matrix.csv',
                    'sizes':[256,1024,2048],'scenes':[cohort],'solvers':['1:0','4:0','3:2','5:0','5:0:3'],
                    'workers':[1,2,4,6],'repeats':2,'warm':30,'ticks':180,'idle_warm':240,'timeout':900,
                    'build_label':'MSVC /std:c++20 /O2 /DNDEBUG'}
                require(args==expected_args and metadata['planned_rows']==metadata['completed_rows']==len(raw_runs)==len(table)==120
                    and metadata['failed_rows']==0 and metadata['source_changed_during_run'] is False
                    and metadata['executable_changed_during_run'] is False
                    and metadata['source']==metadata['source_after'],'Original matrix coverage or stable source identity differs')
                require(metadata['source']=={'head':B,'tree':TREE,'working_tree_status':'','source_sha256':source_digest,'source_files':source_files},
                    'Actual benchmark source120 identity differs')
                require(re.fullmatch('[0-9a-f]{64}',metadata['executable_sha256']) and metadata['executable_sha256']==metadata['executable_sha256_after'],
                    'Original executable before/after seal differs')
                fields=list(table[0]);require(fields[0]=='repeat' and fields[-2:]==['status','error'],'Original CSV schema differs')
                fields=fields[1:-2]
                plan=list(itertools.product(range(2),[256,1024,2048],[(1,0,1),(4,0,1),(3,2,1),(5,0,1),(5,0,3)],[1,2,4,6]))
                wall=[]
                for (repeat,size,solver,workers),record,row in zip(plan,raw_runs,table):
                    family,variant,substeps=solver;warm=240 if cohort=='idle' else 30
                    expected={'size':str(size),'scene':cohort,'family':str(family),'variant':str(variant),
                        'workers_requested':str(workers),'warm_ticks':str(warm),'measured_ticks':'180','wave_substeps':str(substeps)}
                    command=[metadata['executable'],str(size),cohort,str(family),str(variant),str(workers),str(warm),'180',str(substeps)]
                    require(record['command']==command and record['repeat']==repeat and record['status']=='PASS'
                        and record['error']=='' and type(record['returncode']) is int and record['returncode']==0 and record['stderr']=='',
                        'Original matched process/configuration failed')
                    require(math.isfinite(record['wall_seconds']) and 0<=record['wall_seconds']<=900,'Original900s process deadline exceeded')
                    parsed=list(csv.reader(io.StringIO(record['stdout'])));require(len(parsed)==1,'Original process stdout missing or duplicated')
                    values=runner.validate_row(fields,parsed[0],expected)
                    require(row=={'repeat':str(repeat),**values,'status':'PASS','error':''},'Raw process and retained CSV differ')
                    require(int(values['water_produced'])-int(values['water_consumed'])==int(values['water_final'])
                        and int(values['ledger_water_visible'])+int(values['ledger_water_overfill'])==int(values['water_final']),
                        'Actual retained scanned-water/ledger balances differ')
                    wall.append(record['wall_seconds'])
                with tempfile.TemporaryDirectory(prefix='completion005-wave-readback-') as directory:
                    target=Path(directory)/'matrix.csv';target.write_bytes(z.read('matrix.csv'));target.with_suffix('.metadata.json').write_bytes(z.read('matrix.metadata.json'))
                    old_argv=sys.argv;capture=io.StringIO()
                    try:
                        sys.argv=['summarise.py',str(target)]
                        with contextlib.redirect_stdout(capture):code=reducer.main()
                    finally:sys.argv=old_argv
                    require(code==0,'Original matrix summary rejected raw evidence')
                    summary_review=verify_retained_summary(capture.getvalue(),z.read('summary.md'))
                entry.update(matrix_rows=120,raw_processes_natural_zero_exit=120,measured_ticks_per_process=180,
                    warm_ticks_per_process=240 if cohort=='idle' else 30,source_inputs=120,
                    source_sha256=source_digest,executable_sha256=metadata['executable_sha256'],
                    executable_custody='Original producer seals before/after; executable bytes are not included in the original artifact',
                    conservation_rows=120,original_summary_review=summary_review,max_process_seconds=max(wall),
                    original_process_deadline_seconds=900,matrix_sha256=digest(z.read('matrix.csv')),
                    raw_processes_sha256=digest(z.read('matrix.runs.jsonl')))
                if cohort=='dam':
                    first=list(csv.reader(io.StringIO(raw_runs[0]['stdout'])))[0]
                    for field,bad in [('workers_requested','99'),('tick_p50_ms','nan'),('workers_observed','99')]:
                        changed=list(first);changed[fields.index(field)]=bad
                        try:runner.validate_row(fields,changed,{k:table[0][k] for k in expected})
                        except (ValueError,KeyError):report['adverse_reader_controls'].append({'control':field,'rejected':True})
                        else:raise ValueError('Original adverse row accepted '+field)
                    summary_raw=z.read('summary.md')
                    for label,changed in [('changed_source',summary_raw.replace(B.encode(),b'0'*40,1)),
                        ('changed_numeric_value',summary_raw.replace(b'180 measured ticks',b'181 measured ticks',1)),
                        ('extra_glyph_loss',summary_raw.replace(b'Source',b'\xef\xbf\xbdource',1)),
                        ('missing_summary',b''),('duplicated_summary',summary_raw+summary_raw)]:
                        require(changed!=summary_raw,'Adverse summary mutation did not apply')
                        try:verify_retained_summary(capture.getvalue(),changed)
                        except ValueError:report['adverse_reader_controls'].append({'control':label,'rejected':True})
                        else:raise ValueError('Adverse retained summary accepted '+label)
        report['cohorts'].append(entry)
    report.update(seven_current_source_cohorts='PASS',native_suite_executions=7,native_test_executions=238,
        windows_original_matrix_processes=480,measured_world_ticks=86400,warm_world_ticks=39600,
        exact_Windows_Makefile_checkout={'git_LF_sha256':makefile_git,'actual_registered_CRLF_sha256':source_files['Makefile'],
            'scope':'Only the named Makefile under original text=auto;119 compiler/harness inputs remain literal GitLF bytes. No generic normalization.'},
        remaining_original_run_failure={'job':148761093096,'artifact':16349030859,'status':'FAIL','scope':'Dated default-OFF pair, separately causally reconciled with bounded owner applicability approval'})
    path=EVIDENCE/'B-native-Wave-independent-replay.json';path.write_text(json.dumps(report,sort_keys=True,indent=2)+'\n')
    print(json.dumps({'cohorts':7,'native_test_executions':238,'matrix_processes':480,'status':'PASS','sha256':sha(path),'report':str(path)}))

if __name__=='__main__':main()
