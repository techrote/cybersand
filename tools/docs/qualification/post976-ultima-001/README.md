# Post-976 knowledge and custody qualification

**Disposition: independently reviewable Draft/HOLD.** This packet records the
knowledge-tooling increment of ULTIMA-POST976-FAILURE-SAFE-INFRASTRUCTURE-001.
Storage consumers have their own independent implementation and qualification.
No mainline merge or default-retriever replacement is requested by this record.

[Machine-readable results](results.json) bind exact sources, fixtures, hashes,
commands, adverse controls, donor paths and remaining limitations.
[Tool usage and interfaces](../../README.md) remain the operational entry point.

## Source and independently reproduced controls

The implementation was frozen and evaluated at
`8ec26dfc4903fd92d5e5bd26ee1837f2b42a10cf`, tree
`35e6d252a7075b7a59b385f9865692e63ea7be42`, on admitted foundation
`521cf16d94e16e49811fd4707556b96fcc642c36`.
The current corpus contained **277 documents** and the explicit historical corpus
**13 documents**. Existing `engineering_history`, `retrieval_eval` and
`retrieval_policy` modules, corpus selection and broad documentation were preserved.

The following checks passed:

- **71 focused tests:** authority/metadata handling, live and persisted stale
  contexts, immutable versus changed source, report destination protection,
  sealed evaluation, byte custody, extraction refusal, cleanup and retry.
- **16 existing historical-isolation tests:** the admitted policy baseline.
- **9 independent adverse tests:** conflicting manual/history versus actual
  source, native includes and unknown file suffixes, unavailable evidence,
  report/fixture/sidecar aliases, replaced provenance, and truthful committed
  output versus failed publication when cleanup also fails.
- **Actual custody CLI:** created and independently verified a two-file,
  13,965-byte manifest at admitted main, then extracted `retrieval_policy.py`
  byte-exact. Its SHA-256 was
  `4ef09f096a61ba30f6c16b3465537e0baca27dc6d8637680dc4c877503848203`.

Independent challenge found three real defects before the freeze: an extension
allowlist missed `.inc` source drift; a report could overwrite its sealed input;
and cleanup failure could misreport an already committed extraction. The final
source fingerprints every permitted local linked file, protects report inputs
and source destinations, and reports retained temporary stages with truthful
publication state. These Python-tool controls are distinct from Godot application
storage-recovery evidence.

The independent fixture and tests were retained as separate commits after the
implementation freeze. This results packet adds evidence only. The four tool
modules match the tested bytes; the full paired campaign is retained under its
actual tested source rather than represented as a new execution.

## Six unchanged development populations

Both methods executed all **287 questions**, for **574 retrieval executions**.
Each population had zero reported authority-envelope violations. Counts below
are canonical routing hits, not factual-answer pass counts.

| Population | Questions | Lexical top-1 / top-5 | Reference top-1 / top-5 | Lexical MRR@5 | Reference MRR@5 |
|---|---:|---:|---:|---:|---:|
| Current questions | 33 | 20 / 31 | 23 / 31 | 0.7333 | 0.7929 |
| Current challenges | 170 | 127 / 164 | 136 / 169 | 0.8445 | 0.8795 |
| Owner intent | 6 | 4 / 4 | 3 / 4 | 0.6667 | 0.5833 |
| Explicit historical questions | 10 | 7 / 10 | 7 / 10 | 0.8033 | 0.8333 |
| Original ULTIMA frozen development set | 32 | 19 / 30 | 22 / 30 | 0.7250 | 0.7865 |
| Original ULTIMA additive development set | 36 | 17 / 30 | 19 / 31 | 0.6296 | 0.6699 |

The two original development fixtures preserve their exact donor bytes. Missing
canonical alternatives remain visible in results and questions retain their
original denominators. The owner-intent regression remains part of the record.
The complete comparison JSON is 3,281,569 bytes, SHA-256
`dd63af632b989a068fa090199968623a03a8439755e2c6c5eea6e34d69fb39b2`.
Full paired and holdout contexts are retained in the separate receipts archive,
with hashes in the compact result; they are excluded from the source corpus.

Freshness validation streamed **1,299 linked current files, 97,278,988 bytes**.
Observed current-query means ranged from **1.4 to 2.1 seconds** on this Linux host;
the explicit historical population averaged approximately 66 ms. This adapter
prioritizes fresh source identity. Its optional snapshot cache does not establish
a latency improvement.

## Independent holdout and original missing population

Specialist C sealed a new **12-question** post-976 population—eight current and
four historical—before seeing retrieval output. Its byte identity is
`95f15c971eb640442de1248470d1bc010743e2b470ed4efa7cb3dfe6dd127bad`.
The fixture originated in independent commit
`7903c472b75ab632721a1bac91c3f25ce62aae34`; no ranking change followed exposure
to its questions or results.

| Method | Top-1 | Top-3 | Top-5 | MRR@5 | Authority violations |
|---|---:|---:|---:|---:|---:|
| Unchanged lexical baseline | 7 / 12 | 10 / 12 | 11 / 12 | 0.6972 | 0 |
| Source-bound reference adapter | 6 / 12 | 10 / 12 | 11 / 12 | 0.6736 | 0 |

**Ranking performance is mixed.** The reference method is worse at top-1 and MRR
on this independently prepared population. Its source freshness, authority and
custody protections remain separately useful; the existing lexical retriever
remains the default. Positive development scores do not supersede this result.

Independent review found all four historical questions fully supported at
rank 1 with historical envelopes. Four current questions had fully supporting
passages; four were partial. Specific limitations remain visible:

- **C02:** the registered canonical route was missed, although other returned
  passages supplied the ownership and immutable-snapshot facts.
- **C04:** the 32,768 capacity was absent from the snippets. The fixture's
  load-current-selection expectation needs its narrower FreeMass-carrier
  qualifier because accepted saved per-material policy can restore.
- **C05:** selected passages omitted the post-baseline Empty overlay and
  authoring-generation fence.
- **C07:** the bitmap-overlay versus raw-ID distinction was missing.
- **C08:** rank 1 was an irrelevant old planning checkpoint. A later passage
  explained recall versus correctness, but the historical-authority procedure
  was not explicit in the selected current snippets.

These are passage-sufficiency findings. The adapter generated no factual answer
or implementation acceptance assertion. The fixture and scores remain unchanged.

The **original ULTIMA 60-question holdout is a different, unavailable population**.
The donor's immutable recovery record already documented its loss after the
26 November scratch reset. Its original 38,904-byte seal is
`845a0978f50f22a279b8d772cd464e3adee86144e1fbde85e64ec14330497a27`.
The retained seal and chronology cannot recreate missing questions. Neither the
new 12-question population nor the recovered 32/36 development fixtures replace
that original or inherit its results. The
[donor disposition](../../fixtures/ultima_provenance.json) names the immutable
recovery record and original module/fixture blobs.

## Operational and programme handoff

Future engineering agents can use `Retriever.query()` and `read_source()` for
scoped contexts and fresh, hashed local source; `evidence_custody` pins explicit
files to immutable commits without importing historical archives. Current code
governs behavior. Research results, historical instructions and approved intent
keep their narrower scopes. Git/LFS object absence is reported explicitly;
these tools do not certify external availability or infer semantic truth.

The documentation programme owns broad editorial reconciliation and the
partially sufficient current routes listed above. It can adopt the source-bound
interfaces and findings without replacing the frozen fixtures or turning dated
planning prose into active requirements. The CI programme owns any future
reusable workflow adoption; this increment adds focused runnable tests without
changing global workflow policy or launching a comprehensive engine campaign.
