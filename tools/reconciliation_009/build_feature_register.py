#!/usr/bin/env python3
"""Produce the 009 controlling register from authenticated PR and Git metadata.

Blob equality is recorded only as source evidence. It never awards a functional
pass. Programme dispositions and omissions are explicit reviewed inputs below.
"""
from __future__ import annotations
import argparse
import datetime as dt
import json
import re
import subprocess
from pathlib import Path

DISPOSITIONS = [
    'Integrated and functionally verified',
    'Integrated but awaiting resulting-source qualification',
    'Partially integrated, with named omissions',
    'Required outstanding integration',
    'Experimental, retained as opt-in',
    'Superseded by an authenticated equivalent implementation',
    'Blocked by a specific technical dependency',
]

# slug, title, PR population, selected PRs, next stage, source path expression,
# actual feature scope, entry point, named remaining obligation.
GROUPS = [
 ('foundation','Cumulative native foundation',[878,925,966,974,976,889,892,894,895,896,905,958,930,932],[974,966,925],9,r'(world\.(cpp|hpp)$|scheduler_geometry|settled_world_discovery|cyber_native_cell_world|cyber_prepared_liquid_world|workbench_native_tick_owner)',
  'Native World ownership/performance, C2048 construction, stable lifecycle and cumulative source foundation.',
  'Ordinary Workbench and existing C2048 construction selector.',
  'Three-lineage resulting-source build/interaction evidence; later gameplay programmes are separate rows.'),
 ('objectshard','ObjectShard M5',[917,924,941,965,956,960,961,962,964,959,908,907,906,903,902,901,851,865,866,850,797,852,754],[965,941,961,960],10,r'(object_shard|objectshard_m5|mechanical_interval_session|material_mechanical_compat)',
  'Full/compact/native debris representations, continuing destruction, exact custody, recutting, deposition, retirement and reuse; selected corrective contact lineage.',
  'Destruction Laboratory and ten authored M5 environments, including Recut Workshop; ordinary Workbench admission remains an explicit gate.',
  'Newest 005-C actual-engine continuing_mixed, native_contact_support and cut_geometry_boundaries failures; full cumulative M5 qualification and owner acceptance.'),
 ('megaflora','Megaflora and botanical performance',[887,945,967,969,926,876,868,864,862,827,843],[967,969,945,887],11,r'(megaflora|botanical|living_landscape|material_catalogue|material_rules)',
  '198-slot material catalogue, 31 flora species, landscapes, botanical scheduling, mature traversal and ordinary material hotpath.',
  'Materials and Living Landscapes in ordinary Workbench; latest landscape additions need cumulative admission.',
  'Latest #945/#967/#969 source deltas and original forest, growth, resting/cut, ordinary-tail gates; no inference from catalogue count.'),
 ('pixeltanks','PixelTanks pressure support',[943,860,847,818,829,832],[943],13,r'(pixeltank|terramechanic|track_lab|granular_contact_response)',
  'Tracked vehicles, virtual tracks, repeated-load bearing geometry and full-footprint soil redistribution.',
  'PixelTanks engineering landscapes and vehicle controls.',
  'Latest pressure-support implementation and loaded climbing/terrain bearing tests remain outside foundation.'),
 ('pixelboats','PixelBoats maritime',[940,968,816,814],[968,940],13,r'(pixelboat|maritime|hydrodynamic|flooding)',
  'Wet-flow hydrodynamics, coupled flooding, towing/rescue, differentiated vessels and expedition environments.',
  'PixelBoats/ocean scenarios with Water settings accessible during play.',
  'Latest maritime 004/005 implementation, full ocean controls and owner-observed 5–12 FPS adverse evidence.'),
 ('pixelflyers','PixelFlyers atmospheric',[952,861,844,820,833,828],[952],13,r'(pixelflyer|airframe|atmosphere|flight_model|wind_)',
  'Weather sampling, pressure steering, damage-linked flight and expedition gallery.',
  'PixelFlyers and Arcadelander-compatible STRATA vehicle selection.',
  'Latest atmospheric/admission implementation and weather/damage/vehicle integration tests.'),
 ('rapier_ccd','Rapier CCD corrections',[916,933,937,899],[937,933,916],10,r'(rapier|ccd|relative_convex|momentum)',
  'Selected repaired backend and relative-motion time-of-impact experiments; compound-shape limitations remain distinct.',
  'Selected Rapier backend and retained CCD laboratories.',
  'Authenticate applicable backend patch/build inputs; Ball/Cuboid fixes do not prove compound M5 case0291.'),
 ('rapier_ownership','Mechanical ownership and Rapier research',[885,863,856,857,858,855,854,846,825,835,836,809,808,811,810,812,826,831,869,891,897,886],[886,863,856],10,r'(rapier_owned|physics_bridge|mechanical_|terrain_bridge|physics_session)',
  'Main-thread mechanical authority, generation-fenced commands, shared consumer intervals and separate native/Rapier pools. Upgrade and semantic reconstruction experiments remain separate.',
  'Ordinary mechanical Workbench and explicit experimental laboratories.',
  'Reconcile M5 and vehicle consumers without promoting experimental 0.36.1 substitution or opaque-state continuity claims.'),
 ('waveflow','Claude WaveFlow',[672,676,677,678,679,922,929],[922,929,679,678,677,676,672],9,r'(water_wave|wave_flow|ballistic_water|workbench_water|water_feel|waterwall|water_wall|world_wave)',
  'Accepted spill/ledge/deep-feed/crest/downhill waves and floating Oil; Fast Lip 3 rounds, coast256, throw512, budget1024, capacity32768.',
  'Water Lab, ordinary Workbench Water controls and direct Fast Lip selection.',
  'Actual staged/applied native readback, prepared-world capacity, solver transitions and original vertical/angled/shallow Waterwall controls.'),
 ('pressureflow','Accepted PressureFlow',[920],[920],9,r'(pressure_flow|pf_|workbench_water|ballistic_water)',
  'Accepted #920 pressure solver, PF bulk inertia and pour8/capacity32768 reference; existing settings preserved.',
  'Water Lab PF solver, inertia, numeric pour and optional Fast PF gas controls.',
  'OWNER HOLD: persistent oscillation/spiking, connected columns, Fast PF gas, sealed/evacuated atmospheres and C2048 Sand/Water compartment exhaustion. No redevelopment in009.'),
 ('water_dynamics','Water Dynamics',[947],[947],9,r'(workbench_water|water_dynamics|water.*profile|water.*gallery|water.*comparison)',
  'Selected qualified product profiles and comparison environments, preserving fine/reference and experimental choices.',
  'Water Lab gallery and profile controls.',
  'Selected product54f5c626 is distinct from later PR head9f42706e; later work requires explicit selection and resulting-source qualification.'),
 ('native_authoring','Native creative authoring',[949,950],[949,950],9,r'(authoring|taper|brush|row_span|native_edit)',
  'Batched authoritative native edits, Taper Line and native/scalar alternatives; bounded row-span successor.',
  'Ordinary Workbench paint/edit tools and Taper Line preview/application.',
  '#949/#950 product paths are in#970 consolidation. Exact authoritative row-copy body, native oracle and application benchmark survive; the donor workflow is consolidated into native-creative-authoring-003.yml. Resulting-source authoring/Taper tests remain required.'),
 ('strata','STRATA environments and district sampler',[946,953,785,776],[946,953],12,r'(strata|district|worldgen|world_generation)',
  'Seventeen seeded layered environments plus separate opt-in hierarchical native district sampler.',
  'STRATA environment selector, layer/optics/authoring controls.',
  'Seventeen#946 environments must survive009; #953 GEN-007 district sampler remains separate opt-in admission.'),
 ('world_continuity','World continuity and RAMCACHE',[942,745,725],[942,745],12,r'(world_continuity|resident|ramcache|area_|persistent_area)',
  'Persistent authored areas, bounded catch-up, predictive residency and seven-area expedition.',
  'RAMCACHE/world continuity environment and persistent area controls.',
  'Latest#942 predictive residency and expedition work; accepted older RAMCACHE alone does not establish preservation.'),
 ('wet_sand','Wet Sand',[955],[955],9,r'(wet_sand|workbench_water|material_rules|material_state)',
  'Opt-in native wet Sand for standard Water solvers.',
  'Ordinary Workbench Wet Sand toggle and controls.',
  'Keep opt-in, confirm applied setting and solver-compatible state/persistence on resulting source.'),
 ('material_primitives','Composable material behaviour primitives',[963],[963],9,r'(material_behavio|material_primit|material_state|workbench.*material)',
  'Ten explicitly opt-in composable material behaviour primitives.',
  'Workbench material primitive controls.',
  'Retain opt-in controls and original primitive tests; no default promotion or unqualified material semantics.'),
 ('material_renaissance','Material Renaissance original programmes',[823,813],[823,813],11,r'(material_|materials_lab|living_pixel|reaction|critter)',
  'Original experimental materials, finite growth/repair, circuits, plants, spores and critters; six successor primitives.',
  'Materials Lab and authored material galleries.',
  'Reconcile original interaction/appearance and performance obligations with latest botanical catalogue, not IDs alone.'),
 ('salva','Salva hybrid liquids',[923,938,951,893,888],[951,938,923],12,r'(salva|particle_liquid|hybrid_liquid)',
  'Experimental particle liquids, Oil, coarse Sand boundary, terrain ownership and hybrid cell coupling.',
  'Explicit Salva Workbench/laboratory selection.',
  'Separate experimental backend/coupling integration and exact native/runtime builds; retain opt-in and physical limits.'),
 ('thermodynamics','Thermodynamics',[890,900,859],[900,890],12,r'(thermo|thermal|energy_ledger)',
  'Bounded native thermal authority, conservative energy ledger and transport without changing8-byte Cell.',
  'Thermodynamics laboratory and explicit experimental integration route.',
  'World/energy state integration, persistence and source-matched numerical gates remain separate; no full-world allocation assumption.'),
 ('web_desktop','Web/Desktop convergence',[912,927,931,904,910,909,875,824,830,805,834],[931,927,912],14,r'(web_|web/|wasm|runtime_manifest|threaded|browser)',
  'Shared architecture, runtime custody, browser ownership/startup and desktop delivery; browser UX experiments retained separately.',
  'Desktop Workbench and existing browser export/launch routes.',
  'Final cumulative source native/WASM compatibility, browser startup and portability qualification; donor outcomes are historical.'),
 ('workbench_art','Workbench and Art reliability',[939,944,935,934,928,921,913,919,918,880,879,884,883,881,874,872,871,873,798,848,800,799,796],[939,944,880],9,r'(workbench|art_|session_|save_|feature_navigation)',
  'Save integrity, session/retirement ownership, menus, Art recovery, readiness and interaction fixes.',
  'Ordinary Workbench, Art panel, save/reopen, settings and launcher navigation.',
  'Relevant #971 Workbench/Art residuals are joined. Complete broader original Art/session cohorts and native-burst save/reopen qualification; preserve the recorded targeted ownership and scalar author/reopen results.'),
 ('ci_delivery','CI and runtime delivery',[877,936,957,867,845,794,793,870,853,788],[936,877,957],14,r'(^\.github/|tools/ci/|custody|package_windows|runtime.*provenance|publication)',
  'Bounded source-built CI, retry/artifact custody, strict runtime provenance and portable Windows packaging.',
  'Existing008 Windows evaluator producer/application/package qualification workflows.',
  'New cumulative source requires fresh native/extension/runtime custody; no inherited or relabelled executable qualification.'),
 ('feature_consolidation','Five-feature consolidation',[970],[970],9,r'(taper|strata|workbench_water|native.*author|portfolio)',
  'Existing consolidation of#949/#946/selected#947/#914/#915.',
  'Ordinary Workbench creative, Water and STRATA controls.',
  'Three-way source reconciliation is complete. Broader original feature cohorts and cross-platform product qualification remain; retain the bounded resulting-source receipts.'),
 ('portfolio_consolidation','Parallel portfolio consolidation',[971],[971],9,r'(primitive|wet_sand|workbench|art_|tools/ci/)',
  'CI/backlog closure, opt-in material primitives, wet Sand and Workbench/Art residuals.',
  'Workbench material and creative panels plus CI interfaces.',
  'Overlap with #974/#970 is resolved in the common source. Complete broader original portfolio cohorts and cumulative runtime qualification.'),
 ('portfolio_documentation','Portfolio and map authoring documentation',[914,915,911,898,802,821,822,784],[915,914],9,r'(tools/.*(portfolio|retriev|doc)|docs/)',
  'Mature map authoring guides, source-bound portfolio/retirement records and admission decomposition.',
  'Documentation index and retained owner/developer guides.',
  'Controlling009 register supersedes planning scope only; historical evidence and feature obligations remain retained.'),
 ('rendering','Rendering and observer performance',[972,973,948,815,804,882,849],[972,973,948],14,r'(shader|render|netgraph|material_emission|material_palette)',
  'Existing shader execution/presentation reductions and explicit observer-cost experiments.',
  'Current renderer and diagnostics controls.',
  'Preserve selected008 implementation. Additional optimisation is owner-deferred; no graphical renaissance in009.'),
 ('pubpres','Physical progression and presentation',[767,757,719,682],[767],12,r'(pubpres|physical_actor|progression|presentation|feature_navigation)',
  'Physical-actor Workbench progression, presentation and playable recovery.',
  'Combined feature launcher, Workbench physical actors and progression scenarios.',
  'Audit recent updates of old PRs against actual cumulative routes and original regression populations.'),
 ('swarm','GENTEK reciprocal Swarm',[716,715,625,729,673,674],[729],9,r'(swarm|gentek|reciprocal|architecture)',
  'Opt-in self-assembling architecture proofs and reciprocal Workbench Swarm integration.',
  'Architecture/Swarm Workbench routes where explicitly enabled.',
  'Accepted#729 reciprocal user route is present. Earlier#673/#674 are separate experimental corpus/evidence PRs, not Water; their historical limits remain. Original reciprocal input/ownership tests need resulting-source renewal.'),
 ('actor_compose','Actor Compose recovery',[748,746,742,762],[762],13,r'(actor.*(compose|sandbox|config)|physical_actor|workbench_actor)',
  'Actor configuration, continuous play, pilot control and retained64-body application capacity.',
  'F5 actor configuration and continuous-play sandbox.',
  'Preserve recent recovery changes and original actor replacement/retirement tests; no change to32768 rectangle cap.'),
 ('material_audition','Live material audition',[768],[768],12,r'(material_audition|audition)',
  'Current-scene authoritative native material audition.',
  'Workbench Materials audition.',
  'Verify latest donor audition path and current World ownership; original source-specific qualification remains separate.'),
 ('architecture_square','2048 square architectural Workbench',[688],[688],12,r'(architecture|gentek|2048)',
  'Bounded2048-square architectural Workbench authoring.',
  'Architecture Workbench world/profile selection.',
  'Verify source defaults, bounded placement and existing application interaction after combined integration.'),
]

