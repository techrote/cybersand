# Exact retained material binding

Experimental / Draft / HOLD. This removes repeated source hashing and variant
construction lookup from an already admitted material binding. It changes no
shader arithmetic, publication bytes, texture lifetime, capacity or selection
policy. Fresh-source graphical and Windows observations remain required.

## Discriminating observation

The same-host Windows ON/OFF/OFF/ON diagnostic at
`346fa1efd497fa75455ee7eeb9c7d78f80724fb2`, run47974867258,
artifact16129074605 (archive SHA256
`8241f5d3c09af5332e61ba1ed64174d23ce303a7ab4af67da26b970e30768595`),
observed median guard-call elapsed totals of4.684/0.007/0.007/4.292ms per
measured frame. These include possible waits/descheduling; they are not ownCPU
or GPU measurements. The192 naturally returned intervals had pooled ON/OFF
medians192.4865/191.824ms, within the spread between cohorts. There is no
demonstrated whole-frame improvement or regression from those observations.

Actual root/Main HDR was enabled. Both arms refused the full2048x1024 palette
cache with `direct_path_cheaper_or_capacity`; the reported968x274 allocation
was a retained earlier allocation, not coverage of that full view. Explicit
diagnostic ON selected mask7. The production startup policy refuses mask7,
so this guard repair does not claim to close original Mature's rest cost.

## Admission retained on every call

Both complete owned current/previous domains, their publication validity,
resource identities, RIDs, formats and extents are checked before reuse. The
material/drawable classes, scripts, aliases, nearest sampling, world extent,
renderer and selection policy must still match. A previous-only material
family changes admission before the next draw.

Only the exact retained material, shader, source and driver can reuse a
binding. The selector must still recognize its exact source and generated
bytes plus metadata for the newly computed absent-family mask. The certificate
must still observe both source and selected-resource `changed` signals.
Source/selected edits revoke synchronously; texture publication revokes before
upload. A missing observer, changed resource, new binding or unrecognized
identity takes the original complete source-hash/admission path. Caller-edited
shader bytes retain the existing conservative custom-resource fallback.

There is no new cache or unbounded retained state. The existing four-source,
31-variant and two-texture limits remain unchanged. Main's per-draw and callback
ownership guards remain unchanged.

## Controls and interpretation

The existing `test_palette_material_domain.gd` retains its original472 checks
and adds62 checks after repeated successful binds in both R8 and RG8 cases.
They cover world extent, sampling, current/previous/drawable aliases, policy,
renderer, late material observers, lost source/selected observers, source and
selected-code edits, metadata edits, previous-only families, foreign updates,
full recertification and retirement. The pinned engine passed534/534 locally;
the independent existing35-case lifecycle fixture also passed. Local native
builds use a separately identified GCC14 compiler and are supplemental.

Independent review also found a preexisting helper transfer gap: admitting a
second material could leave the first live consumer on an unobserved generated
program. The certificate now restores the old material and refuses that
transfer immediately. A later explicit bind must complete admission anew;
execution never continues through a revocation callback that can mutate the
proposed inputs. Fourteen further R8/RG8 controls exercise both old/new
consumers, subsequent publication, reentrant callbacks and custom-resource
preservation. The complete local fixture passes548/548 with clean teardown.
Main retains one fixed duplicated world material, so this closes the helper
API lifetime contract without broadening normal Main eligibility.

Run the unchanged source-guarded `run_domain_abba.py` on a freshly built matching
Windows runtime for elapsed guard/frame comparison. Keep the original ON/OFF/
OFF/ON order, actual controls, raw joins and naturally returned samples. A
shorter guard call alone cannot establish a whole-frame or Mature completion
improvement, and this diagnostic cannot replace any original acceptance gate.
