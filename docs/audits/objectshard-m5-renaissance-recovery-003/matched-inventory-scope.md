# Source-versioned matched-performance inventory

Run 47535482991, published source `d9ff3191b0ce224fd85927be123f7a13b0bd8c63`, stopped before matched performance because the complete source inventory did not equal the frozen predecessor build supplement. Both original engine jobs retain **FAIL at performance setup**. Completed native and engine/scientific stages keep their separate dispositions; hosted graphical and package stages had not run.

## Concrete cause

The frozen predecessor `caee385d5dc09e1f193d3db97b12d32a08be118b` declares 1,623 inputs. Its actual retained checkout matches all 1,623 authenticated original hashes. The successor builder added `native/bench` to source coverage. The comparative harness imported that successor scope and applied it to both checkouts, yielding 1,668 predecessor inputs: 45 extra existing benchmark files. Equality correctly rejected the incompatible inventory definitions.

The successor itself was consistent: all 1,741 inputs in the frozen candidate checkout match its actual compiled supplement exactly, including 47 native benchmark paths. No candidate source mismatch was waived.

## Correction and unchanged guards

The comparative source reader now parses the literal `SCOPES` declaration from each checkout's immutable committed builder. It does not import historical code or choose an allowlist from downloaded manifest keys. Source commit, source tree and complete input dictionary equality remain unchanged. The declaration's Git blob and literal scopes are retained in comparison metadata.

Dirty-file and untracked-file refusal uses the union of current and historical scopes. Thus the 45 historical benchmark paths remain guarded even though they are outside the predecessor's original compilation supplement. Candidate benchmark coverage remains expanded. Nonliteral or ambiguous declarations and local declaration edits refuse.

## Qualification

All 40 Python control tests passed, retaining the original 33 and adding 7 source-inventory tests. New cases exercise the exact historical declaration, expanded candidate coverage, tracked and untracked historical benchmark edits, working-copy declaration tampering, malformed declarations, and separate source/tree/input mismatches. Specialist C independently reviewed the correction and found no custody bypass.

A 28.7 MB sparse checkout sharing retained Git objects reproduced the positive candidate comparison on the exact frozen tree, without touching the principal's active working copy. The active principal checkout's scoped edits were correctly refused during the initial check. The actual baseline positive check used its surviving original worktree.

Exact paths, hashes, source identities, the 45-path discrepancy and control-log identity are in [the correction receipt](matched-inventory-scope.json). A fresh hosted matched campaign is still required. No product, native runtime, mechanical state, workload population or scientific predicate change is included.

Disposition: **Experimental / Draft / HOLD**.
