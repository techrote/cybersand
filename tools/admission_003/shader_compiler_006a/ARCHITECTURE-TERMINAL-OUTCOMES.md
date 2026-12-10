# 006A later execution and startup outcomes

This record extends the immutable
[execution addendum](ARCHITECTURE-EXECUTION-ADDENDUM.md). The selected partial
shader remains published implementation
`097fff3b161694bce6f8ab658137e78035f8f13a`, with canonical SHA256
`93194f3295545a718a388636c09044c3ce2061b188d8f28f0a11f1dde1cb2b0c`.
Its modest corrected Water component result is separate from original startup
and rendering admission. **Disposition remains experimental, Draft/HOLD.**

## Byte-count shift: exact pixels, rejected execution correction

Independent replay of the later corrected v2 Water artifact from
[run48604079488](https://github.com/techrote/cybersand/actions/runs/48604079488)
verified all 297 archive members, immutable source and input bindings, natural
closure, original engine, log/terminal joins, four byte-exact stable captures
and 33,177,600 finite float words. All 256 intervals per arm are retained.
The first intervals and per-block minima are at steady cost, so this cohort
does not inherit the v1 queue-boundary limitation.

| Corrected full-HD Water statistic | B | Byte-count shift | Change in interval |
| --- | ---: | ---: | ---: |
| Median | 857.5375 ms | 863.6500 ms | +0.7128% |
| Mean | 858.0458 ms | 864.6968 ms | +0.7751% |
| 95th percentile | 871.455 ms | 880.272 ms | +1.0118% |
| 99th percentile | 875.064 ms | 888.570 ms | +1.5434% |

The two paired block medians are both adverse, +0.7498% and +0.7031%. Baseline
and candidate block drift are only −0.1106% and −0.1569%. This agrees with the
actual bytecode mechanism: both original UDIV255 operations still execute,
while the new shift/compare/select path adds eight instructions. Exact pixels
and a source-level fast path did not provide a runtime saving. The candidate
is rejected as a useful execution correction and is not combined with reuse.

The provider ZIP SHA256 is
`4abf6547ffe89f9b6abb3789b540c4811efd02cd3f8bf4d6a99819b02849c071`.
See the [complete independent raw/vector receipt](execution/reviews/specialist2/water-shift-steady-independent-review.json).
These remain software-renderer component measurements, with no physical-GPU or
active-gameplay FPS claim.

## Selected reuse: original Main60 repetition2 fails

The selected reuse source ran the original explicit-domain-OFF Main route in
[run48609518687](https://github.com/techrote/cybersand/actions/runs/48609518687),
at exact source `940db7732a02a7b31c18a55df2344d192b325fc5`, tree
`703b36b2aa3c41d97e696afed7fc1b4a59ec1eb9`. The original engine is
`4.7.stable.official.5b4e0cb0f`. Independent replay verified all 53 archive
members, the 2,002-entry source inventory, 23 observer inputs and 44 registered
original fixtures/readers. The three materialized LFS identities join unchanged
B pointer identities and the hosted acquisition receipt; their binary bytes
are not present in this evidence ZIP and are not described as independently
rehashable from it.

The Main GDScript fixture is byte-identical to B, including its original
60-second predicate. The outer process watchdog remains 600 seconds. The
recorded child naturally exits1 after 77.241 seconds; it is not an outer
watchdog termination. The terminal record contains 14 checks, zero captures
and the failure `ordinary authored start installs`. The two required original
captures were not produced.

The requested-world submission marker is10,598 ms and return marker76,865 ms,
an interval of **66.267 seconds**. This is an application rendering boundary,
not a direct measurement of D3DCompile. Owned cache inventories were empty
immediately before launch; global driver/GPU cache coldness remains unverified.

This is an **original Main60 failure**. The retained Water component saving
does not establish reliable complete-shader startup or the preferred45-second
margin. No earlier B or withdrawn private-case pass is relabeled as this
candidate's qualification.

The provider ZIP SHA256 is
`28c22a0cfdeda23d43d96af5f06fa1361a310b9ad8e54887ff1c00ab2ad682b4`.
See the [independent original failure receipt](execution/reviews/specialist2/water-reuse-original-main-r2-independent-review.json).
Other Main repetitions, cold90, original palette/backend and sampling results,
followup ordinary scene controls, corrosion and rank remain separate until
their exact terminal evidence is reviewed.
