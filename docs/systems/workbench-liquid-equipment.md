---
title: Workbench liquid equipment — valves, drain, nozzle and pump
status: Current
document-kind: contract
scope: IN-TOOLS #361 shared-workbench liquid equipment (accepted through #553); authored geometry, worker-owned device owner, native quantity accounting, controls, built-in liquid-lab and reservoir-lab starts, lifecycle, limits and Deckwalker Industry automation
canonical-for: [workbench-liquid-equipment, liquid-lab-apparatus, reservoir-lab-apparatus]
last-reviewed: 2026-12-31
related-documents: [../architecture/in-tools-gameplay-admission.md, ../architecture/inertial-cellular-v1.md, ../architecture/ballistic-water-v1.md, actor-usables.md, ../audits/2026-11-09-in-tools-361-workbench-equipment.md]
---

# Workbench liquid equipment — valves, drain, nozzle and pump

## Status and boundary

**Accepted through #553 at `d8588716` and preserved in the integrated PAINT and
agent candidate.** The equipment is opt-in: a starting setup
without an `equipment` block, every Current default, the U10 `liquid_drain`
usable, the Water family selection and all native laws are unchanged. No
native C++ or GDExtension source changed for #553 itself. The separate
[integrated candidate](../operations/wb-art-paint-integrated-candidate.md) adds
stored-material readback and retains PAINT capacity changes, so it requires its
new source-built runtime; the old committed libraries do not qualify that
integrated source. Dated equipment evidence lives in the
[2026-11-09 audit](../audits/2026-11-09-in-tools-361-workbench-equipment.md).

The equipment adds **no solver, law, velocity edit or second equipment
framework**. Every change to the World goes through the native World's
ordinary booked external-edit path (`emit_disc`) or the existing #406
ballistic owner (`inject_water_parcel`), so the native quantity ledger
remains the authority and closes by itself.

## Pressure District links

