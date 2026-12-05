#!/usr/bin/env python3
"""Verify archived local implementation identities; optionally restore commit objects.

The connected Git-data publisher preserves each exact tree and ordered parent
graph but regenerates commit metadata. This archive retains the original raw
Git commit bytes. Default operation is read-only. --write adds those verified
objects to the selected repository without moving refs or touching its checkout.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess


def require(ok, message):
    if not ok:
        raise ValueError(message)


def git(repository, *args, data=None):
    return subprocess.check_output(['git','-C',str(repository),*args],input=data,
                                   stderr=subprocess.PIPE,timeout=60)


def verify(archive, repository, write=False):
    require(archive.get('schema')=='cybersand.m5.exact-local-commit-archive.v1','Unknown archive schema')
    records=archive.get('commits',[])
    require(isinstance(records,list) and records,'Empty commit archive')
    seen=set();mapping={row['local_commit']:row['published_commit'] for row in records}
    payloads=[]
    for row in records:
        local=row['local_commit'];published=row['published_commit'];tree=row['tree']
        require(all(isinstance(x,str) and re.fullmatch('[0-9a-f]{40}',x)
                    for x in [local,published,tree,*row['parents']]),'Malformed object identity')
        require(local not in seen,'Duplicate original commit')
        raw=row['raw_commit'].encode('utf-8')
        actual=hashlib.sha1(b'commit '+str(len(raw)).encode()+b'\0'+raw).hexdigest()
        require(actual==local,'Original raw commit hash differs: '+local)
        header=raw.split(b'\n\n',1)[0].decode('utf-8').splitlines()
        require(header[0]=='tree '+tree and
                [line.split(' ',1)[1] for line in header if line.startswith('parent ')]==row['parents'],
                'Archived tree or ordered parent metadata differs: '+local)
        git(repository,'cat-file','-e',tree+'^{tree}')
        for parent in row['parents']:
            if parent in mapping:
                require(parent in seen,'Commit archive is not topologically ordered')
            else:
                git(repository,'cat-file','-e',parent+'^{commit}')
        seen.add(local);payloads.append((local,raw))
    require(archive['covered_local_head'] in seen and
            mapping[archive['covered_local_head']]==archive['covered_published_head'],
            'Covered checkpoint is absent or mapped differently')
    if write:
        for local,raw in payloads:
            require(git(repository,'hash-object','-t','commit','-w','--stdin',data=raw).decode().strip()==local,
                    'Restored commit identity changed')
    return {'ok':True,'raw_commits_verified':len(payloads),'trees_and_external_parents_present':True,
            'objects_written':write,'refs_changed':False,'checkout_changed':False,
            'covered_local_head':archive['covered_local_head'],
            'covered_published_head':archive['covered_published_head']}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive',type=Path)
    parser.add_argument('--repository',type=Path,default=Path.cwd())
    parser.add_argument('--write',action='store_true')
    args=parser.parse_args()
    print(json.dumps(verify(json.loads(args.archive.read_text()),args.repository,args.write),indent=2))


if __name__=='__main__':
    main()
