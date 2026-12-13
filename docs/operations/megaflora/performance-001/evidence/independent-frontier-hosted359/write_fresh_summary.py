from pathlib import Path
import json, statistics, hashlib
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

BASE=Path('docs/operations/megaflora/performance-001')
OUT=BASE/'evidence/independent-frontier-hosted359'
reviews=json.loads(Path('build/hosted-46850251237/independent-timing-review-five-complete.json').read_text())['reports']
names={'botanical-fungal-512x512':'Fungi 512 × 512','botanical-forest-512x512':'Forest 512 × 512',
       'botanical-monument-512x512':'Monument 512 × 512','botanical-rested-cut-recovery-2048x1024':'Rested cut 2048 × 1024',
       'botanical-fungal-8192x1024':'Fungi 8192 × 1024'}
def s(row, phase): return row['speedups'][phase]['candidate_over_control']
def median(seq): return statistics.median(seq)
def table(headers,rows):
 return '\n'.join(['| '+' | '.join(headers)+' |','|'+'|'.join(['---']*len(headers))+'|',*['| '+' | '.join(map(str,row))+' |' for row in rows]])
def ratio_table(phase):
 return table(['Original workload','One worker','Two workers','Four workers','Six workers'],
  [[names[r['groups'][0]['case']],*[f'{s(g,phase):.3f}×' for g in r['groups']]] for r in reviews])
def cpu(r):
 return r['hardware']['cpu_model'].replace('Intel(R) Xeon(R) ','Intel ').replace('INTEL(R) XEON(R) PLATINUM ','Intel Platinum ').replace('AMD EPYC ','AMD ').replace(' 96-Core Processor','')

fig,axs=plt.subplots(1,3,figsize=(16,6),constrained_layout=True)
for ax,phase,title in zip(axs,['active','rest','rest_nonwrap'],['Native active phase','All mature rest ticks','Mature rest, excluding epoch wraps']):
 for worker,color,marker in [(1,'#167d8d','o'),(4,'#536785','s')]:
  vals=[s(next(g for g in r['groups'] if g['workers']==worker),phase) for r in reviews]
  ax.plot(range(len(reviews)),vals,color=color,marker=marker,label=f'{worker} worker(s)',linewidth=1.4)
  for i,y in enumerate(vals):ax.annotate(f'{y:.2f}×',(i,y),xytext=(0,9 if worker==1 else -15),textcoords='offset points',ha='center',fontsize=8)
 ax.axhline(1,color='#ac4635',linewidth=1);ax.set_ylim(.6,3.3 if phase=='active' else 2.6)
 ax.set_xticks(range(len(reviews)),[names[r['groups'][0]['case']].replace(' × ','×').replace(' ','\n',1) for r in reviews],rotation=25,ha='right',fontsize=8)
 ax.set_ylabel('Candidate / control native throughput');ax.set_title(title);ax.spines[['top','right']].set_visible(False);ax.legend(fontsize=8)
fig.suptitle('Fresh default-frontier candidate 359ef65a8f75 versus frozen control 867b31fcb3be\nComplete matched ABBA per workload; each case has its own host. AMD non-wrap rest regression retained.')
for ext in ['png','svg']:fig.savefig(OUT/('phase-comparison.'+ext),dpi=180,facecolor='white')
plt.close(fig)

rows=[]
for r in reviews:
 g=r['groups'][0];a=g['speedups']['active'];rest=g['speedups']['rest'];c=g['runs'][0]['result']['summary']
 rows.append([names[g['case']],cpu(r),f"{c['final_flora']:,}",f"{c['completed_ticks']:,}",f"{median(a['control_p99_ms']):.4f} → {median(a['candidate_p99_ms']):.4f}",f"{max(rest['control_max_ms']):.5f} → {max(rest['candidate_max_ms']):.5f}"])
latency=table(['Workload','Hosted CPU','Final botanical cells','Ticks','Active p99, ms','Worst rest tick, ms'],rows)
memory=[]
memory_raw=[]
for r in reviews:
 g=r['groups'][0];row=[names[g['case']]];rec={'case':g['case'],'workers':1,'roles':{}}
 for role in ['control','candidate']:
  runs=[x for x in g['runs'] if x['role']==role];rss=[x['process']['peak_process_rss_bytes'] for x in runs]
  estimates=runs[0]['result']['memory'];assert all(x['result']['memory']==estimates for x in runs)
  rec['roles'][role]={'peak_process_rss_bytes':rss,**estimates}
  row.append(f'{min(rss)/1048576:.2f}–{max(rss)/1048576:.2f}')
 c=rec['roles']['control'];b=rec['roles']['candidate'];row.extend([f"{c['owned_storage_estimate_bytes']/1048576:.3f} → {b['owned_storage_estimate_bytes']/1048576:.3f}",f"{c['resident_cell_bytes']/1048576:.3f} → {b['resident_cell_bytes']/1048576:.3f}"])
 memory.append(row);memory_raw.append(rec)