GROUPS += [
 ('art_roster','Accepted Art model roster',[756],[756],9,r'(art_batch_panel|art_model_roster)',
  'Curated LM Studio and NVIDIA model choices with literal custom identifiers and isolated provider settings.',
  'Workbench Art panel provider/model selectors.',
  'Already admitted through accepted main. Current rosters and controls were source-inspected; fresh current-source Art model-roster execution remains due.'),
 ('art_local_failure','Accepted Art local failure/close handling',[765,766],[765,766],9,r'(art_batch_panel|art_provider|art_local_close|art_invalid_local_model_close)',
  'Bounded unavailable-local-server and invalid-model request lifecycle, cancellation and hidden-panel work.',
  'Workbench Art panel Stop/close and local provider failure paths.',
  'Already carried through accepted Art integration. Current cancel/cancel_owned and HTTPRequest release were inspected; renew original local-failure/close tests on resulting source.'),
 ('art_workbench_final','Accepted final Art Workbench',[773],[773],9,r'(art_(batch_panel|conversation|provider|redaction|request|response|owner)|run_art_workbench_final|art_panel_ui)',
  'Recoverable Art conversations, request/response preparation, clipboard/paging, redaction and evaluator delivery.',
  'Workbench Art, Conversation, provider controls and owner evaluator.',
  'Accepted implementation retained with later reviewed maintenance. Original source predicates remain; current-source comprehensive Art cohort is not yet rerun.'),
 ('ambient_living','Accepted Ambient inhabitants',[775,779],[779,775],9,r'(ambient|physical_actor_session|workbench_actor_(panel|catalog)|workbench_setup)',
  'Opt-in autonomous actors, spatial memory, personality/drives, peer observations and settlement authoring.',
  'Workbench actor Ambient profile editor and authored Ambient examples.',
  'Both accepted programmes have no missing product paths. Actual memory/engine/actor wiring was inspected; renew current-source group, editor, native example and lifecycle tests.'),
 ('world_steer','Accepted collaborative Architecture M6–M7',[777],[777],9,r'(architecture_|batch_lab|native_curated|native_detail|native_module)',
  'Collaborative native architecture, rich parts, staged construction and bounded delegation.',
  'Workbench Architecture and Batch Lab; proposal, preview and stage approval controls.',
  'Accepted implementation retained. Old godot/batch_lab/.gitattributes was relocated by accepted integration, not a missing product feature. Current source stage/proposal wiring inspected; full original cohort remains due.'),
 ('art_architecture_join','Accepted combined Art/Architecture recovery',[780],[780],9,r'(art_(authoring|collaboration|batch)|architecture_|workbench_combined_authoring)',
  'Owned Art proposal transport, native preview/application and collaborative Architecture integration.',
  'Workbench Art collaboration page and Architecture stages.',
  'All product paths retained; current request/preview/approve/cancel signal and generation ownership wiring inspected. Original combined authoring tests await resulting-source renewal.'),
 ('goblin','Accepted Goblin discovery and audit storage',[781,786],[781,786],9,r'(goblin|workbench_file_transaction)',
  'Gameplay discovery/replay and failure-safe evidence storage preserving prior audits on buffered-write failure.',
  'tools/gip014/Open-goblin.ps1 and the Goblin application controls.',
  'Goblin002 product implementation remains exact; later transaction helper preserves staged write/flush/verification/replacement. Current-source discovery and storage fault tests remain due.'),
 ('ultima','Outstanding Ultima documentation and failure-safe tools',[783],[783],14,r'(knowledge_retrieval|evidence_custody|ultima|recorder|tower_observation|microscenario|retrieval|^docs/)',
  'Failure-safe authoring/diagnostic storage, trusted retrieval and evidence custody, plus documentation and qualified launcher apparatus.',
  'Recorder, MicroScenario/Tower diagnostics, retrieval CLI and proposed Ultima evaluator.',
  'Not accepted or fully transplanted. Concrete missing paths include tools/docs/{knowledge_retrieval,evidence_custody,evaluate_knowledge,evaluate_holdout}.py, recorder/capture/tower fault fixtures, Ultima and diagnostic-storage qualification tools; see boundary-source-audit.json.'),
]

