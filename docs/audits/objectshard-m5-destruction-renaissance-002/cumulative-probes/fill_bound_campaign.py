#!/usr/bin/env python3
"""Execute the unchanged fill assertions against current and frozen catalogues."""
import argparse
import hashlib
import json
from pathlib import Path
import resource
import subprocess
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--root',type=Path,required=True)
parser.add_argument('--overlays',type=Path,required=True)
parser.add_argument('--output',type=Path,required=True)
parser.add_argument('--expect-fixed',action='store_true')
args=parser.parse_args();root=args.root.resolve();out=args.output.resolve();out.mkdir(exist_ok=False)
resource.setrlimit(resource.RLIMIT_CORE,(0,0))
def sha(path):
    with Path(path).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
report={'schema':'cybersand.m5.catalogue-fill-bound.v1','ok':False,
    'source':subprocess.check_output(['git','rev-parse','HEAD'],cwd=root,text=True).strip(),
    'planner_sha256':sha(root/'native/include/cybersand/paint_fill_planner.hpp'),
    'original_test_sha256':sha(root/'native/tests/test_paint_fill_planner.cpp'),
    'compiler':subprocess.check_output(['/usr/bin/g++','--version'],text=True).splitlines()[0],
    'assertions_enabled':True,'expected_fixed':args.expect_fixed,'variants':[]}
try:
    for name in ['current','catalogue_only','catalogue_and_capabilities']:
        include=args.overlays.resolve()/name/'include'
        command=['/usr/bin/g++','-std=c++20','-O2','-Wall','-Wextra','-Werror',
            '-I'+str(include),'-I'+str(root/'native/include'),
            str(root/'native/tests/test_paint_fill_planner.cpp'),'-o',str(out/name)]
        compile_log=out/(name+'-compile.log')
        with compile_log.open('wb') as stream:
            compiled=subprocess.run(command,cwd=root,stdout=stream,stderr=subprocess.STDOUT,timeout=120)
        assert compiled.returncode==0,compile_log
        run_log=out/(name+'-run.log')
        with run_log.open('wb') as stream:
            run=subprocess.run([str(out/name)],cwd=root,stdout=stream,stderr=subprocess.STDOUT,timeout=60)
        expected=0 if args.expect_fixed or name=='current' else -6
        row={'variant':name,'compile_command':command,'compile_exit':compiled.returncode,
            'run_exit':run.returncode,'expected_exit':expected,'runtime_assertions':'PASS' if run.returncode==0 else 'FAIL',
            'binary_sha256':sha(out/name),'compile_log_sha256':sha(compile_log),
            'run_log_sha256':sha(run_log),'run_log':run_log.read_text()}
        report['variants'].append(row)
        assert run.returncode==expected,(name,run.returncode,expected)
    report['ok']=True
finally:
    (out/'report.json').write_text(json.dumps(report,indent=2,sort_keys=True)+'\n')
    print(json.dumps({'ok':report['ok'],'expected_fixed':args.expect_fixed,
        'variants':[{k:v[k] for k in ['variant','compile_exit','run_exit','runtime_assertions']} for v in report['variants']]}))
