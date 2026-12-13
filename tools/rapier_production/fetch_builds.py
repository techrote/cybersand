#!/usr/bin/env python3
"""Acquire pinned original Actions archives and preserve their exact custody."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path, PurePosixPath
import urllib.parse
import urllib.request
import zipfile
import run_candidate_adversarial as admission

API = 'https://api.github.com/repos/techrote/cybersand'


class Redirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, new_url):
        admission.require(urllib.parse.urlparse(new_url).scheme=='https','Artifact redirect must retain HTTPS')
        result = super().redirect_request(request,fp,code,message,headers,new_url)
        if urllib.parse.urlparse(request.full_url).netloc != urllib.parse.urlparse(new_url).netloc:
            result.remove_header('Authorization')
        return result


def request(url):
    headers = {'Accept':'application/vnd.github+json','X-GitHub-Api-Version':'2022-11-28'}
    token = os.environ.get('GITHUB_TOKEN')
    if token: headers['Authorization'] = 'Bearer '+token
    return urllib.request.build_opener(Redirect()).open(urllib.request.Request(url,headers=headers),timeout=120)


def metadata(row, actual):
    admission.require(actual.get('id')==row['artifact_id'] and actual.get('name')==row['artifact_name']
        and actual.get('expired') is False and actual.get('digest')=='sha256:'+row['zip_sha256'],
        'Pinned archive metadata differs')
    run = actual.get('workflow_run',{})
    admission.require(run.get('id')==row['run_id'] and run.get('head_sha')==row['source'],
        'Pinned archive source or run differs')


def extract(archive, destination):
    with zipfile.ZipFile(archive) as bundle:
        names = set()
        size = 0
        for item in bundle.infolist():
            path = PurePosixPath(item.filename)
            admission.require(not path.is_absolute() and '..' not in path.parts and '\\' not in item.filename
                and ':' not in item.filename and path.as_posix()==item.filename.rstrip('/'), 'Nonlocal archive entry')
            key = item.filename.rstrip('/').casefold()
            admission.require(key not in names and ((item.external_attr>>16)&0o170000)!=0o120000,
                              'Duplicate or linked archive entry')
            names.add(key); size += item.file_size
        admission.require(size<=1024*1024*1024 and bundle.testzip() is None,'Archive bounds or CRC failure')
        bundle.extractall(destination)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--selection',type=Path,required=True)
    p.add_argument('--platform',choices=['linux','windows'],required=True)
    p.add_argument('--output',type=Path,required=True)
    a = p.parse_args()
    selection = admission.strict_json(a.selection)
    admission.require(selection.get('schema')=='cybersand.rapier-production.runtime-selection.v1','Runtime selection schema')
    rows = selection['platforms'][a.platform]
    admission.require(set(rows)=={'backend','native'},'Both independently built runtimes are required')
    out = a.output.resolve(); out.mkdir(parents=True,exist_ok=False)
    receipt = {'schema':'cybersand.rapier-production.artifact-acquisition.v1','ok':False,
        'selection_sha256':admission.digest(a.selection),'platform':a.platform,'archives':{}}
    def save(): (out/'artifact-custody.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
    try:
        save()
        for kind,row in rows.items():
            admission.require(type(row['artifact_id']) is int and type(row['run_id']) is int
                and admission.SHA1.fullmatch(row['source']) and admission.SHA256.fullmatch(row['zip_sha256']),
                'Malformed exact archive selection')
            endpoint = API+'/actions/artifacts/'+str(row['artifact_id'])
            with request(endpoint) as response: actual = json.load(response)
            metadata(row,actual)
            archive = out/(kind+'-original.zip')
            with request(endpoint+'/zip') as response, archive.open('xb') as stream:
                total = 0
                while chunk := response.read(1024*1024):
                    total += len(chunk)
                    admission.require(total<=512*1024*1024,'Archive download exceeds bound')
                    stream.write(chunk)
            admission.require(archive.stat().st_size==actual['size_in_bytes']
                and admission.digest(archive)==row['zip_sha256'],'Original archive hash or size differs')
            extract(archive,out/kind)
            receipt['archives'][kind] = {**row,'metadata':actual,'zip':archive.name,
                'files_sha256':{f.relative_to(out/kind).as_posix():admission.digest(f)
                    for f in sorted((out/kind).rglob('*')) if f.is_file()}}
            save()
        receipt['ok'] = True; save()
    except BaseException as error:
        receipt['error'] = type(error).__name__+': '+str(error); save(); raise
    print(json.dumps({'ok':True,'platform':a.platform,'artifacts':{k:v['artifact_id'] for k,v in rows.items()}}))


if __name__=='__main__': main()
