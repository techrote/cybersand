# What the candidate-bound laboratory has measured

The retained public-command evidence covers linear velocity, central impulse,
and `sleep:true` followed by velocity-driven wake. The broader lifecycle
receipts also measure owner stepping while the laboratory creates, replaces
and removes bodies and Worlds directly. Production mutation boundaries for
force, mass, shape, bodies and joints remain **NOT_MEASURED**.

The [machine-readable map](candidate_boundary_coverage.json) binds these
statements to **16 receipts from nine runs**, the actual reader/policy/module
hashes for each run, and synthesis commit
`2266f547aa4e299e34c94ff17c723428b4b3c691`. It records Research/Draft-HOLD and
`production_acceptance:false`. Every selected receipt uses the same verified
Godot 4.7 and native runtime bytes. This is a historical evidence snapshot;
later candidates and later reader revisions need their own receipts.

## Public command and observation coverage

| Capability | Measured scope | Limits |
| --- | --- | --- |
| Linear velocity | Ordered x assignments in `owned_command_bursts`; x/y wake velocity in `owned_sleep_commands`; independent server velocity and displacement. | Angular velocity stays zero; producers are sequential. |
| Central impulse | Two-unit x impulses on two-unit-mass bodies, interleaved with velocity assignments on the same body. | No nonzero torque, y impulse or loaded-contact claim. |
| Public sleep and wake | Four bodies, 30 moving steps, 30 sleeping steps, 30 wake steps. `sleep:true` stops real bodies; public velocity wakes and moves them. | `sleep:false`, contact-loaded sleep and initial-sleep preservation are unmeasured by this pair. |
| Queue pressure and ordering | Fixed batches of 1, 10, 32, 64, 128, 256, 512, 1,000 and 4,096 commands, ten batches per size in the two-body correction run. Atomic oversized refusal, full-queue refusal, copied inputs and same-body ordering have physical witnesses. | Capacity pressure does not establish full-game producer, scheduling or admission behavior. |
| Generation and retirement | Retired sessions reject commands and steps; old generations and partly invalid batches have no physical effect; later valid commands move replacement bodies. | The laboratory explicitly constructs and retires each session. |
| Publications | Schema, generation, step, sequence, stride, unique IDs and all ten physical fields agree with independent server state. Returned observations are detached. The sleep pair additionally changes the physical sleeping field. | Mass remains two and dimensions remain four-by-four in the publication checks. |

The command pair's positive passed; both command controls were detected with
their exact registered signatures. The public sleep positive also passed, and
its omitted-wake control was detected. That control supplies a useful
distinction: all **360 publication rows** agreed with the server, while all
**120 wake observations** failed to show the requested wake. Correctly reporting
an unperformed action cannot satisfy the physical delivery requirement.

The new sleep pair uses fixed constants registered before execution; see
[its fixture note](owned_sleep_diagnostics.md). Its first reader evaluation had
an apparatus path error because a copied reader could not find its root-relative
oracle file. The original evaluation remains preserved. Identical raw data,
reader, policy and oracle bytes then passed evidence validation in the proper
directory layout, without another physics run. The map names the corrected
evaluation files and records their hashes alongside the originals.

## Owner stepping with direct laboratory stimuli

`lifecycle_world_identity_reuse` and the memory specimens create actual
`RigidBody2D`/collider nodes, set their initial state, replace the `World2D`, and
invoke owner shutdown/reinitialization through the laboratory. They independently
check old resources, new body/space identity and continued motion. The long
32-body pair each completes 36,000 semantic steps and 599 World replacements.
These are meaningful owner/lifetime measurements. They do not submit a public
World-replacement or body-creation command.

`lifecycle_admission_atomicity` similarly tests the laboratory's declared
capacity policy. After direct removal, it recreates one logical ID with a new
RID, mass two and two colliders, then rebuilds the owner's membership. Its PASS
does not establish an in-place mass or shape update in an existing session, nor
does it certify a production admission policy.

The initial-sleep replacement specimen remains a measured failure in both
owned and bridge mode: **12 of 12 initial sleeping observations** failed across
three four-body Worlds. The matched direct mode passed. A separate retained
probe showed that reapplying unchanged friction or bounce could produce delayed
waking at the first manual step. The public sleep pair begins with an explicit
awake moving phase and addresses a distinct operation. It does not repair or
supersede the initial-state evidence.

## Unmeasured production boundaries

The inspected
[owned-session source](https://github.com/techrote/cybersand/blob/2266f547aa4e299e34c94ff17c723428b4b3c691/godot/scripts/rapier_owned_session.gd)
declares only `velocity`, `impulse` and `sleep` in `submit_commands`. The map
therefore leaves production force, mass, inertia, center-of-mass, mode,
shape-update, body-create/destroy and joint-update boundaries NOT_MEASURED.
Their absence from this prototype's declared command set is not classified as
a contract violation.

Direct fixture methods such as `lab.apply_force`, `lab.set_mass`,
`lab.replace_shapes` and joint creation act on scene nodes or the physics
server. Selecting `adapter=owned` changes who performs the integration step; it
does not automatically translate those mutations into public owned commands.
Inherited bridge method availability also supplies no physical acceptance
receipt. Future synthesis designs can declare their supported boundary and
point the corresponding workload at that boundary without changing these
historical verdicts.

## Resource inventory and mutable publication limits

The receipt's body, shape, joint, create/remove and live counts describe
**registered fixture resources**. The
[bridge source](https://github.com/techrote/cybersand/blob/2266f547aa4e299e34c94ff17c723428b4b3c691/godot/scripts/rapier_physics_bridge.gd)
also creates `_hard_surface_body` as a raw static body outside that registry,
even before terrain shapes are installed. Terrain installation can create
additional chunk-body and shape RIDs. Thus a receipt with 32 registered bodies
can coexist with another bridge-owned raw static body.

The lifetime witnesses cover registered body nodes, shape nodes/resources,
World, viewport and owner nodes; they also read new live RID/space identities
and scalar lease counts. They do not query freed RIDs or independently enumerate
all internal terrain resources. The source contains explicit internal freeing
paths, but balanced fixture counters and expired WeakRefs do not establish
total native RID reclamation. Joint counters likewise do not provide a joint
WeakRef retirement proof in these selected specimens.

The owner's publication reads current poses, velocities and sleeping flags.
Its mass and declared-size arrays are populated during bridge initialization.
The present publication receipts check the unchanged mass and dimensions
against the real bodies. Freshness after mutable mass/shape updates remains
NOT_MEASURED. A direct out-of-contract mutation alone would not prove a defect
in the declared command contract.

The memory comparison retains `leak_verdict:NOT_ESTABLISHED`. Constant-sized
observation, matched retention arms and matched SceneTree-drain arms separate
observer retention and cleanup-opportunity effects. Those observations do not
replace an inventory of backend-owned resources. The map includes hashes of
both retained comparison files so those limits remain attached to the result.

## Evidence use

Evidence paths in the JSON are relative to the retained
`lifecycle-followup/` root. Each receipt is linked to its source identity,
sample/event stream hashes, evaluator result and selected nonzero physical
oracle counts. Historical recorded verdicts retain their original reader
identity; this note does not silently re-certify older records under the newer
oracle overlay. Method presence, an acknowledgement, or a direct-backend PASS
is insufficient to mark an unmeasured production boundary accepted.