# These are reviewed engineering decisions, never classifications computed from
# matching filenames, blob presence or Git ancestry. Source inventories below
# are supporting evidence only. A subsequent checkpoint updates review.json.
REVIEWED_DISPOSITIONS = {
 'foundation':1,'objectshard':3,'megaflora':2,'pixeltanks':3,'pixelboats':2,
 'pixelflyers':3,'rapier_ccd':3,'rapier_ownership':1,'waveflow':1,
 'pressureflow':1,'water_dynamics':1,'native_authoring':1,'strata':2,
 'world_continuity':2,'wet_sand':4,'material_primitives':4,
 'material_renaissance':2,'salva':3,'thermodynamics':3,'web_desktop':2,
 'workbench_art':1,'ci_delivery':1,'feature_consolidation':1,
 'portfolio_consolidation':1,'portfolio_documentation':1,'rendering':2,
 'pubpres':1,'swarm':1,'actor_compose':1,'material_audition':1,
 'architecture_square':1,'art_roster':1,'art_local_failure':1,
 'art_workbench_final':1,'ambient_living':1,'world_steer':1,
 'art_architecture_join':1,'goblin':1,'ultima':3,
}
SOURCE_REVIEW = {
 'objectshard':'Mature M5 is absent from the published 009 foundation/Water checkpoint. Older coherent ObjectShard source paths are not M5 integration. Isolated candidate935e91f8febbc21a088764d9557dde8c79b311db contains the actual R5/material scaffold and005-C corrective source; admission awaits review/build evidence.',
 'pressureflow':'Accepted#920 implementation is retained in the common foundation. Known owner-deferred physical defects are limitations, not missing feature integration. No solver redevelopment is selected.',
 'native_authoring':'Native authoring and Taper Line are recovered through#970/#949. #950 World::copy_stored_authoring_row is byte-exact to the selected product; current slice dispatcher uses it only for explicitly enabled capture/preflight and leaves Apply authoritative. Both original row oracle and hotpath004 application benchmark are byte-exact, with the latter registered in native-creative-authoring-003.yml rather than a separate004 workflow. See native-authoring-source-audit.json.',
 'art_roster':'Current ArtBatchPanel defines curated LM_STUDIO_MODELS/NVIDIA_MODELS, preserves custom IDs and populates provider/model controls; original roster test remains.',
 'art_local_failure':'Current ArtProvider has cancel/cancel_owned, releases HTTPRequest via cancel_request/queue_free and guards request identity; original invalid-model/local-close tests remain.',
 'ambient_living':'Current AmbientEngine imports AmbientMemory, configures/advances memory and personality/drives, while PhysicalActorSession configures Ambient profiles and Workbench mounts the profile editor. Neither old PR is a missing feature.',
 'world_steer':'Current Workbench mounts ArchitectureStagePanel/BatchLab; ArchitectureWorkflowPanel retains proposal, Art proposal, stage review and approval signals. Core accepted paths are retained; the old nested attributes file is not runtime behavior.',
 'art_architecture_join':'ArtCollaborationSession binds request, inspect, preview, approve, skip and cancel signals, retains generations and owned provider request IDs; Workbench mounts Art collaboration.',
 'goblin':'GoblinController still runs discovery campaigns and uses FileTransaction for every retained audit write. FileTransaction checks flush errors, verifies staged bytes and only then performs native atomic replacement; Goblin002 product code is exact to the selected donor.',
 'ultima':'The explicit changed-file comparison finds24 missing product/test/tool paths, not merely non-ancestry. Boundary audit names each path. Accepted portions elsewhere do not establish complete Ultima preservation.',
 'swarm':'Current SharedWorkbench creates/mounts WorkbenchReciprocalPanel through the Reciprocal assembly button, passes native installation acknowledgements, routes source world input, refuses history changes while the session is busy and cancels the experimental generation on exit. Accepted#729 route is retained; older standalone corpus evidence is not treated as current behavioral qualification.',
 'actor_compose':'Current SharedWorkbench exposes Configuration and open_actor_composition, while WorkbenchActorCatalog/Control retain policy/identity validation, native apply acknowledgement, generation invalidation and64-body capacity. Original configuration/continuous-play tests remain applicable; this review does not claim their resulting-source execution.',
 'material_audition':'SharedWorkbench mounts MaterialAuditionController to the current scene, validates demo installation and reports the separate saved audition profile. Native CyberNativeCellWorld binds get_material_audition_state/apply_material_audition and includes material_audition_adapter.inc. This preserves actual native authority rather than a UI-only label.',
 'architecture_square':'SharedWorkbench opens the live ArchitectureStagePanel, which mounts the compiler/session, rich modules, proposal workflow, preview and approval. Accepted2048 square source remains; no new world capacity expansion was introduced.',
 'portfolio_documentation':'Both map-authoring guide set and source-bound backlog register/retrieval documents are present in the cumulative tree. Their exact document/tool paths are enumerated rather than omitted by a generic source-code filter. The new009 register governs future integration while retaining prior records.',
}

