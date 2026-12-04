#!/usr/bin/env python3
"""Scientific development figures from the retained matched raw receipts."""
from pathlib import Path
import csv,gzip,hashlib,json,statistics
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
out=Path(__file__).resolve().parent
series=[('Original → A1','a1-development-abba'),('A1 → A2','a2-development-abba'),
 ('A2 → A3a','a3-development-abba'),('A3a → A3b','a3b-development-abba'),
 ('A3a → A4','a4-development-abba'),('A4 → A5','a5-development-abba')]
labels=[];forest=[];fungal=[]
for label,directory in series:
 rows=json.loads((out/'campaigns'/directory/'results.json').read_text())
 labels.append(label)
 for case,values in [('botanical-forest-512x512',forest),('botanical-fungal-512x512',fungal)]:
  r=[x for x in rows if x['case']==case];variants=list(dict.fromkeys(x['variant'] for x in r))
  times=[statistics.mean(x['summary']['active_native_seconds'] for x in r if x['variant']==variant) for variant in variants]
  values.append(times[0]/times[1])
plt.rcParams.update({'font.family':'DejaVu Sans','font.size':10,'svg.hashsalt':'cybersand-megaflora-development'})
fig,ax=plt.subplots(figsize=(10,5.6),layout='constrained')
x=list(range(len(labels)));width=.36
ax.bar([i-width/2 for i in x],[v-1 for v in forest],width,bottom=1,label='Forest 512×512',color='#206b9e')
ax.bar([i+width/2 for i in x],[v-1 for v in fungal],width,bottom=1,label='Fungal 512×512',color='#7b4f9d')
ax.axhline(1,color='#333333',linewidth=1)
ax.set_ylim(.85,1.38);ax.set_xticks(x,labels)
ax.set_ylabel('Active native speed ratio (first / second)')
ax.set_title('Matched incremental botanical observations\nEach group is a separate ABBA on a shared development host',loc='left',fontweight='bold')
for i,(a,b) in enumerate(zip(forest,fungal)):
 ax.text(i-width/2,a+(.009 if a>=1 else -.018),f'{a:.3f}×',ha='center',fontsize=9)
 ax.text(i+width/2,b+(.009 if b>=1 else -.018),f'{b:.3f}×',ha='center',fontsize=9)
ax.legend(loc='upper right',frameon=False)
ax.spines[['top','right']].set_visible(False);ax.grid(axis='y',alpha=.2);ax.set_axisbelow(True)
fig.supxlabel('Two runs per variant; complete original tick windows. Ratios must not be multiplied into a final claim.',fontsize=9)
fig.savefig(out/'incremental-active.svg',metadata={'Date':None})
fig.savefig(out/'incremental-active.png',dpi=180)
plt.close(fig)
rows=json.loads((out/'campaigns/a1-census-observation/results.json').read_text())
census={r['case']:r['census']['counts'] for r in rows if 'census' in r}
fig,ax=plt.subplots(figsize=(10,4.5),layout='constrained')
names=['Fungal 512×512','Forest 512×512'];data=[census['botanical-fungal-512x512'],census['botanical-forest-512x512']]
noops=[c['planned_no_op_calls']/c['visits']*100 for c in data]
unfunded=[c['zero_credit_no_donor']/c['visits']*100 for c in data]
other=[100-a-b for a,b in zip(noops,unfunded)]
ax.barh(names,noops,label='Planned calls with no writes',color='#206b9e')
ax.barh(names,unfunded,left=noops,label='Unfunded / no-donor path',color='#64a88a')
ax.barh(names,other,left=[a+b for a,b in zip(noops,unfunded)],label='Other visits',color='#ca9655')
for i,(a,b) in enumerate(zip(noops,unfunded)):
 ax.text(a/2,i,f'{a:.1f}%',ha='center',va='center',color='white',fontweight='bold')
 ax.text(a+b/2,i,f'{b:.1f}%',ha='center',va='center',fontweight='bold')
ax.set_xlim(0,100);ax.set_xlabel('Percentage of botanical kernel visits')
ax.set_title('Most observed kernel work reaches a no-op or an unfunded return\nCompile-time optional A1 census; count evidence, not production timing',loc='left',fontweight='bold')
ax.legend(loc='lower center',bbox_to_anchor=(.5,-.28),ncol=3,frameon=False,fontsize=9)
ax.spines[['top','right']].set_visible(False)
fig.supxlabel('The unfunded path may preserve an Anchor establishment marker; it is not an unconditional no-write count.',fontsize=9)
fig.savefig(out/'botanical-work-census.svg',metadata={'Date':None})
fig.savefig(out/'botanical-work-census.png',dpi=180)
plt.close(fig)

# Direct original-to-final comparison is a distinct campaign. Do not multiply
# the independent incremental ratios above into a fabricated cumulative claim.
direct=out/'campaigns/a5-original-development-abba'
rows=json.loads((direct/'results.json').read_text())
cases=[('botanical-forest-512x512','Forest 512×512',47847,32768),
       ('botanical-fungal-512x512','Fungal 512×512',8323,8192)]