The optional [mission](../operations/pressure.md#authoring) can link two
relay areas and two completion outputs to distinct installed valves.
Each uses the regular command queue. A link checks the configured serial,
confirmed open state and zero waiting cells in the completed turn's
equipment receipt. The Structures owner returns that same publication
before the display advances. A pending command or the previous display
frame cannot unlock extraction. A separate 4 × 4 set of material readings
measures the loss of Water coverage for Ballast. It provides no liquid
inventory or quantity credit. Header discharge and the float sensor operate
through the ordinary pump, independently of the objective counters.

## Devices

| Device | Authored as | Operation |
|---|---|---|
| Valves | up to 8 non-overlapping `[x, y, width, height]`, ≤ 64 cells each | Open erases a gate's Hard wall cells; close refills them. A whole cell caught in a gate (whole-cell Water, other declared liquids, powders) is moved exactly to the nearest free unmasked cell outside every gate (radius ≤ 4); in a flooded gate a liquid cell is instead passed up to its free surface, so the level rises by its volume. A partial Water cell (FreeMass/PressureFlow) cannot move without changing its quantity, so it is removed and booked as `trimmed_water`. Cells under a body mask wait. |
| Drain | `[x, y, width, height, cells per tick]`, ≤ 96 cells, rate 1–32 | Bounded sink for the declared liquid set (`usable_runtime.gd` `LIQUIDS`). Bottom row first. Every removed Water cell's exact native quantity (state plus PressureFlow overfill) is booked; masked cells are skipped. |
| Nozzle | `[x, y, angle°, speed cells/tick, emissions per tick]`, speed 0.5–6, rate 1–8 | Finite directed source. In a World built with ballistic Water and with a dry muzzle it fires native ballistic parcels along the aim (real momentum, #406 owner). Otherwise it injects one whole Water cell at the muzzle **at rest** and the active solver moves it. **Under Water** it tops up a partial cell, or places the new cell on the free surface above (climb ≤ 64 rows, then the lowest open spot within a spread set by nozzle speed): exact volume and a rising level, but no local pressure jet. Speed ≤ 1 spreads over 6 columns; faster spreads less, and from 3 cells/tick it stacks a rising fountain column on the muzzle (owner-requested effect). |
| Pipe | `supply` (0–20000 cells), `pump` (bool), `pipe_capacity` (1–20000 cells, ≥ supply) | The nozzle draws only from the pipe. With the pump on, drained Water enters the pipe instead of leaving the World, so native Water + pipe is constant: a closed circulation loop. A full pipe stops the drain (`pipe_full`); it never deletes the excess. Without the pump the drain is a sink and the supply is finite. |

**Links** (optional key `links`, up to eight rows `{when, at, do}`) let the World work a device: `lit` when a
Signal Lamp cell inside `at` is lit, `wet` when Water fills three quarters of it, `dry` when none is left.
`do` is `drain`, `nozzle` or `valve N`. The state must hold for five samples, six ticks apart. A link then acts
once; a hand command still wins afterwards, and a restored World starts with every link waiting. An older build
refuses a file with links rather than dropping them.

Inertial cellular flow, injected resting cells and ballistic parcels remain
three distinct mechanisms; the receipt states the nozzle mode explicitly.

## Ownership, lifetime and commands

- **Authored (persistent):** the optional Setup-v2 root key `equipment`
  `{version:1, valves, drain, nozzle, supply, pump, pipe_capacity}`, validated strictly by
  [`workbench_liquid_equipment.gd`](../../godot/scripts/workbench_liquid_equipment.gd)
  and [`workbench_setup.gd`](../../godot/scripts/workbench_setup.gd). Unknown
  keys, fractional or out-of-canvas geometry and unbounded rates refuse; nothing
  is clipped. A setup without the key keeps exactly its Setup-v2 bytes; an older
  build refuses (never silently drops) a file that has it. Save named start keeps
  the block, including live aim/speed/rate tuning.
- **Transient (never saved):** open/closed state, pipe stock, ledgers and
  observations.
- **Owner:** the simulation worker alone runs the device owner between ticks,
  after the workbench body mask is installed and before `simulation_tick`.
  The main thread queues copied commands through
  `Main.workbench_equipment()` → `CyberSimulationWorker.queue_workbench_equipment()`
  (bounded to 16 queued commands).
- **Commands:** `configure {serial, config}`, `valve {serial, index, open}` (index −1 = every valve),
  `drain {serial, open}`, `nozzle {serial, on}`, `tune {serial, angle, speed, rate}`,
  `stop {serial}` and read-only `observe {observation, regions}` (≤ 4 labelled
  rectangles ≤ 256 × 256, native `water_experiment_observation`). A configure
  carries a strictly newer serial; every other mutating command must carry the
  current serial, so commands from an older configuration or replaced World
  refuse (`stale_configuration`). Refusals never mutate the World and are
  counted in the receipt.
- **World replacement:** an accepted replacement (Restore start, Load, liquid
  policy change, actor edits, New blank) discards queued commands and resets the
  owner; the workbench re-sends the authored block on install, so every device
  restarts closed with the authored supply. Pause freezes the devices; the
  failed-World quarantine is unchanged.
- **Readback:** `lab_context.workbench_equipment` (copied receipt per snapshot)
  plus the existing `lab_context.water_spray.water` native ledger
  (`total` = visible + overfill + ballistic in flight; `expected` = baseline +
  Σproduced − Σconsumed). The same commands and receipt are the stable
  interface a future #531 agent client can use; no agent protocol was added.

## Desktop controls

Shared workbench, **Liquid equipment** rows: **Valve n/N [V]** toggles the
selected valve, **◀ [** / **▶ ]** choose the valve, **All valves**, **Drain [G]**,
**Nozzle [H]**, **Aim − [J]** / **Aim + [K]** (10° steps), **Speed**, **Rate**,
**Stop all**, **Load liquid-lab**, **Load reservoir-lab**, **Valve/Drain/Nozzle at
X/Y** (a valve is added, up to eight; drain and nozzle are replaced), **Supply
cells**, **Pump drain → nozzle**, **Apply supply/pump** and **Remove equipment**.
The status line shows every valve (`O` open, `·` shut, `o`/`c` changing, the
selected one bracketed), drained/injected cells, underwater injections, pipe
stock/capacity and the native Water total with its ledger state; with the pump
on it also shows the loop total. Overlay markers: valves orange (shut) / green
(open), the selected valve thicker, drain blue, nozzle point and aim line.
Typing `liquid-lab` or `reservoir-lab` in the setup name and **Load start**
also opens the built-in start while no user file of that name exists.

In the integrated PAINT/agent candidate, paused **Paint** mode keeps PAINT's
existing shortcut priority: **G** selects Fill, **V** selects Paste, and
**[** / **]** change brush radius. Select the main **Select body** tool to use
the equipment shortcuts. The equipment buttons remain available in Paint mode.

## Built-in liquid-lab apparatus

512 × 512, one 480 × 270 view: an elevated reservoir (120 × 90 Water cells)
with a closed 8 × 4 **bottom valve**; a basin with a bottom drain beside the
outlet; a ledge carrying a passive barrel (Rapier body); a pumped nozzle on the
dry floor beyond a lip, aimed at −141° / 5.5 cells per tick so the spray strikes
the barrel and lands back in the basin. Loading it asks the native validator for
the existing opt-in **Water: inertial** preset (radius 3) and enables ballistic
Water for that World. Either can be refused; the start then keeps the policy it
was given and the nozzle uses resting cells. No global default changes.

A bottom valve was chosen over a side valve: inertial Water gates
horizontal-only moves by coherence, so a 4 × 10 slot in a 4-cell side wall
leaked only about one cell per tick (measured). The bottom opening shows the
reported #361 behaviour — a rising cavity/bubble column above the outlet and a
surface dimple — as vacant-cell displacement, not as a gas-pressure model.

## Built-in reservoir-lab playground

512 × 512, one 480 × 270 view, requesting the existing opt-in **Water: pressure
reference** preset (any preset can be chosen in code/tests). Six valves:

- **A connected tanks:** a full tank and an empty tank share a wall with valve 1
  at its foot. Opening it lets the levels approach each other; closing mid-flow
  freezes both.
- **B cascade:** three bins (full, half, empty) share walls; each shared wall has
  a low valve (2, 4) and a high valve (3, 5). Low valves equalize; a high valve
  passes Water only once it stands above the gate.
- **C sealed tank:** an elevated closed tank with an air pocket, the drain in its
  floor and a vent valve (6) in its lid.
- **D pool:** the nozzle sits submerged near the pool floor, aimed up; with the
  pump on, the sealed tank's drained Water is piped into the pool and raises it.

It is a manually operated starting point: valves, drain and inlet are moved,
added or removed with the ordinary X/Y authoring controls and saved with the start.

## Deckwalker Industry installations

The Industry candidate adds a separate, optional list of installations to
ordinary editable starts. In **Equipment Lab > Machines**, enter the center
X and Y or use **From Paint** on the current selection. Picking an existing
frame selects it. **Add** creates a new ID and **Move** keeps the selected ID.
The panel shows the support and each active port in Play coordinates.
[Frame edits](../../godot/scripts/industry_machine_frames.gd) move or remove
the associated plain Metal when you apply the draft. Select **Keep old Metal**
before moving or removing to retain those Play cells. A different material or
finish at the old site blocks automatic erasure. Occupied destinations, missing
support and excess paint history refuse the change before restart.
**Apply + restart** rebuilds the World. **Save start** preserves the plan and
its initial supplies. Live damage, operation counts, packed modules, remaining
stock and control levels belong to the running World.

[The layout](../../godot/scripts/industry_machine_layout.gd) validates
`deckwalker.industry.machines` as `{version:1,next_id,units}`, with at most
32 units including packed modules. A unit uses a 5 by 3 native Metal frame
or a 9 by 3 conveyor. Put solid Play two cells below the center. **Existing
metal** binds a prepainted frame. Otherwise the owner installs the frame only
on clear, supported Play. Missing Metal disables the unit. A severed footing
requires restoring physical support. Front or rear trim cannot supply it.

| Installation | What advances it |
|---|---|
| Catalogue processors | Up to two exact feeds and products. The second item is one cell above its port. A catalyst checks the 7 by 7 square around the frame. Finite grants 16 accepted operations or 45 seconds installed. Extended multiplies both by four. Persistent removes those limits while retaining feed and clearance checks. |
| Firewarden | Nearby Fire permits a Water pulse. Finite carries 12 sealed pulses and extended carries 48. Persistent spends actual stored Water. |
| Hopper | Holds 1 to 256 full cells of one bin material. Choose Fill, Send or both. With both selected, pending stock has priority over a new feed. |
| Transfer and conveyor | Transfer moves one matching cell between ports within 12 cells of center on each axis. A belt advances a contiguous packet one cell across its top. Supported actors receive the signed surface velocity. |
| Switch and sensor | A switch follows the operator. A sensor samples the inlet for a selected material, a lit Signal Lamp (native state at least 48), or an actor origin within 18 cells. Both publish a level each accepted turn. |

Use one or two source IDs with **All on**, **Any on** or **All off**. A broken
or packed source disconnects its dependents even through inverted links.
Direct switches and sensors are sampled before work. Cascaded signals and
operation results reach peers on the next turn. The last successful cycle
of a finite installation supplies one final sample even if its allowance
or timer runs out. A physical cut or a missing link cancels that sample.
Processing attempts use
1 to 600 turns at 60 Hz. The Industry district connects the grinder output
to two receivers through a selector and a transfer. The same native Sand
cell can enter only one branch.

A switch or sensor can maintain the requested level of one installed valve,
drain or nozzle using the existing serial-checked command interface. Only one
Industry driver is allowed per target. Manual commands or older one-shot
links can change a device until the driver samples it again. Loss of the
driver requests closure. Removing the target disconnects the source. Actual
gate displacement, pumping, pipe limits and nozzle emission still belong to
the liquid owner. **R** and **0** exchange Water with a nearby nozzle through
the runner's bins.

During runner play choose a build in the machine menu. **J** places it on
clear support to the aim side. With limited materials a new frame costs 15
Metal or 27 for a conveyor. Aim within 18 cells for **I** to toggle, **K** to
pack an intact unit or **H** to repair missing cells with Metal. Foreign
material blocks repair. **7** and **8** load or unload one full cell at a
time. Placing a packed kind reuses its ID, recipes, links, wear and contents
before making another unit. Packing and placing each advance its generation.
Swapping the held tool leaves these installations running.

[The owner](../../godot/scripts/industry_machines.gd) runs in the accepted
physical equipment turn before runner commands. It checks body masks, feed
and output before spending stock. Product writes precede feed removal with
readback and reserved compensation. The plan shares a bound of 8,192 cell
reads and 192 writes per turn. Receipts report actual cycles, support faults,
remaining allowance and copied belt surfaces. Transport books native cells
by material. It refuses partial or overfilled Water, damp absorbent powder,
depleted Rich Loam or Thirst Moss and grown Trellis segments. A fresh output
cell starts with native defaults for heat, motion and smart state. Mounted
frames stay at fixed cell coordinates until packed.

Automatic intakes leave registered frame cells and each center footing
in place. A hopper, transfer, processor or belt reports `protected_frame`
or `protected_support` when it would take one as feed. Packing releases
those addresses. Placing the module reserves its new footprint. Cutting
tools and native destruction can still remove the real cells.

### Focused Industry controls

Windows headless checks on 2026-12-31 used the Industry working tree based
on `cca90f7925`, Godot 4.7 stable `5b4e0cb0f`, Rapier2D 0.35.2 and native
SHA-256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`.
Run `godot --headless --path godot --quit-after 2100 -s res://tests/TEST.gd`
with the test names and arguments below. These controls cover local native
behavior and joined turns. Rendering and packaged builds require separate checks.

- `test_industry_machines` uses one diagnostic worker for bounded installation,
  recipes, cut and restored links, a real valve, Water to Moist Cell to Signal
  Lamp feedback, living cells, stock recovery, final-cycle delivery, protected
  intakes, panel sizes and JSON round trips.
- `test_industry_machine_workbench` and `test_industry_machine_belt` use
  `-- --pilot-by-instance --desk --lighting --independent-simulation --yard-workers=6`
  for Course receipts, pack and reinstallation, tool swaps and a runner
  activating the conveyor underfoot.
- `test_industry_machine_district` uses
  `-- --map=industry --pilot-by-instance --desk --lighting` to switch the
  installed grinder between stores, account for goods and verify belt delivery.
- `test_industry_machine_author` uses the same district flags for paused Lab
  input, frame move and removal, blocked destinations, overlay and setup save
  and reload, live switch readback and the finite 16-cycle allowance.

## Limits and known gaps

- Measured leak rate through the liquid-lab's 8-cell bottom valve is about
  3 cells per tick under inertial Water (law unchanged); FreeMass, whole-cell and
  pressure Water drain it noticeably faster (see the dated evidence).
- The underwater inlet adds volume, not pressure: there is no public native call
  that adds PressureFlow overfill at depth, so a true pressure point/jet needs a
  separate native API.
- At rate 2 the spray registers native body contacts on the barrel but pushes it
  only ~0.5–0.7 cell in 240 ticks; raise **Rate** for a visible shove.
- Shared Workbench exposes the device command and receipt interface to the
  physical runner. Generated placement (#542) and an agent protocol (#531)
  remain outside this equipment contract.
- The pre-implementation #361 source-admission lock (`in_tools_current_main_admission.py`)
  pins `simulation_worker.gd`; this implementation changes that one authority
  additively, so the lock reports drift by design. It was not repinned or weakened.