OVERRIDES = {
 947:'54f5c6262127045820db8b59e403685b62487d77',
 929:'260e8242b4af6c49f5a678cc7d5f627e80bc4751',
 960:'33ad6feabe6ca86559078074425d66829166c528',
 961:'852830b74f04d80b16a7935106a6c2c6227985eb',
 967:'7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11',
 969:'5bc97d68d466b04d4f37a970859ef3190e3eb94e',
 968:'670855ce1442411cce0728fd4e4634bc682529c6',
 900:'1785ecff4abb06623db4ecf193b5ed2fdc6d31db',
 952:'b0acff0546d80acf076e965ea610720314e5f2bc',
 951:'d3e828048673cb3b88fe70dcc267b7c221748194',
}
HISTORICAL = {
 'objectshard': 'R5 run47554499215 executed7/7 jobs and original cross-platform programmes, while cases0010/0307 and0291 retained physical failures.005-C run47664616450: native normal/sanitizer/MSVC and32 original-population jobs successful; both actual-engine campaigns failed continuing_mixed, native_contact_support and cut_geometry_boundaries. Each matched-performance campaign executed168/168 processes. No universal mechanical equivalence or owner acceptance.',
 'megaflora': 'Catalogue/landscape qualification and mature native timings are historical source-specific evidence. Original botanical cost, large-forest, ordinary-material tail and early-cut/maturity failures remain retained; latest source must be reviewed independently.',
 'water_dynamics': 'Owner-selected54f5c626 is the qualified product in#970. Later9f42706e PR head describes a newer006 branch and is not automatically selected.',
 'pressureflow': 'Accepted#920 merged05e8049054bc3b7ef8c87a809ffd1c57fcba972e. Owner physically observed008 defects; these remain outstanding and deferred, not repaired by009.',
 'waveflow': 'Original#672/#676–679 were merged. Their existence in ancestry is not current behavioral qualification. Selected#922/#929 carry Fast Lip and actual capacity/transition handling.',
 'pixelboats': 'Latest maritime development remains Draft/HOLD. Owner observed5–12FPS in ocean and loss of Water controls; retain as adverse evidence.',
 'rapier_ccd': 'Fixed-wall Ball/Cuboid and relative-motion experiments have bounded evidence; compound M5 occupancy failures are independent. No blanket CCD pass.',
 'thermodynamics': 'Selected executed product1785ecff4abb06623db4ecf193b5ed2fdc6d31db differs from evidence head2cbb44fbd18296e9693244963f42d0556655d760. Historical Linux, MSVC and sanitizer runs reported20707 integrated assertions, plus8558/1037 original controls. Scope is sealed authored serial3..512 with Wall/Glass/Sand/Metal/Water; it does not confer Wave/PF, coherent body, gas, biological or public thermal persistence authority.',
 'swarm': 'Accepted reciprocal integration#729 is distinct from the older experimental100-case corpus#673 and evidence child#674. Those two numbers in the shorthand672–679 range concern Swarm, not Water. Their corpus conclusions remain source-specific.',
}

