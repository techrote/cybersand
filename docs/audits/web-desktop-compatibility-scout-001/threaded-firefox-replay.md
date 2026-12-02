# Exact Threaded Firefox recovery replay

Draft/HOLD. Independent diagnostic branch only; do not merge or deploy. The original #834 Windows Threaded UX failure in 46808848188 / job 143215578689 / artifact 15571275604 remains a failure.

Two independent Windows 2022 jobs use the original respective source checkouts, package locks, Playwright Firefox installations, immutable retained Threaded evaluator ZIP identities, complete file seals and existing 1200-second route/120-second launcher gates. The original #834 case keeps UX opt-in; the corrected #875 case uses its ordinary route. No storage changes, no retries disguised as passes, no core interaction omission. The corrected scout is a comparative control, not a single-variable isolation of the UX failure. It is not the same runtime source. Both original and new failures must be retained.

This workflow does not build, change, publish or relabel either evaluator. It does not modify #875's runtime candidate or duplicate its broad application build campaign. Hosted environment is the approved alternative to the local sandbox, where Playwright 1.57.0 exists but the Firefox browser download endpoints fail DNS resolution and no Firefox/Waterfox executable is installed. The exact pinned browser/harness in each original checkout takes precedence over the locally available Playwright version.

Sources and package identifiers are in the workflow matrix; every executed receipt independently verifies the nested evaluator SHA, CRC, closed sealed file set, source tree and harness hashes. The outcome is pending until actual job and artifact evidence is recovered.
