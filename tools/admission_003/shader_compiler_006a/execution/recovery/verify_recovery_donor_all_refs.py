"""Verify all advertised recovery tips and the final binary patch against exact B.

The isolated object database borrows the existing store for B prerequisites.
To prevent that shared store from hiding missing supplied objects, every object
reachable only from ANY advertised commit must occur in the ORIGINAL bundle pack,
and every base appended when fixing a thin pack must be reachable from B.
"""
from pathlib import Path
import argparse,hashlib,json,os,re,subprocess,tempfile

p=argparse.ArgumentParser();p.add_argument('--repo',type=Path,required=True);p.add_argument('--baseline',required=True);p.add_argument('--commit',required=True);p.add_argument('--bundle',type=Path,required=True);p.add_argument('--patch',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
repo=a.repo.resolve();base=a.baseline;head=a.commit
# A -C argument does not override inherited Git directory/object/index selectors.
# Clear every Git-specific inherited variable, then set only explicit proof controls.
clean_env={key:value for key,value in os.environ.items() if not key.startswith('GIT_')}
clean_env.update({'GIT_NO_REPLACE_OBJECTS':'1','GIT_CONFIG_NOSYSTEM':'1','GIT_CONFIG_GLOBAL':os.devnull,'GIT_ATTR_NOSYSTEM':'1'})
assert re.fullmatch('[0-9a-f]{40}',base) and re.fullmatch('[0-9a-f]{40}',head)
sha=lambda b:hashlib.sha256(b).hexdigest()
def git(*args,root=repo,env=None,input=None):
 return subprocess.run(['git','-C',str(root),*args],input=input,stdout=subprocess.PIPE,stderr=subprocess.PIPE,env=clean_env if env is None else env,check=True).stdout
common=Path(git('rev-parse','--path-format=absolute','--git-common-dir').decode().strip())
grafts=common/'info/grafts'
assert not grafts.exists() or grafts.stat().st_size==0,'nonempty Git grafts are outside the exact commit-graph proof'
assert base=='cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
assert git('rev-parse',base+'^{tree}').decode().strip()=='907bb921f42375afae6b2b909019b5682c7a3ecc'
git('merge-base','--is-ancestor',base,head)
tree=git('rev-parse',head+'^{tree}').decode().strip()
bundle=a.bundle.read_bytes();header_end=bundle.index(b'\n\n')+2;header=bundle[:header_end].decode();lines=header.strip().splitlines()
assert lines[0] in ('# v2 git bundle','# v3 git bundle')
prerequisites=[];heads=[]
for line in lines[1:]:
 if line.startswith('@'):
  assert line=='@object-format=sha1',line
 elif line.startswith('-'):
  prerequisites.append(line[1:].split(' ',1)[0])
 else:
  identity,ref=line.split(' ',1);assert re.fullmatch('[0-9a-f]{40}',identity);heads.append({'commit':identity,'ref':ref})
assert prerequisites==[base],prerequisites
assert heads and any(x['commit']==head for x in heads),heads
assert len({x['ref'] for x in heads})==len(heads),heads
for advertised in heads:
 if advertised['ref']!='HEAD':
  git('check-ref-format',advertised['ref'])
 git('merge-base','--is-ancestor',base,advertised['commit'])
 advertised['tree']=git('rev-parse',advertised['commit']+'^{tree}').decode().strip()
 advertised['B_descendant']=True
pack=bundle[header_end:];assert pack[:4]==b'PACK' and int.from_bytes(pack[4:8],'big') in (2,3)
assert hashlib.sha1(pack[:-20]).digest()==pack[-20:]
original_object_count=int.from_bytes(pack[8:12],'big');original_payload_end=len(pack)-20
baseline_objects=set(line.split(b' ',1)[0].decode() for line in git('rev-list','--objects',base).splitlines())
required_new=set()
for advertised in heads:
 closure=set(line.split(b' ',1)[0].decode() for line in git('rev-list','--objects',advertised['commit'],'--not',base).splitlines())
 advertised['required_non_B_objects']=len(closure)
 required_new.update(closure)
patch=a.patch.read_bytes()
with tempfile.TemporaryDirectory(prefix='006a-recovery-verify-',dir=str(repo.parent)) as temp:
 isolated=Path(temp)/'recovered.git';subprocess.run(['git','init','--bare','--quiet',str(isolated)],check=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE,env=clean_env)
 (isolated/'objects/info/alternates').write_text(str(common/'objects')+'\n')
 git('update-ref','refs/heads/prerequisite-B',base,root=isolated)
 verify=git('bundle','verify',str(a.bundle.resolve()),root=isolated).decode()
 index_reply=git('index-pack','--stdin','--fix-thin','--strict',root=isolated,input=pack).decode().strip()
 match=re.search(r'([0-9a-f]{40})$',index_reply);assert match,index_reply
 pack_id=match[1];pack_path=isolated/'objects/pack'/('pack-'+pack_id+'.pack');idx=pack_path.with_suffix('.idx')
 fixed=pack_path.read_bytes()
 assert fixed[:8]==pack[:8] and fixed[12:original_payload_end]==pack[12:original_payload_end]
 assert hashlib.sha1(fixed[:-20]).digest()==fixed[-20:]
 inventory=git('verify-pack','-v',str(idx),root=isolated).decode()
 original_ids=set();appended_ids=set();entries=[]
 for line in inventory.splitlines():
  fields=line.split()
  if fields and re.fullmatch('[0-9a-f]{40}',fields[0]):
   assert len(fields) in (5,7),fields
   oid,kind,size,compressed,offset=fields[:5];offset=int(offset)
   (original_ids if offset<original_payload_end else appended_ids).add(oid)
   entries.append((oid,offset))
 assert len(original_ids)==original_object_count
 assert len(entries)==int.from_bytes(fixed[8:12],'big')
 assert len(entries)==len(original_ids|appended_ids)
 assert required_new <= original_ids,sorted(required_new-original_ids)
 assert appended_ids <= baseline_objects,sorted(appended_ids-baseline_objects)
 # Every advertised tip's objects are supplied by the original pack or declared B.
 for index,advertised in enumerate(heads):
  recovered_ref='refs/recovered/006a/'+str(index)
  git('update-ref',recovered_ref,advertised['commit'],root=isolated)
  assert git('rev-parse',recovered_ref+'^{tree}',root=isolated).decode().strip()==advertised['tree']
 git('update-ref','refs/heads/final-public-donor',head,root=isolated)
 assert git('rev-parse','refs/heads/final-public-donor^{tree}',root=isolated).decode().strip()==tree
 git('fsck','--connectivity-only','--no-reflogs',*sorted({x['commit'] for x in heads}),root=isolated)
 env=clean_env.copy();env['GIT_INDEX_FILE']=str(Path(temp)/'patch-index')
 git('read-tree',base,root=isolated,env=env)
 git('apply','--cached','--check','--binary',str(a.patch.resolve()),root=isolated,env=env)
 git('apply','--cached','--binary',str(a.patch.resolve()),root=isolated,env=env)
 reconstructed=git('write-tree',root=isolated,env=env).decode().strip();assert reconstructed==tree,(reconstructed,tree)
 report={'schema':'cybersand.006a.specialist2.recovery-donor-review.v2','baseline':base,'baseline_tree':'907bb921f42375afae6b2b909019b5682c7a3ecc','commit':head,'tree':tree,'git_environment':{'all_inherited_GIT_variables_cleared':True,'replacement_objects_disabled':True,'system_and_global_config_disabled':True,'nonempty_common_grafts_refused':True,'patch_index_explicitly_isolated':True},
  'bundle':{'path':str(a.bundle.resolve()),'bytes':len(bundle),'sha256':sha(bundle),'header':header,'prerequisites':prerequisites,'heads':heads,'all_advertised_tips_are_B_descendants':True,'final_public_commit_is_advertised':True,'distinct_advertised_commits':len({x['commit'] for x in heads}),'original_pack_objects':len(original_ids),'required_non_B_objects_union_of_all_advertised_tips':len(required_new),'all_required_new_objects_actually_present_in_original_supplied_pack':True,'thin_bases_appended':len(appended_ids),'all_appended_bases_reachable_from_B':True,'strict_index_pack_and_verify_pack':True,'original_pack_payload_preserved_by_thin_fix':True,'all_advertised_tip_connectivity_verified':True},
  'binary_patch':{'path':str(a.patch.resolve()),'bytes':len(patch),'sha256':sha(patch),'isolated_cached_apply_check_passed':True,'isolated_cached_apply_passed':True,'reconstructed_tree':reconstructed,'exact_selected_tree':True},
  'verification_boundary':"Fresh isolated object database and index borrowed existing objects read-only. Explicit original-pack coverage of the union of every advertised tip's required non-B objects and B-only external delta bases prevents that shared store from concealing an incomplete donor. No shared branch/index/worktree mutation and no runtime execution.",
  'result':'ALL_ADVERTISED_TIPS_AND_FINAL_PATCH_EXACT_B_RECOVERY_VERIFIED'}
a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'receipt':str(a.output),'sha256':sha(a.output.read_bytes()),'commit':head,'tree':tree,'new_objects':len(required_new),'bundle_sha256':sha(bundle),'patch_sha256':sha(patch),'result':report['result']},indent=2))