SELECTION_NOTES = {
 947:'Owner-selected qualified product54f5c626; newer006 PR head is not selected.',
 929:'Selected Fast Lip integration preflight product; later publication head retained separately.',
 960:'Material/mechanical engineering source33ad6fe; evidence-only successor8ba5301 is not the product.',
 961:'Functional R5/material join852830b; native/liquid qualification16a6cf59 and runtime-workflow publication314b2a2 are separately authenticated, not substitute product claims.',
 967:'Immutable qualified Megaflora product7ce9fe40; later head d17524a2 changes delivery/observer/admission material.',
 969:'Retained C implementation5bc97d68; later head e1615dfc is publication. No final native selection or cumulative admission is claimed.',
 968:'Retained CP10 maritime product670855ce; later publication head51948269 remains recorded.',
 900:'Executed thermal product1785ecff; later2cbb44fb is evidence publication.',
 952:'Atmospheric productb0acff05; later9d65055d is admission/publication work requiring separate review.',
 951:'Hybrid candidate productd3e82804; two-parent integration3ec97431 and publication8a62ea87 remain distinct.',
 965:'Latest authentic005-C product source35a741e8; actual-engine failures remain explicit and do not become a completed M5 claim.',
}

DOCUMENTATION_PATHS = {
 'docs/README.md',
 'docs/operations/map-authoring-design-and-materials.md',
 'docs/operations/map-authoring-native-layers-and-programmes.md',
 'docs/operations/map-authoring-validation-and-acceptance.md',
 'docs/operations/map-authoring-walkthrough.md',
 'docs/operations/cybersand-codex-development-handover.md',
 'docs/reference/retrieval-corpus.json',
 'docs/reference/retrieval-index.md',
 'docs/reference/retrieval-questions-map-authoring.json',
 'docs/reference/retrieval-questions-backlog-register.json',
 'docs/reference/status-and-roadmap.md',
 'docs/tools/backlog-register.md',
 'tools/portfolio/backlog_register.py',
 'tools/portfolio/test_backlog_register.py',
 '.github/workflows/documentation.yml',
}

def git(*args: str) -> str:
    return subprocess.check_output(['git',*args],text=True).strip()

