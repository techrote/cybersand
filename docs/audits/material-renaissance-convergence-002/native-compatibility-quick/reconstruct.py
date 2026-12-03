#!/usr/bin/env python3
"""Reconstruct authenticated auxiliary native evidence into a new directory."""
from pathlib import Path,PurePosixPath
import argparse,hashlib,io,json,tarfile
root=Path(__file__).resolve().parent
p=argparse.ArgumentParser(description=__doc__);p.add_argument('output',type=Path);args=p.parse_args()
target=args.output.resolve()
if target.exists():raise ValueError('Output must not already exist')
manifest=json.loads((root/'parts.json').read_text());inventory=json.loads((root/'inventory.json').read_text())['files']
parts=[]
for row in manifest['parts']:
 name=Path(row['path'])
 if name.name!=row['path']:raise ValueError('Unsafe part path')
 data=(root/name).read_bytes()
 if len(data)!=row['bytes'] or hashlib.sha256(data).hexdigest()!=row['sha256']:raise ValueError('Part identity differs: '+str(name))
 parts.append(data)
archive=b''.join(parts)
if len(archive)!=manifest['bytes'] or hashlib.sha256(archive).hexdigest()!=manifest['sha256']:raise ValueError('Archive identity differs')
with tarfile.open(fileobj=io.BytesIO(archive),mode='r:gz') as tar:
 members=tar.getmembers();names=[x.name for x in members]
 if len(names)!=len(set(names)) or set(names)!=set(inventory):raise ValueError('Exact member inventory differs')
 for member in members:
  path=PurePosixPath(member.name)
  if not member.isfile() or path.is_absolute() or '..' in path.parts:raise ValueError('Unsafe member')
  data=tar.extractfile(member).read();row=inventory[member.name]
  if len(data)!=row['bytes'] or hashlib.sha256(data).hexdigest()!=row['sha256']:raise ValueError('Member identity differs: '+member.name)
 target.mkdir(parents=True)
 tar.extractall(target,filter='data')
print(json.dumps({'status':'verified','files':len(inventory),'archive_sha256':manifest['sha256'],'output':str(target)}))
