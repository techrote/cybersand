"""Strict J3 adjudication: the rendered endpoint must join accepted native pose."""
from math import isfinite
def score_lift(d):
 def number(x):
  return type(x) in (int,float) and isfinite(x)
 def need(c,reason):
  if not c:raise ValueError(reason)
 def pose(a):
  return [a[k] for k in ('x','y','rotation')]
 def identity(a):
  return tuple(a[k] for k in ('id','generation','body_generation','rid'))
 def triple(v):
  return type(v) is list and len(v)==3 and all(number(x) for x in v)
 try:
  need(d.get('classification')=='RECORDED_NOT_ADJUDICATED','not complete recorded route')
  rows=d['post']; need(len(rows)==40,'original 40 accepted intervals missing')
  expected=[(x,x['solver'],x['tick'],x['interval']) for x in rows]
  need(d['post_segments']==8,'not original eight-segment route')
  for i,(r,stamp,tick,q) in enumerate(expected):
   need(r['stop']=={} and q['accepted'] is True and q['reason']=='interval_completed' and q['physics_step_after']==stamp and q['physics_step_before']==stamp-8 and q['native_tick_after']==tick and q['native_tick_before']==tick-1 and q['segments_requested']==8 and q['consumed_delta']==q['native_consumed_delta']==1/60,'outer frontier unaccepted or inconsistent')
   if i:need(expected[i-1][1]+8==stamp and expected[i-1][2]+1==tick,'outer solver gap')
  need(d['last']['stop']=={} and d['last']['solver']==rows[-1]['solver'] and d['last']['interval']==rows[-1]['interval'],'terminal accepted frontier inconsistent')
  ids=d['ids']; owners={k:identity(rows[0][k]) for k in ('cargo','receiver')}
  for k,(owner,gen,bgen,rid) in owners.items():
   need(type(owner) is int and owner==ids[k] and type(gen) is int and gen>0 and type(bgen) is int and bgen>0 and str(rid).isdecimal() and int(rid)>0,'owner identity missing')
  need(owners['cargo'][0]!=owners['receiver'][0] and owners['cargo'][3]!=owners['receiver'][3],'duplicate owner or RID')
  census=[d[k] for k in ('census_after_release','census_fork','census_end')]
  for c in census:
   need(c['motion_unique'] is True and all(type(c[k]) is int and c[k]>=0 for k in ('world_redbrick','body_redbrick','chips','grip','motion')) and c['world_redbrick']>0 and c['motion']>0,'incomplete custody census')
  need(len({(c['world_redbrick'],c['body_redbrick'],c['chips'],c['grip']) for c in census})==1,'inventory changed')
  lo,hi=rows[2]['solver'],rows[-1]['solver']
  native=[x for x in d['witness'] if x['phase']=='native' and lo<=x['solver']<=hi]
  need([x['solver'] for x in native]==list(range(lo,hi+1)),'native trace missing/duplicate/gapped')
  need(all(x.get('receipt_reason') in ('native_segment_committed','native_segment_response_committed') and triple(x.get('c_pose')) and triple(x.get('r_pose')) and type(x.get('responses')) is list for x in native),'accepted native pose and receipt required')
  motion={}
  for m in d['motion_trace']:
   if m['phase']!='native' or not lo<=m['solver_step']<=hi:continue
   key=(m['solver_step'],m['id'])
   need(key not in motion,'duplicate backend native motion sample')
   motion[key]=m
  need(len(motion)==len(native)*2,'native motion cohort incomplete')
  for x in native:
   for k,field in (('cargo','c_pose'),('receiver','r_pose')):
    m=motion[(x['solver'],owners[k][0])]
    need(m['rid']==owners[k][3] and m['interval']==x['interval'] and m['segment']==x['segment']
       and triple(pose(m)) and pose(m)==x[field] and all(number(m[z]) for z in ('vx','vy','omega')),
       'native observer and accepted motion trace disagree')
  by={x['solver']:x for x in native}; violations=[]; rewinds=0
  for r,stamp,tick,_q in expected[2:]:
   x=by[stamp]
   need(x['tick']==tick-1 and x['segment']==8,'native pose stamp mismatch')
   for k,field in (('cargo','c_pose'),('receiver','r_pose')):
    need(identity(r[k])==owners[k] and triple(pose(r[k])) and x[field]==pose(r[k]),'native and outer pose/identity disagree')
  for x in native[1:]:
   need(number(x['gap']) and type(x['rubble_cells']) is int and type(x['direct_contacts']) is int and len(x['direct_impulse'])==2 and all(number(v) for v in x['direct_impulse']),'missing finite native custody/clearance')
   if x['direct_contacts']!=0 or max(map(abs,x['direct_impulse']))>1e-6 or x['gap']<.5 or x['rubble_cells']<1:violations.append(x['solver'])
   rewinds+=sum(q['id'] in ids.values() and q['rewind'] is True for q in x['responses'])
  dc=native[-1]['c_pose'][1]-native[0]['c_pose'][1]
  dr=native[-1]['r_pose'][1]-native[0]['r_pose'][1]
  coupled=d['coupling_final']['mode']==1
  passed=coupled and dr<=-1 and dc<0 and abs(dc-dr)<=1.5 and not violations
  return {'result':'PASS_J3' if passed else 'FAIL_J3','accepted':len(rows),'cargo_dy':dc,'receiver_dy':dr,'co_lift_delta':abs(dc-dr),'whole_custody':True,'native_window':[lo+1,hi],'native_rows':len(native)-1,
      'same_stamp_pose_joins':38,'motion_violations':violations,'named_rewind_receipts':rewinds,'mode_after':d['coupling_final']['mode']}
 except (KeyError,ValueError,IndexError,TypeError,OverflowError) as e:
  return {'result':'HOLD_UNVERIFIED_J3','reason':str(e)}