colors={'original':'#7d536e','a5':'#176b9d'}
fig,axes=plt.subplots(1,2,figsize=(10.5,5),layout='constrained')
for ax,(case,label,population,ticks) in zip(axes,cases):
 selected=[row for row in rows if row['case']==case]
 values={variant:[row['summary']['active_native_seconds'] for row in selected
                  if row['variant']==variant] for variant in colors}
 means={variant:statistics.mean(times) for variant,times in values.items()}
 for x,(variant,times) in enumerate(values.items()):
  ax.bar(x,means[variant],color=colors[variant],width=.6,alpha=.83)
  ax.plot([x-.09,x+.09],times,'o',color='#202020',markersize=5,zorder=3)
  ax.text(x,max(times)+max(means.values())*.06,f'{means[variant]:.3f} s',ha='center',fontsize=11)
 ax.set_xticks([0,1],['Original','A5 kernel'])
 ax.set_ylim(0,max(max(v) for v in values.values())*1.23)
 ax.set_title(f'{label} — {means["original"]/means["a5"]:.3f}×\n{population:,} botanical cells; {ticks:,} ticks',loc='left',fontsize=11)
 ax.set_ylabel('Active native seconds, mean of two runs')
 ax.spines[['top','right']].set_visible(False);ax.grid(axis='y',alpha=.2);ax.set_axisbelow(True)
fig.suptitle('Direct original → A5: same observed biological work',x=.02,ha='left',fontweight='bold')
fig.supxlabel('One-worker ABBA, shared development host. Dots are individual runs, not confidence intervals.\nCounters off; this A5-only comparison excludes the separate B1 epoch-clear mechanism.',fontsize=9)
fig.savefig(out/'final-direct-active.svg',metadata={'Date':None})
fig.savefig(out/'final-direct-active.png',dpi=180)
plt.close(fig)

# Tail curves include every zero-visit tick, including expensive epoch wraps.
# The complementary empirical distribution keeps rare retained spikes visible.
fig,axes=plt.subplots(1,2,figsize=(10.5,5.3),layout='constrained')
for ax,(case,label,population,ticks) in zip(axes,cases):
 maxima=[]
 for variant in colors:
  paths=sorted(direct.glob(case+'-*'+variant+'/'+case+'/ticks.csv.gz'))
  for repeat,path in enumerate(paths,1):
   with gzip.open(path,'rt',newline='') as stream:
    rest=[row for row in csv.DictReader(stream) if int(row['visited_cells'])==0]
   values=sorted(int(row['native_ns'])/1e6 for row in rest)
   fractions=[(len(values)-i)/len(values) for i in range(len(values))]
   ax.plot(values,fractions,color=colors[variant],linestyle='-' if repeat==1 else '--',
           linewidth=1.4,label=f'{"Original" if variant=="original" else "A5"} run {repeat}')
   if variant=='a5':
    maxima.append(max(rest,key=lambda row:int(row['native_ns'])))
 ax.set_xscale('log');ax.set_yscale('log')
 ax.set_xlabel('Native duration per zero-visit tick (ms)')
 ax.set_ylabel('Fraction of rest ticks at or above duration')
 ax.set_title(label,loc='left',fontweight='bold')
 ax.spines[['top','right']].set_visible(False);ax.grid(alpha=.2)
 worst=max(maxima,key=lambda row:int(row['native_ns']))
 ax.text(.04,.05,f'A5 maximum: {int(worst["native_ns"])/1e6:.3f} ms\ntick {int(worst["tick"]):,}; {worst["scheduled_cores"]} scheduled cores',
         transform=ax.transAxes,fontsize=9,bbox=dict(facecolor='white',edgecolor='#cccccc',alpha=.9))
axes[1].legend(loc='upper right',frameon=False,fontsize=9)
fig.suptitle('Mature-rest tails remain in the A5-only development comparison',x=.02,ha='left',fontweight='bold')
fig.supxlabel('All zero-visit ticks retained. The worst A5 ticks share tick % 255 == 1 with epoch clearing.\nCadence is observed; magnitude is not explained away as cloud noise. No mature-tail closure is claimed.',fontsize=9)
fig.savefig(out/'final-direct-rest-tails.svg',metadata={'Date':None})
fig.savefig(out/'final-direct-rest-tails.png',dpi=180)
plt.close(fig)
print('saved figures',out)

# Matplotlib emits trailing blanks inside path data; normalize generated SVG text.
for svg in out.glob('*.svg'):
    svg.write_text('\n'.join(line.rstrip() for line in svg.read_text().splitlines())+'\n')

artifacts={p.name:{'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()}
           for p in sorted(out.iterdir()) if p.suffix in ('.svg','.png') or p.name=='render_figures.py'}
(out/'derived-figures.json').write_text(json.dumps({'schema':'cybersand.megaflora-performance.development-figures.v1',
 'scope':'Derived figures only; raw campaign evidence is separately immutable',
 'artifacts':artifacts},indent=2,sort_keys=True)+'\n')