def tree_map(ref: str) -> dict[str,str]:
    out={}
    for line in git('ls-tree','-r',ref).splitlines():
        meta,path=line.split('\t',1)
        mode,kind,sha=meta.split()
        if kind=='blob':out[path]=sha
    return out

def commit_identity(ref: str) -> dict[str,str]:
    sha=git('rev-parse',f'{ref}^{{commit}}')
    raw=git('cat-file','-p',sha)
    return {'commit':sha,'tree':raw.splitlines()[0].split()[1]}

def polish_human_prose(markdown: str) -> str:
    """Space prose while preserving code, paths, URLs and source identifiers."""
    protected=r'(`[^`]*`|https?://[^\s)]+|\b(?=[0-9a-fA-F]*[a-fA-F])(?=[0-9a-fA-F]*[0-9])[0-9a-fA-F]{4,64}\b)'
    def plain(text: str) -> str:
        text=re.sub(r'(?<=[A-Za-z0-9])(?=#\d)', ' ', text)
        text=re.sub(r'#(\d{3})(?=00[0-9]-)', r'#\1 ', text)
        text=re.sub(r'(#\d{3})(?=[A-Za-z])',r'\1 ',text)
        text=re.sub(r'\b(source|from|through|head|product|checkpoint|donor)(?=[0-9a-f]{4,40}\b)',r'\1 ',text)
        nested=re.split(protected,text)
        for index,value in enumerate(nested):
            if index % 2:
                if not value.startswith(('`','http')): nested[index]='`'+value+'`'
                continue
            value=re.sub(r'\b([A-Za-z][a-z]{2,}|at|to|as|by|in|on|of|GCC|MSVC)(?=\d)',r'\1 ',value)
            value=re.sub(r'([:;])(?=\S)',r'\1 ',value)
            value=re.sub(r',(?=\S)',lambda match: ',' if match.start()>0 and value[match.start()-1].isdigit() and re.match(r'\d{3}(?:\D|$)',value[match.end():]) else ', ',value)
            value=re.sub(r'(?<=\d)(?=(?:checks|assertions|failures|passes|native|profiles|adverse|cases|slots|atoms|rectangles|bytes|byte|rounds|translation|environments|original|physical|qualified|jobs|worldgen|default|opt|full|PRs?|PASS|FAIL|TU|Main|Native|M5|World|Water|Wave|STRATA|Workbench)\b)',' ',value)
            value=re.sub(r'\b(M5|R5|PF|C2048|005-[ABC])(?=[A-Za-z])',r'\1 ',value)
            value=re.sub(r'(?<=[a-z])(?=(?:M5|R5|PF|STRATA)\b)',' ',value)
            nested[index]=value
        return ''.join(nested)
    parts=re.split(protected,markdown)
    for index,text in enumerate(parts):
        if index % 2:
            if not text.startswith(('`','http')): parts[index]='`'+text+'`'
        else: parts[index]=plain(text)
    result=''.join(parts)
    result=re.sub(r'([;:.])(?=`)',r'\1 ',result)
    return result

PROSE_FIELDS = frozenset((
    'original_functional_scope','summary','selection','known_limitations',
    'route','availability','verified_scope','kind','source_review',
    'outstanding_integration_dependencies','named_omissions','scope_note',
    'qualification_status','verified_functional_scope','scope',
))

def polish_programme(value, field=''):
    if isinstance(value,dict):
        return {key:polish_programme(item,key) for key,item in value.items()}
    if isinstance(value,list):
        return [polish_programme(item,field) for item in value]
    if isinstance(value,str) and field in PROSE_FIELDS:
        return polish_human_prose(value)
    return value