(OUT/'memory-summary.json').write_text(json.dumps({'schema':'cybersand.megaflora-performance.independent-memory.v1','unit_in_markdown':'MiB = 1048576 bytes','execution_source':'359ef65a8f754528cda3207ade903454ec6f436c','scope':'OS wait4 peak RSS of each native child; no Windows, graphical application or GPU measurement','rows':memory_raw},indent=2)+'\n')
memtable=table(['One-worker workload','Control child RSS, MiB','Candidate child RSS, MiB','Native owned estimate, MiB','Resident cell estimate, MiB'],memory)
cut=next(r for r in reviews if 'rested-cut' in r['groups'][0]['case'])
cutrows=[]
for g in cut['groups']:
 d=g['damage_speedups']['active_response'];runs=g['runs'];vals={role:[x['result']['damage']['phases']['active_response']['native_seconds'] for x in runs if x['role']==role] for role in ['control','candidate']}
 cutrows.append([g['workers'],f"{median(vals['control']):.6f}",f"{median(vals['candidate']):.6f}",f"{d['candidate_over_control']:.3f}×"])
cuttable=table(['Workers','Control response, seconds','Candidate response, seconds','Response throughput'],cutrows)
ret=json.loads(Path('build/hosted-46850251237/independent-registered-retention-review.json').read_text())
body=f'''# Independent selected-frontier qualification — first completed hosted groups

**Draft/HOLD.** This source-specific checkpoint reviews candidate `359ef65a8f754528cda3207ade903454ec6f436c` from [run 46850251237](https://github.com/techrote/cybersand/actions/runs/46850251237), against unchanged botanical control `867b31fcb3bee9a7b092e74641e30053fe1bb27a`. It supplements the [first kernel/epoch checkpoint](independent-qualification.md) and [its large-world adverse findings](independent-qualification-second.md). It does not replace either.

The five completed hosted workload families below contain 80 complete original native executions: ABBA at one, two, four and six configured workers, on the same host within each workload. The observer and fixed recipes are byte-identical to the original `megaflora_scale.cpp`; all builds use GCC 13.3, C++20, `-O2`, `-pthread`, with no optional census or oracle definitions. Source inventories, build logs, exact arguments, process results and original raw interval ledgers were independently reread. Every raw non-timing semantic/scheduling field matches across the control/candidate pair, apart from the explicitly retained dynamic observed-worker participation. Intermediate content ledgers and original native pixels also match. These scale captures do not supply a full CYPS byte stream for every large-world tick; separate exact full-state fixtures provide that additional form of evidence.

The underlying archives, compiler/source manifests, all worker rows, independent reviews and native source snapshots are in [the retained evidence packet](evidence/independent-frontier-hosted359/README.md). The [fresh morphology and performance atlas](atlas-frontier-hosted359/README.md) retains actual original native renders.

## Active growth and latency

The native active phase is defined by at least one visited cell or an active block after the tick. It includes biological development, material interactions and scheduler work; it is not a botanical-kernel-only timer. Equal semantic horizons and all recorded work must complete before a ratio is admitted.

{ratio_table('active')}

Each figure is the ratio of the two roles' median throughput over their two complete ABBA observations. There are four available logical CPUs on each host. Six configured workers therefore do not mean six simultaneously available cores. Cases on different hosted machines are independent matched comparisons; differences from the earlier `85fc` campaign do not isolate the frontier's incremental contribution.

The following latency columns are for one worker. Active p99 is the median of the two observed per-run p99 values, while the rest column keeps the worst tick across both runs of each role. Original p50, p95, p99, maxima, total native time, complete elapsed time and worker participation distributions remain in the raw packet.

{latency}

## Rest improvement and the retained AMD regression

Total resting work becomes cheaper in all five reviewed families:

{ratio_table('rest')}

Removing periodic epoch-reset scans improves the tail and total rest cost. That does not make every ordinary resting tick faster. The AMD EPYC 9V45 cutting case has a material adverse result when epoch-wrap ticks are separated:

{ratio_table('rest_nonwrap')}

The cutting case retains only 78.4–83.3% of the control's ordinary non-wrap rest throughput. Its all-rest throughput still improves by 8.9–14.0%, and its one-worker worst rest observation falls from 0.415536 to 0.016966 ms. Both statements are required to describe this result. The currently selected source remains frozen while that negative is investigated; no cache-miss, frequency, contention or bandwidth cause is claimed without measurement.

![Active, total-rest and ordinary-rest throughput](evidence/independent-frontier-hosted359/phase-comparison.png)

## Broad cutting response and separate paid local repair

The registered long-rest fixture retains the same 2048 × 1024 authored setup and the broad rectangle `[256,789,1536,3]`. Consecutive pre-cut rest begins at tick 8,294. At tick 32,768 it removes 2,670 actual botanical cells; the response takes exactly 691 active ticks and 29,794,123 visited cells, returning to final rest at tick 33,459. Maximum simultaneous response activity is 37 chunks and 398 blocks. Those counts are not a unique touched-area or activation-radius measurement.

{cuttable}

The 3.035× one-worker active-phase speedup includes growth before the cut; **2.200×** is the isolated damage-response speedup. No new measurement in this scale packet proves paid regrowth into the erased coordinates. The old 8,192-tick pre-cut fixture remains a distinct refusal, because exact optimisation does not make its semantic precondition occur earlier.

Paid local repair has a separate, smaller positive specimen in [the original local-clipping packet](local-clipping.md). Independent readback of all four control/candidate and one/four-worker runs checks all 19 original files per run. A single actual aerial Oak stem cell is replaced after one tick; the native landscape returns to rest after 29 response ticks, with 47,615 visits and at most 12 simultaneously active blocks. Its final nutrient credit is 29,403: starting credit 29,420 minus 16 removed with the cell and one spent on repair. Root locations, species, development and support remain unchanged. That specimen demonstrates paid repair; it is not a substitute for the broad-cut or historical refusal.

## Native memory envelope

These measurements are Linux native subprocesses. Each RSS range contains the two complete one-worker observations for that role, captured by OS `wait4`; no GUI, Windows working-set or GPU allocation is included. All values below use MiB, not decimal megabytes.

{memtable}

The native owned estimate includes reserved storage and scratch capacity. It is not equivalent to resident physical memory or an allocator leak. The resident-cell estimate is the existing compact cell/activity/temperature accounting and intentionally does not stand for all transient scheduler memory. The cache adds a bounded byte per resident cell plus chunk metadata; the 8,388,608-cell aligned envelope contributes 8 MiB of cache payload. For the completed 8192 × 1024 fungal scene, the native owned estimate rises by 8,486,944 bytes while the persistent cell representation remains eight bytes. The complete exact byte values and both RSS samples are in `memory-summary.json`.

## Correctness, registered retention and qualification limits

The fresh actual MSVC run independently passes 16 source comparisons and 16 worker comparisons after rereading every original physical/canonical file, trace and process log. The portable comparison binary manifest passes the strict source, fixed-apparatus, compiler-flag and x64-PE checks. Both ready native executables use the explicitly recorded static `/MT` runtime; the exact MSVC comparison retains the ordinary `/MD` build. These are native component findings, not extracted full-application acceptance.

The default-enabled `ce75b9ca4ca5b706ddbaa75a4eeeed30a6789dff` source has the same `native/include` and `native/src` trees as integrated `359ef`. Its four original 32,768-tick Oak, Redwood, Banyan and Willow specimens independently retain 84 decoded physical/canonical/render file pairs and 24 semantic observations. Population/aerial-height achievements remain Oak 18,799/249, Redwood 58,323/744, Banyan 36,214/210 and Willow 17,950/146. The independently retained [default-frontier colony packet](evidence/colony-preservation-frontier-ce75/README.md) adds 54 exact files for hanging, aquatic, wetland and recovery fixtures. The raw local-clipping packet is explicitly bound to the earlier `ab9` explicit-cache build; its source identity is not relabelled as `359ef`.

The fresh registered ordinary-material comparison uses its accepted baseline `2e8d81dd9510657e537e52a6e9e493e9576bf89c`, which differs from the botanical control. Independent replay of the original committed reducer and verifier reproduces 108 raw processes, 24 groups, all 12 unchanged 95% numeric/tuple gates and all 12 worker-parity groups. Minimum throughput retention is **{100*ret['minimum_current_retention']:.4f}%**, for active liquids 512 × 512 with four workers on Intel Xeon 6975P-C. All recorded tail-review ratios remain below the registered 1.10 trigger. This fresh Intel observation does not resolve the historical 93.3524% AMD result or the 94.3084% historical sparse-rest result; both remain retained.

At this checkpoint, the fresh full 2048/8192 forest ABBA shards, full inherited botanical cost campaign, Linux application completion, Windows application completion and independently extracted owner archive are still separate pending evidence. No comprehensive campaign pass, physical Ryzen/TITAN acceptance or Wave Flow live-state continuation is inferred from these five native groups. Original failed cost campaigns, the earlier `85fc` 8192 single-worker 600-second incompletion and the old cutting refusal remain available unchanged.
'''
(BASE/'independent-frontier-qualification.md').write_text(body)
manifest={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in OUT.iterdir() if p.is_file() and p.name in ['phase-comparison.png','phase-comparison.svg','memory-summary.json']}
(OUT/'supplemental-figure-identities.json').write_text(json.dumps(manifest,indent=2)+'\n')
print('Wrote selected-frontier review, all-worker tables, native RSS summary and adverse-aware phase figure')
