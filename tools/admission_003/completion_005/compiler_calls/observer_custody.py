#!/usr/bin/env python3
"""Authenticate every external observer source against its immutable Git commit."""
from __future__ import annotations
import argparse,hashlib,json,os,re,subprocess
from pathlib import Path
FILES=('observe_compiler_calls.cpp','run_observed_main.py','read_compiler_events.py','calibrate_compiler_calls.py','observer_custody.py','test_compiler_events.py','DECISION.md')
PREFIX='tools/admission_003/completion_005/compiler_calls/'
PARENT='325afcd413bd47b105d587008f2564b53578319e'
OBSERVER_PARENT='9646e2f908838eb5c267487d175f1047e1802ef3'
WORKFLOW='.github/workflows/admission-003-completion-005-compiler-calls.yml'
def verify(root:Path):
    commit=os.environ.get('COMPLETION005_OBSERVER_SOURCE','')
    if not re.fullmatch('[0-9a-f]{40}',commit):raise ValueError('Exact immutable observer commit missing')
    def git(*args):return subprocess.check_output(['git','-C',str(root),*args],timeout=30)
    if git('rev-parse',commit+'^').decode().strip()!=OBSERVER_PARENT:raise ValueError('Observer predecessor differs from retained original diagnostic')
    paths=set(git('diff','--name-only',PARENT,commit).decode().splitlines())
    if paths!={PREFIX+n for n in FILES}|{WORKFLOW}:raise ValueError('Observer changes exceed exact diagnostic frontier')
    members={}
    for name in FILES:
        raw=(Path(__file__).parent/name).read_bytes()
        if raw!=git('show',commit+':'+PREFIX+name):raise ValueError('External observer source changed: '+name)
        members[name]={'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest()}
    return {'observer_commit':commit,'observer_tree':git('rev-parse',commit+'^{tree}').decode().strip(),'application_commit':PARENT,'observer_predecessor':OBSERVER_PARENT,'source_files':members,'workflow_sha256':hashlib.sha256(git('show',commit+':'+WORKFLOW)).hexdigest()}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--root',required=True,type=Path);p.add_argument('--output',required=True,type=Path);a=p.parse_args();r=verify(a.root.resolve());a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps({'status':'PASS exact external observer source','files':len(r['source_files'])}));return 0
if __name__=='__main__':raise SystemExit(main())