def main() -> None:
    parser=argparse.ArgumentParser()
    parser.add_argument('--inventory',type=Path,required=True)
    parser.add_argument('--result-ref',required=True)
    parser.add_argument('--output',type=Path,default=Path('docs/operations/cumulative-feature-reconciliation-009'))
    parser.add_argument('--review',type=Path,help='Explicit reviewed programme evidence/decisions for this exact checkpoint')
    args=parser.parse_args()
    inventory=json.loads(args.inventory.read_text())
    review_path=args.review or args.output/'review.json'
    review=json.loads(review_path.read_text()) if review_path.exists() else {}
    prs={p['number']:p for p in inventory}
    result_identity=commit_identity(args.result_ref)
    required_source=review.get('required_retained_source')
    if required_source and subprocess.run(['git','merge-base','--is-ancestor',required_source,args.result_ref]).returncode:
        raise ValueError('Reviewed evidence requires its named admitted source in retained ancestry')
    current=tree_map(args.result_ref)
    covered={}
    rows=[]
    for slug,title,population,selected,stage,pattern,scope,entry,omission in GROUPS:
        selected_rows=[];donor_paths={};tests=set()
        for number in selected:
            if number not in prs:continue
            p=prs[number];sha=OVERRIDES.get(number,p['head'])
            ident=commit_identity(sha)
            selected_rows.append({'pr':number,'url':f'https://github.com/techrote/cybersand/pull/{number}',**ident,'published_head':p['head'],'published_head_tree':p['tree'],'selection':SELECTION_NOTES.get(number,'Latest authenticated published checkpoint; not automatically qualified')})
            paths=tree_map(sha)
            for path,blob in paths.items():
                include=(path in DOCUMENTATION_PATHS) if slug=='portfolio_documentation' else (re.search(pattern,path,re.I) and not path.startswith('docs/'))
                if include:
                    donor_paths.setdefault(path,[]).append({'pr':number,'commit':sha,'blob':blob})
                    if '/tests/' in path or path.startswith('tools/') and re.search(r'(test_|_test\.|qualif|regress|fixture|readback|thermodynamics_preflight/.+\.cpp)',path):tests.add(path)
        implementation=[]
        for path,donors in sorted(donor_paths.items()):
            if path.startswith(('native/','godot/','tools/','.github/')) and '/tests/' not in path or slug=='portfolio_documentation':
                implementation.append({'path':path,'result_blob':current.get(path),'donors':donors,'source_comparison':'absent from cumulative source' if path not in current else ('exact selected donor blob' if any(d['blob']==current[path] for d in donors) else 'different cumulative blob; explicit programme source review governs')})
        disposition=DISPOSITIONS[REVIEWED_DISPOSITIONS[slug]]
        row={'id':slug,'programme':title,'related_prs':[n for n in population if n in prs],
             'selected_donors':selected_rows,'original_functional_scope':scope,
             'historical_qualification':[{'source_urls':[f'https://github.com/techrote/cybersand/pull/{n}' for n in selected if n in prs],
                'summary':HISTORICAL.get(slug,'Historical donor claims are retained in the linked PRs; no donor result is credited to the cumulative source.'),
                'reexecuted_for_009':False}],
             'known_limitations':[omission],
             'actual_integrated_implementation_locations':implementation,
             'user_accessible_entry_points':[{'route':entry,'availability':'Selected donor route; admission outstanding' if disposition==DISPOSITIONS[3] else 'Retained source route; runtime verification is separately scoped','resulting_source_runtime_verified':False}],
             'applicable_original_acceptance_tests':sorted(tests),
             'resulting_source_evidence':{'source':result_identity,'kind':'Authenticated source composition and explicit source review; runtime outcomes require separate receipts','functional_pass_claimed':False,'test_receipts':[]},
             'outstanding_integration_dependencies':[omission],
             'disposition':disposition,'named_omissions':[omission],
             'source_review':SOURCE_REVIEW.get(slug,'Source composition and remaining obligations are reviewed in the programme scope; donor blob inventory is supporting evidence only.'),
             'intended_cumulative_admission_stage':f'{stage:03}',
             'scope_note':'Presence and blob equality are inventory evidence only. This row does not infer feature preservation, runtime access or qualification from ancestry or filenames.'}
        reviewed=dict(review.get('programmes',{}).get(slug,{}))
        evidence=reviewed.pop('resulting_source_evidence',None)
        row.update(reviewed)
        if evidence is not None:
            row['resulting_source_evidence'].update(evidence)
        if row['disposition'] not in DISPOSITIONS:
            raise ValueError(f'Invalid reviewed disposition for {slug}')
        rows.append(polish_programme(row))
        for n in population:
            if n in prs:covered.setdefault(n,[]).append(slug)
    # Retain every inventoried PR, including boundary records outside two weeks.
    # An unclassified row is an explicit intake obligation rather than silent loss.
    for n,p in sorted(prs.items()):
        if n in covered:continue
        slug=f'additional_pr_{n}'
        covered[n]=[slug]
        rows.append({'id':slug,'programme':p['title'],'related_prs':[n],
          'selected_donors':[{'pr':n,**commit_identity(p['head']),'url':p['url'],'selection':'Intake candidate only; substantive implementation selection pending'}],
          'original_functional_scope':p['title'],
          'historical_qualification':[{'source_urls':[p['url']],'summary':'Metadata intake only; historical assertions not reexecuted.','reexecuted_for_009':False}],
          'known_limitations':['Detailed source/entrypoint comparison not yet completed.'],
          'actual_integrated_implementation_locations':[],
          'user_accessible_entry_points':[{'route':'Requires source audit before claiming an accessible cumulative route.','resulting_source_runtime_verified':False}],
          'applicable_original_acceptance_tests':[],
          'resulting_source_evidence':{'source':result_identity,'kind':'Authenticated source identity only','functional_pass_claimed':False,'test_receipts':[]},
          'outstanding_integration_dependencies':['Classify original scope, actual implementation and tests against the cumulative candidate.'],
          'disposition':DISPOSITIONS[6], 'named_omissions':['Detailed source and feature audit is outstanding; this intake flag does not imply the feature is absent.'],
          'intended_cumulative_admission_stage':'012',
          'scope_note':'Explicit unresolved portfolio intake; not discarded or claimed superseded.'})
    census=[]
    for p in inventory:
        q={k:p[k] for k in ('number','title','state','draft','updated_at','created_at','merged_at','head','tree','branch','base','url') if k in p}
        q.update(programmes=covered[p['number']],authentication='Raw Git commit object and tree identity verified',within_recent_window=p.get('updated_at','')>='2026-11-27T00:00:00Z')
        census.append(q)
    completeness_path=args.output/'inventory-completeness.json'
    completeness=json.loads(completeness_path.read_text()) if completeness_path.exists() else {}
    recent_count=sum(x['within_recent_window'] for x in census)
    out={'schema':'cybersand.cumulative-feature-preservation.v1','mission':'CUMULATIVE-FEATURE-RECONCILIATION-009','disposition':'Draft/HOLD',
         'generated_utc':dt.datetime.now(dt.timezone.utc).isoformat(),
         'authoritative_cumulative_source':result_identity,'inventory':{'retrieved_utc':completeness.get('retrieved_utc'),'query':'pulls?state=all&sort=updated&direction=desc&per_page=100; pages1–2, named historical donors and complete updated-since search','recent_window_start':'2026-11-27T00:00:00Z','recent_window_end':completeness.get('retrieved_utc'),'scanned_count':len(census),'recent_count':recent_count,'coverage_note':f'{recent_count} recently updated PRs, eleven boundary PRs and seven authenticated historical Water/Swarm donors. Complete recent-search verification is recorded in inventory-completeness.json. New remote updates after the recorded intake require refresh.','complete_recent_search':completeness,'authentication_errors':[]},
         'disposition_vocabulary':DISPOSITIONS,
         'standing_constraints':['Persistent 8-byte Cell','32,768 global rectangle cap','Existing save contracts','One authoritative World/native owner','Generation-fenced commands','Separate native/Rapier worker ownership','Scalar/native alternatives','Opt-in experimental features','Original negative results and tolerances retained','PressureFlow redevelopment on owner HOLD'],
         'programmes':rows,'pr_coverage':census}
    out['integration_lineage']=review.get('integration_lineage',[])
    out['scoped_source_corrections']=review.get('scoped_source_corrections',[])
    out['resulting_source_evidence_policy']=review.get('resulting_source_evidence_policy','Tests apply only to the exact sources/inputs named in their receipts. No functional pass follows from source presence, ancestry or compilation alone.')
    args.output.mkdir(parents=True,exist_ok=True)
    (args.output/'feature-register.json').write_text(json.dumps(out,indent=2)+'\n')
    lines=['# Cumulative feature-preservation register — 009','','**Draft/HOLD.** This is the controlling intake and admission register for010–014. Source presence does not establish behavior. Historical results are kept separate from tests of the resulting cumulative source.','',f"Source: `{result_identity['commit']}`; tree `{result_identity['tree']}`.",'',f"Inventory: {len(census)} authenticated PR heads, including {recent_count} updated since27 November2026 and seven named historical Water/Swarm donors. The200-record page census reaches26 November; an independent complete updated-since search accounts for older recently updated programmes regardless of PR number. #675 returned404 as both PR and issue; #673/#674 are Swarm, not Water.",'','| Programme | Selected donor(s) | Disposition | Stage | Explicit remaining work |','| --- | --- | --- | --- | --- |']
    for row in rows:
        donors=', '.join(f"#{d['pr']} `{d['commit'][:10]}`" for d in row['selected_donors'])
        remaining=row['named_omissions'] or row['outstanding_integration_dependencies']
        lines.append(f"| {row['programme'].replace('|','/')} | {donors} | {row['disposition']} | {row['intended_cumulative_admission_stage']} | {'; '.join(remaining).replace('|','/')} |")
    lines+=['','## How to use this register','','`feature-register.json` records exact donor commits/trees, source paths and blob comparisons, user routes, original test locations, historical evidence, resulting-source evidence and named dependencies. Every scanned PR is mapped in `pr_coverage`. A missing result blob is an explicit omission, while a differing blob is governed by the programme source review. Neither an equal blob nor a merged ancestor grants a functional pass.','','`review.json` contains explicit reviewed dispositions and evidence. The generator requires its named admitted source in retained ancestry; no filename or blob-count rule assigns a disposition. Update the review and regenerate after each admitted checkpoint. Keep original adverse tests and outcomes. Do not promote experimental features, runtime binaries, Ready state or mainline from this register.','','## ObjectShard M5 source admission','','The actual R5/material scaffold and selected 005-C corrective implementation are admitted as an explicit experimental checkpoint. Eleven native fixtures pass 733,784 checks; fresh GDExtension compilation and clean import pass. Eight original actual-engine suites with their independent reducers qualify **five suites and fail three**. Seventy-one adverse mutations are rejected by the qualified reducers. The continuing-mixed retirement invariant, native-contact counter reducer and cut-boundary retirement/frontier failures reproduce the selected donor. Process exit zero does not override a failed reducer.','','The original disabled-default, payload-eligibility, destruction-control, Recut Workshop and acknowledged navigation/retirement gates qualify the bounded checkpoint. Full M5, original 405-trajectory equivalence, platform parity, all-gallery physical behavior and owner acceptance remain open. `objectshard-m5-handover.md` and the separate native/build/engine/normalization receipts provide exact source identities, conflict decisions and reproducible mission 010 instructions.','','## Water evidence and remaining failures','','Fast Lip uses the actual prepared-world 32,768 capacity path and applied native 3-round/coast-256/throw-512/budget-1,024 recipe. Original Apply/refusal, 12 profile transitions, 942 Workbench spill checks and 33 displayed-access assertions also pass on the fresh M5 runtime. Native Wave flow passes all 34 original cases. Native spill executes all 47 with 45 passes and two inherited pinned-identity failures, reproduced on both the common pre-M5 source and M5 with byte-identical observer output. Original owner vertical, angled and shallow-angle Waterwall physical populations were not rerun.','','Preserve PressureFlow spiking/oscillation, weak repetitive surface motion, connected-column instability, Fast PF gas instability, sealed/evacuated-atmosphere sensitivity and Sand/Water compartment exhaustion under C2048 as owner-deferred adverse observations. The accepted implementation and controls are retained. These physical defects are not missing feature integration and were not repaired in 009.','']
    lines += ['## Published-source binding and delivery limits','','`final-source-equivalence.json` binds the published product to the exact executed sources. Its entire Godot subtree equals the locally tested STRATA repair; its native, GDExtension, addon and recorded build inputs equal the published M5 checkpoint. The earlier native runtime relationship is retained through the explicit 36-unit EOF-normalization proof. Local execution commits remain receipt identities, not separately published product branches.','','The admitted STRATA repair passes 15 focused controls and original scalar author/reopen with 1,440/469 checks. Native-burst authoring ended in SIGKILL twice, and ordinary STRATA controls ended in SIGKILL once; no terminal receipt establishes either pass, and the cause remains unknown. All 17 environment IDs passed actual native generation, which does not establish ordinary Main install/reopen of every environment. The material-mechanical descriptor adds 134,455 passing checks separately from the original eleven native fixtures.','','Exact published M5 Windows core-native qualification passed 215 tests and 12 additional deadline repetitions. No new Windows application/evaluator or production runtime is qualified. The final static receipt retains five delivery provenance blockers: Windows and Linux native coverage/hash drift, the Workbench native-definition pin, and Windows and Linux SWARM definition-input rebuilds. Backend provenance passes. These remaining delivery gates do not reopen the completed three-way source reconciliation.','']
    (args.output/'feature-register.md').write_text(polish_human_prose('\n'.join(lines)))
    print(json.dumps({'source':result_identity,'programmes':len(rows),'prs':len(census),'recent_prs':out['inventory']['recent_count'],'functional_passes_claimed':sum(r['resulting_source_evidence']['functional_pass_claimed'] for r in rows)}))

if __name__=='__main__':main()
