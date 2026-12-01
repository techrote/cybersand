extends SceneTree

const World = preload("res://scripts/atmosphere_lab/atmosphere_world.gd")
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
var checks: int = 0
var failures: Array[String] = []
var receipts: Dictionary = {}


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)


func run() -> void:
	_unconfigured_guards()
	_transactional_configuration()
	_analytic_avoids_unused_cache()
	_quarantine_and_reset()
	_query_ownership_and_source_budget()
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "composition_edges", "checks": checks,
		"failures": failures, "passed": failures.is_empty(), "receipts": receipts}))
	quit(0 if failures.is_empty() else 1)


func _unconfigured_guards() -> void:
	var world = World.new()
	check(not world.is_configured() and world.tick == 0, "new composition is explicitly unconfigured")
	check(not world.advance() and not world.focus(Vector2(512, 512)), "unconfigured world refuses updates and focus")
	check(not world.emit({"kind": "cloud", "position": Vector2(512, 512), "radius": 64.0, "amount": 1.0}).accepted,
		"unconfigured world refuses sources")
	check(not world.air_sample(Vector2.ZERO).valid and not world.sample(Vector2.ZERO).valid,
		"unconfigured world exposes no valid atmospheric query")
	check(world.transmittance(Vector2.ZERO, Vector2.ONE) == 0.0, "unconfigured optical query uses bounded neutral failure")
	check(not world.configure({"clouds": {"grid_width": 1000000}}) and not world.is_configured() and world.tick == 0,
		"failed initial configuration does not partially activate composition")
	check(world.configure({}) and world.is_configured() and world.advance(), "valid configure recovers after initial refusal")


func fingerprint(world: Variant) -> Dictionary:
	return {"tick": world.tick, "focus": world.world_focus, "world_size": world.world_size,
		"configuration": world.configuration(), "cloud_digest": world.clouds.state_digest(),
		"puffs": world.plumes.snapshot_particles(), "sources": world.plumes.snapshot_sources(),
		"wind_sources": world.wind.source_descriptors(), "grid_values": world.grid.values.to_byte_array(),
		"grid_bounds": world.grid.bounds, "grid_tick": world.grid.tick,
		"configured": world.is_configured(), "quarantined": world.quarantined}


func _transactional_configuration() -> void:
	var world = World.new()
	check(world.configure({"focus": Vector2(512, 512)}), "transaction fixture configures")
	check(world.emit({"id": "retained", "kind": "smoke", "position": Vector2(512, 512),
		"rate": 30.0, "burst": 4, "lifetime_ticks": 300}).accepted, "transaction fixture has dynamic state")
	var advanced: bool = true
	for index: int in 7: advanced = world.advance() and advanced
	check(advanced, "transaction fixture progresses before invalid reset")
	var before: Dictionary = fingerprint(world)
	var owners: Array = [world.wind, world.clouds, world.plumes, world.grid]
	for candidate: Dictionary in [
		{"unexpected": true},
		{"world_size": Vector2(INF, 1024)},
		{"focus": Vector2(NAN, 0)},
		{"wind": {"turbulence": -1.0}},
		{"clouds": {"grid_width": 65}},
		{"plumes": {"capacity": 2049}},
		{"cache_pitch": 1e-300},
		{"velocity_mode": "cached", "cache_pitch": 8.0,
			"clouds": {"grid_width": 64, "grid_height": 32, "cell_size": 128.0}}]:
		check(not world.configure(candidate), "invalid composition configuration is refused: " + str(candidate))
		check(fingerprint(world) == before and [world.wind, world.clouds, world.plumes, world.grid] == owners,
			"failed configuration preserves all live owner identities and state")
	var detached: Dictionary = world.configuration()
	detached.wind.seed = 999
	check(fingerprint(world) == before, "returned configuration is a detached deep copy")
	check(not world.focus(Vector2(1e30, 0)) and fingerprint(world) == before,
		"huge finite focus is rejected before changing child residency")
	check(world.advance() and world.tick == 8 and not world.quarantined, "rejected reset leaves live clock operational")
	check(world.configure({"focus": Vector2(512, 512)}) and world.tick == 0
		and world.plumes.diagnostics().particle_count == 0 and world.plumes.diagnostics().source_count == 0,
		"successful reset replaces dynamic state and semantic clocks")
	var fresh = World.new()
	check(fresh.configure({"focus": Vector2(512, 512)}) and fingerprint(world) == fingerprint(fresh),
		"reset reproduces a fresh independent world")


func _analytic_avoids_unused_cache() -> void:
	var world = World.new()
	var config: Dictionary = {"velocity_mode": "analytic", "cache_pitch": 8.0,
		"clouds": {"grid_width": 64, "grid_height": 32, "cell_size": 128.0}}
	check(world.configure(config), "analytic transport accepts valid cloud extent larger than cache budget")
	check(world.grid.diagnostics().samples == 0 and world.grid.diagnostics().packed_bytes == 0,
		"analytic transport allocates no unused velocity cache")
	var advanced: bool = true
	for index: int in 3: advanced = world.advance() and advanced
	check(advanced and world.clouds.diagnostics().active_cells == 2048 and world.clouds.diagnostics().steps == 1,
		"analytic oversized-for-cache fixture actually updates all admitted cloud cells")
	check(world.grid.diagnostics().rebuilds == 0 and world.grid.diagnostics().queries == 0,
		"analytic transport makes no hidden cache updates or queries")
	var before: Dictionary = fingerprint(world)
	config.velocity_mode = "cached"
	check(not world.configure(config) and fingerprint(world) == before,
		"same extent with cached transport is refused transactionally at its actual capacity")
	receipts.analytic_capacity = {"cloud_cells": 2048, "cell_size": 128, "cache_pitch": 8,
		"analytic_accepted": world.velocity_mode == "analytic", "allocated_cache_samples": world.grid.diagnostics().samples,
		"scope": "Different explicit transport representations have independent capacities."}


