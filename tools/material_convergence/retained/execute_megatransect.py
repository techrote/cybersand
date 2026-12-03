from pathlib import Path
import gzip,json,shutil,subprocess,sys,time
ROOT=Path(__file__).parent;OUT=ROOT/'megatransect-renewal'
RAW=Path('/tmp/cybersand-mrc002/richness-raw/megatransect')
BIN=Path('/tmp/cybersand-mrc002/richness-binaries/megatransect')
sys.path.insert(0,'/tmp/cybersand-mrc002/lane-material-custody/tools/megaflora_performance')
import compare,preservation

def literal(left,right):
 while True:
  a,b=left.read(1048576),right.read(1048576)
  if a!=b:return False
  if not a:return True

def seal(path,target):
 size=path.stat().st_size;digest=compare.digest(path)
 with path.open('rb') as source,target.open('xb') as raw:
  with gzip.GzipFile(filename='',mode='wb',fileobj=raw,mtime=0,compresslevel=6) as zipped:shutil.copyfileobj(source,zipped,1048576)
 with path.open('rb') as source,gzip.open(target,'rb') as restored:assert literal(source,restored)
 row=dict(bytes=size,sha256=digest,retained_as=target.name,retained_sha256=compare.digest(target))
 path.unlink();return row

def main():
 prep=json.loads((OUT/'preparation.json').read_text());assert prep['status']=='ready'
 assert compare.digest(OUT/'apparatus.cpp')==prep['observer_sha256']
 assert compare.digest(OUT/'authored.rects')==prep['recipe_sha256']
 assert not (OUT/'report.json').exists()
 report=dict(schema='cybersand.material-convergence.megatransect-renewal.v2',status='running',preparation=prep,
  supervisor_sha256=compare.digest(Path(__file__)),processes={},observations={},inventories={},physical_owner_acceptance=False,
  process_watchdog_seconds=1800,capture_acknowledgement_watchdog_seconds=60,
  timing_scope='Read-only observations make process/native durations diagnostic; original gallery driver has no600-second native budget',
  prior_attempt='Previous transient control received SIGKILL after167.279s; temporary payloads were lost in executor reset. This is a full fresh execution.')
 ticks=prep['capture_ticks'];current=None
 def save():compare.write(OUT/'report.json',report)
 save()
 try:
  for role in ('control','candidate'):
   binary=BIN/('gallery-'+role);assert compare.digest(binary)==prep['builds'][role]['binary_sha256']
   raw=RAW/role;raw.mkdir(parents=True,exist_ok=False)
   kept=OUT/role;kept.mkdir(exist_ok=False);inventory={};log=OUT/(role+'.log')
   command=[str(binary),str(OUT/'authored.rects'),'16384',str(raw),'4']
   row=dict(command=command,status='running',timeout_seconds=1800);report['processes'][role]=row
   start=time.monotonic()
   with log.open('w') as stream:
    current=subprocess.Popen(command,cwd=OUT,stdout=stream,stderr=subprocess.STDOUT)
    row['pid']=current.pid;save();print('START',role,current.pid,flush=True)
    while True:
     for ready in sorted(raw.glob('*.ready')):
      assert ready.read_text()=='CAPTURE_READY_1\n';stem=ready.stem
      assert int(stem.split('-')[1]) in ticks
      assert not any(stem+s in inventory for s in ('.cells','.cyps','.ppm'))
      assert (raw/(stem+'.cells')).stat().st_size==13+8192*1024*6
      for suffix in ('.ppm','.cells','.cyps'):
       path=raw/(stem+suffix);inventory[path.name]=seal(path,kept/(path.name+'.gz'))
      compare.write(kept/'snapshot-inventory.json',inventory);report['inventories'][role]=inventory;save()
      ready.unlink();(raw/(stem+'.sealed')).write_text('exact bytes retained\n')
      print('SEALED',role,stem,flush=True)
     code=current.poll()
     if code is not None:break
     if time.monotonic()-start>1800:current.kill();current.wait();code=124;row['timed_out']=True;break
     time.sleep(.05)
   row.update(returncode=code,natural_exit=code==0,wall_seconds=time.monotonic()-start,log_sha256=compare.digest(log),status='passed' if code==0 else 'failed');save()
   if code:raise ValueError('Original Megatransect process failed: '+role)
   expected={('tick-000000' if t==0 else 'tick-'+str(t))+s for t in ticks for s in ('.ppm','.cells','.cyps')}
   assert set(inventory)==expected
   censuses=[];result=None
   for line in log.read_text().splitlines():
    if line.startswith('MEGAFLORA_GALLERY_CENSUS '):censuses.append(json.loads(line.split(' ',1)[1]))
    if line.startswith('MEGAFLORA_GALLERY_RESULT '):assert result is None;result=json.loads(line.split(' ',1)[1])
   assert [r['tick'] for r in censuses]==ticks and result and not result['failed']
   assert result['ticks']==16384 and result['configured_workers']==result['observed_workers']==4
   assert sum(censuses[0]['species'])==71 and sum(censuses[-1]['species'])==354445
   assert censuses[-1]['content_hash']=='5a7d77aa9e708132'
   assert all(r['water_quantity']==censuses[0]['water_quantity'] for r in censuses)
   report['observations'][role]=dict(censuses=censuses,result=result);save();print('COMPLETE',role,row['wall_seconds'],flush=True)
  comparison=preservation.compare_captures(OUT/'control',OUT/'candidate');assert comparison['snapshot_files']==21
  differences=[]
  for a,b in zip(report['observations']['control']['censuses'],report['observations']['candidate']['censuses']):
   for key in sorted(set(a)|set(b)):
    if key!='owned_storage_estimate_bytes' and a.get(key)!=b.get(key):differences.append(dict(tick=a['tick'],field=key,control=a.get(key),candidate=b.get(key)))
  for key in ('ticks','configured_workers','observed_workers','visited_cells','late_visited_cells','failed'):
   if report['observations']['control']['result'][key]!=report['observations']['candidate']['result'][key]:differences.append(dict(execution_field=key))
  report.update(comparison=comparison,complete_census_pairs=7,census_differences=differences,
   excluded_derived_census_field='owned_storage_estimate_bytes',status='passed' if comparison['passed'] and not differences else 'failed')
  if report['status']!='passed':raise ValueError('Original Megatransect exact state differs')
 except BaseException as error:
  if current is not None and current.poll() is None:current.kill();current.wait()
  report.update(status='failed',error=str(error),error_type=type(error).__name__);raise
 finally:save()
 print('MEGATRANSECT_RENEWAL',report['status'],flush=True)
if __name__=='__main__':main()
