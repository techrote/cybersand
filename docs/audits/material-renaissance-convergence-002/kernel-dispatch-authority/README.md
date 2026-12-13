---
title: Independent all-byte material dispatch authority review
status: Current
document-kind: reference
scope: Auxiliary immutable kernel lookup alternatives; semantic authority only
canonical-for: []
last-reviewed: 2026-12-03
related-documents: [report.json, dispatch-authority.cpp, projection-exact.inc, entries.csv]
---

# Material dispatch authority

Both investigated lookup changes preserve the existing native descriptor authority
for every possible byte stored in the material carrier. An independent compiled
probe completed 1,028 checks: 256 byte entries, 198 catalogue slots, 197 valid
identities, all 31 botanical kernels, and the 59 invalid-byte fallbacks comprising
reserved ID 10 and unassigned IDs 198–255. The complete per-byte output is retained.

The `MaterialRules::descriptor` implementation is currently a direct, `noexcept`
wrapper returning `material_definition(material)`. The inline alternative at local
source `5248e2939ffd195850153deba40d574522c881fa` replaces only that call in
`World::update_cell`. Its original reference expression, kernel dispatch,
observation initialization, mutation checks, and pending-wake ordering remain
unchanged. The probe confirms that the separately compiled wrapper and inline
function return the very same descriptor address for all 256 material bytes.
Their relevant source inputs match the frozen inline alternative exactly.

The other auxiliary proposal projects only `RuleKernel` from the same authority
into a namespace-scope `constexpr std::array<RuleKernel, 256>`. Both the material
and kernel enums are one byte. Indexing through the existing unsigned byte
carrier is bounded for every possible value. Compile-time initialization creates
no startup allocation, mutable authority, per-World storage, or initialization
ordering dependency. The exact extracted declaration produces a 256-byte
read-only symbol in the independent probe. Its kernel is compared with the
separately compiled descriptor for every entry. The table is mechanically derived
from the existing descriptor; no independent list of material laws is authored.

Two deliberately corrupted projections prove the comparator can reject both
ordinary and invalid-byte drift. Changing Water's projected kernel to None and
changing unassigned byte 233 to Megaflora each compiled successfully and then
exited naturally with the expected mismatch code 2. These are negative controls,
not passing candidate executions.

## Scope and selection boundary

This is an authority and lookup review. The original full projection World build
was terminated by `cc1plus` receiving a kill signal; it is incomplete and is not
counted here as a usable runtime. The small probe uses the exact extracted
projection declaration and authenticated native descriptor object. It does not
claim execution of the incomplete World object, a dynamic trajectory matrix,
performance improvement, or hosted acceptance.

The inline proposal has a separate completed World build, identified in the
machine receipt, but this authority probe makes no timing claim about it.
Performance selection and a fresh exact native qualification remain necessary
before either auxiliary proposal can replace the selected candidate. The earlier
explicit ordinary-return experiment remains rejected for activation after its
adverse matched ordinary-liquid observations, despite its successful semantic
checks. None of these reviews weakens the 95% ordinary-material retention floor.