func _quarantine_and_reset() -> void:
	var world = World.new()
	check(world.configure({}), "quarantine fixture configures")
	# Deliberate child-clock fault models a failed subsystem; composition must stop publishing.
	check(world.plumes.advance(world.wind.velocity, 1), "fault injection advances child clock without owner")
	check(not world.advance() and world.quarantined and world.tick == 0,
		"child update failure quarantines composition without publishing completed owner tick")
	var before: Dictionary = fingerprint(world)
	check(not world.advance() and not world.focus(Vector2(7000, 512)), "quarantined world blocks updates and focus")
	check(not world.emit({"id": "blocked", "kind": "smoke", "position": world.world_focus}).accepted,
		"quarantined world rejects new environmental sources")
	check(not world.air_sample(world.world_focus).valid and not world.sample(world.world_focus).valid,
		"quarantined world exposes no apparently valid field or particulate query")
	check(fingerprint(world) == before, "guarded calls leave quarantined simulation state intact")
	check(not world.configure({"plumes": {"capacity": 0}}) and fingerprint(world) == before,
		"invalid recovery configuration cannot clear quarantine")
	check(world.configure({}) and not world.quarantined and world.tick == 0 and world.is_configured(),
		"explicit valid reset clears quarantine with replacement owners")
	check(world.advance() and world.tick == 1 and world.plumes.diagnostics().tick == 1
		and world.wind.diagnostics().last_advance_tick == 1, "reset restores consistent subsystem clocks")
	receipts.quarantine = {"fault": "child clock advanced independently for fault injection",
		"policy": "Fail closed for subsequent operations and queries; explicit valid configure replaces failed state.",
		"transaction_scope": "Successful ticks only; child failure can leave private owners at different clocks while quarantined."}


func _query_ownership_and_source_budget() -> void:
	var world = World.new()
	check(world.configure({"focus": Vector2(1024, 512), "wind": {"prevailing": [0.0, 0.0],
		"shear": [0.0, 0.0], "turbulence": 0.0}}), "query ownership fixture configures")
	check(world.emit({"id": "opaque", "kind": "smoke", "position": world.world_focus,
		"burst": 64, "radius": 64.0, "amount": 2.0}).accepted, "query fixture has visible particulate material")
	var before: Dictionary = world.diagnostics()
	var air: Dictionary = world.air_sample(world.world_focus)
	var after: Dictionary = world.diagnostics()
	check(air.valid and after.wind.query_count == int(before.wind.query_count) + 1
		and after.plumes.sample_queries == before.plumes.sample_queries and after.cache.queries == before.cache.queries,
		"aircraft query makes one direct wind call and never traverses puff pool or velocity cache")
	var visual: Dictionary = world.sample(world.world_focus)
	check(visual.valid and visual.extinction >= air.extinction
		and world.plumes.diagnostics().sample_queries == int(before.plumes.sample_queries) + 1,
		"material/visibility query explicitly adds particulate sampling")
	var thermal: Dictionary = Wind.make_primitive("thermal", world.world_focus, Vector2(160, 240), 40.0, "immediate")
	thermal.lifetime_ticks = 30
	check(world.emit(thermal).accepted, "new dynamic thermal source is admitted")
	check(world.air_sample(world.world_focus).vertical_flow == 0.0 and world.grid.velocity(world.world_focus, world.tick) == Vector2.ZERO,
		"finite wind source starts continuously at zero strength on its birth tick")
	check(world.advance() and world.grid.tick == world.tick
		and world.grid.velocity(world.world_focus, world.tick).y < -1.0,
		"dirty source rebuild reaches transport at the next semantic step")
	var wind_queries: int = int(world.wind.diagnostics().query_count)
	check(not world.air_sample(Vector2(NAN, 0)).valid and not world.sample(Vector2(1e30, 0)).valid
		and world.wind.diagnostics().query_count == wind_queries, "invalid queries are refused before touching field owners")
	var limited = World.new()
	check(limited.configure({}), "event-budget fixture configures")
	var refused: bool = true
	for index: int in World.MAX_EVENTS_PER_TICK:
		refused = not limited.emit({"kind": "unsupported"}).accepted and refused
	check(refused and not limited.emit({"id": "over-budget", "kind": "smoke", "position": limited.world_focus}).accepted
		and limited.plumes.diagnostics().particle_count == 0, "refused source attempts still consume bounded per-tick admission work")
	check(limited.advance() and limited.emit({"id": "next-tick", "kind": "smoke", "position": limited.world_focus}).accepted,
		"new semantic tick resets event admission budget without backlog")
