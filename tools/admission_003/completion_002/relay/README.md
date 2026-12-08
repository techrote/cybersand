# Exact-source execution relay

This auxiliary branch supplies a missing execution route to existing GitHub
workflows. It does not change the principal application's acceptance tests or
the original eight-path publication frontier. It never moves a Git ref or
promotes/merges PR 966. An absent request starts no dispatch or LFS upload.

The branch is `codex/admission-003-exact-source-relay`. A request must name the
literal repository, principal branch, full source and tree, and one registered
phase. Source-independent workflow code on this branch checks out that exact
principal source separately. The original source-owned `workflow_relay.py`
prepares and executes the existing manual phase, preserving uncertain writes
and literal run readback. Dispatch permission is confined to its own job.

## Runtime object staging

`stage-lfs` is distinct from workflow dispatch. It requires two complete,
successful original runtime preflight runs at the requested source: the fresh
producer run and the explicit committed-selection qualification run. Every
original downstream archive, registry, cold route and application job must have
its expected terminal state; no contradictory status, failure or unexpected
skip is normalized. Selection-mode native-build skips are the original manual
workflow's guarded behavior; both fresh producer jobs must actually succeed.

For both platforms the unchanged target checkout's `runtime_publication.py`
validates original API archive hashes/sizes, selected runtime acquisition,
engine/native/Rapier/toolchain identities, the complete application population,
and the original publication frontier. The separate fresh exact-source native
artifact must have identical runtime bytes to the selected application runtime.
Validated reuse and fresh production identities remain explicit and distinct.

Only then may the job upload the four original runtime objects to Git LFS. The
credential is job-scoped and is supplied through an ephemeral askpass helper;
credentials and runtime binaries are excluded from returned artifacts. The job
returns four original prepared manifests, four exact LFS pointers, a source
lease and prerequisite custody. No Git commit or branch push is performed.

The parent must independently review the payload, create only the eight
original publication paths at its expected parent, use a normal non-force CAS
ref update, and execute the unchanged committed-checkout and fresh final-source
qualification. An upload acknowledgment is not a remote-checkout pass or final
runtime/evaluator acceptance. Owner physical obligations remain outstanding
until actual authenticated execution.

## Request shape

For dispatch, supply exactly `schema`, `repository`, `branch`, `source`, `tree`
and `phase`, using schema `cybersand.admission003.exact-source-request.v1` and
phase `candidate`, `selection`, `published` or `full-history`. The last phase
executes only the target source's original `foundation-full-history-cost-002.yml`
with its unchanged cold/visual/natural matrix. It supplements the complete
campaign without redispatching that campaign or substituting for its gates.
For `stage-lfs`, additionally
provide exact positive integer `qualification_run`, `qualification_attempt`,
`fresh_run` and `fresh_attempt`. No arbitrary commands or workflow names are
accepted. Commit the request as `.github/admission-003-exact-source-request.json`
on the auxiliary branch only after reviewing the concrete target source.

Local adverse controls cover duplicate/nonfinite JSON, stale sources/leases,
every required job's failure, incomplete/duplicate/moving API pages, literal
contradictory statuses, fresh/selection population differences and artifact
source/run/hash custody. Hosted permission availability is an execution fact;
an authorization rejection must be retained and must not be bypassed.
