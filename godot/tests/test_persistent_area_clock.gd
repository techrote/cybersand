extends SceneTree

const Clock = preload("res://scripts/persistent_area_clock.gd")
const Routes = preload("res://scripts/persistent_area_connectivity.gd")
const Store = preload("res://scripts/persistent_area_store.gd")
const WorkerProtocol = preload("res://scripts/persistent_area_worker_protocol.gd")
const Fixtures = preload("res://scripts/persistent_area_fixtures.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var checks := 0
var failures := 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("GEN006 clock: " + label)


func ahead(clock: Dictionary, id: String, future: int, slice_ticks: int) -> Dictionary:
	var current := clock.duplicate(true)
	var remaining := future
	var work := 0
	while Clock.debt(current, id) > 0 or remaining > 0:
		var prepared := Clock.plan(current, id, "ahead", remaining, slice_ticks)
		if not prepared.get("ok", false):
			check(false, "bounded ahead plan: " + str(prepared))
			return {}
		var completed := Clock.complete(current, prepared.plan, prepared.plan.work_ticks)
		if not completed.get("ok", false):
			check(false, "bounded ahead completion: " + str(completed))
			return {}
		work += completed.completed_ticks
		remaining = completed.remaining_future_ticks
		current = completed.clock
	return {"clock":current, "work":work}


func _initialize() -> void:
	var clock := Clock.fresh()
	check(Clock.validate(clock).is_empty(), "fresh three-area clock is valid")
	var first := Clock.active(clock, "a", 120)
	check(first.ok and first.clock.game_ticks == 120 and Clock.debt(first.clock, "b") == 120,
		"completed active A ticks create inactive B debt")
	check(clock.game_ticks == 0 and clock.areas.a.native_ticks == 0, "clock transitions never mutate their input")
	clock = Clock.active(first.clock, "b", 45).clock
	check(clock.game_ticks == 165 and clock.areas.b.accounted_ticks == 45 and Clock.debt(clock, "b") == 120,
		"active play on a lagging area preserves explicit prior debt")
	check(Clock.debt(clock, "a") == 45 and Clock.debt(clock, "c") == 165, "three independent frontiers are retained")
	var plan := Clock.plan(clock, "a", "catch_up", 0, 30)
	var partial := Clock.complete(clock, plan.plan, 18)
	check(partial.ok and partial.clock.game_ticks == 165 and partial.clock.areas.a.accounted_ticks == 138 \
		and partial.debt_ticks == 27 and partial.paid_debt_ticks == 18, "cancel commits only actual partial catch-up and retains debt")
	check(not Clock.complete(partial.clock, plan.plan, 18).ok, "stale completion cannot advance the same interval twice")
	var no_work := Clock.complete(clock, plan.plan, 0)
	check(no_work.ok and no_work.clock == clock, "cancellation before a native tick changes no game time")
	var early := Clock.plan(clock, "b", "ahead", 90, 60)
	var early_done := Clock.complete(clock, early.plan, 60)
	check(early_done.ok and early_done.remaining_future_ticks == 90 and early_done.game_advanced_ticks == 0 \
		and early_done.clock.game_ticks == 165, "ahead request pays old debt before requested future time")
	var restarted: Dictionary = JSON.parse_string(JSON.stringify(early_done.clock))
	check(Clock.validate(restarted).is_empty(), "partially completed debt survives JSON numeric representation")
	var from_restart := ahead(Clock.canonical(restarted), "b", 90, 7)
	var one_slice := ahead(clock, "b", 90, 600)
	var thirteen := ahead(clock, "b", 90, 13)
	check(from_restart.clock == one_slice.clock and thirteen.clock == one_slice.clock,
		"different native work slices and interrupted resume account exactly the same completed interval")
	check(one_slice.work == 210 and one_slice.clock.game_ticks == 255 and one_slice.clock.areas.b.native_ticks == 255,
		"120 ticks of old debt plus 90 future ticks perform 210 real ticks but add only 90 game ticks")
	clock = one_slice.clock
	var repeated := clock.duplicate(true)
	var repeated_work := 0
	for request: int in 10:
		var result := ahead(repeated, "c", 12, 17)
		repeated = result.clock
		repeated_work += result.work
	check(repeated.game_ticks == 375 and repeated.areas.c.accounted_ticks == 375 and repeated_work == 375,
		"repeated Ahead requests cannot repeat an already paid inactive interval")
	check(Clock.active(repeated, "c", 375).clock == repeated, "repeated active observation is idempotent")
	check(not Clock.active(repeated, "c", 374).ok, "native clock rollback refuses")
	var rebased := Clock.rebase(repeated, "a")
	check(rebased.ok and rebased.clock.areas.a.native_ticks == 0 and rebased.clock.areas.a.origin_game_tick == 375 \
		and Clock.active(rebased.clock, "a", 5).clock.game_ticks == 380, "explicit authored reset establishes a new clock origin")
	var huge := Clock.fresh()
	huge.game_ticks = 9000000000000
	var bounded := Clock.plan(huge, "c", "catch_up", 0, 600)
	var bounded_done := Clock.complete(huge, bounded.plan, 600)
	check(bounded.ok and bounded.plan.work_ticks == 600 and bounded_done.debt_ticks == 8999999999400 \
		and bounded_done.clock.game_ticks == 9000000000000, "large accumulated debt is bounded and never silently skipped")
	for bad_ticks: Variant in [-1, 1.5, INF, NAN, true, "60"]:
		var invalid := Clock.fresh()
		invalid.game_ticks = bad_ticks
		check(not Clock.validate(invalid).is_empty(), "malformed game time refuses: " + str(bad_ticks))
	var invalid := Clock.fresh()
	invalid.areas.a.accounted_ticks = 1
	check(not Clock.validate(invalid).is_empty(), "native/accounted mismatch refuses")
	invalid = Clock.fresh()
	invalid.areas.erase("c")
	check(not Clock.validate(invalid).is_empty(), "missing area refuses")
	check(not Clock.plan(clock, "a", "catch_up", 1, 30).ok, "catch-up cannot smuggle future advancement")
	check(not Clock.plan(clock, "a", "ahead", 36001, 30).ok and not Clock.plan(clock, "a", "ahead", 1, 601).ok,
		"request and per-slice capacities are separate bounded refusals")
	var changed_plan: Dictionary = plan.plan.duplicate(true)
	changed_plan.work_ticks += 1
	check(not Clock.complete(first.clock, changed_plan, 1).ok, "tampered work plan refuses")
	var expedition := Clock.fresh(Clock.EXPEDITION_IDS)
	check(Clock.validate(expedition,Clock.EXPEDITION_IDS).is_empty() and expedition.areas.size()==7,
		"explicit expedition contains exactly seven independent clocks")
	check(not Clock.validate(expedition,Clock.AREA_IDS).is_empty() and not Clock.validate(Clock.fresh(),Clock.EXPEDITION_IDS).is_empty(),
		"legacy and expedition clocks cannot cross profile fences")
	check(Clock.profile_area_ids("gen006-three-areas-v1")==Clock.AREA_IDS and Clock.profile_area_ids(Clock.EXPEDITION_PROFILE_ID)==Clock.EXPEDITION_IDS,
		"only explicit expedition identity selects extended area set")
	var expedition_active := Clock.active(expedition,"d",80)
	check(expedition_active.ok and Clock.debt(expedition_active.clock,"g")==80 and expedition_active.clock.game_ticks==80,
		"extended area real native ticks create debt for other areas")
	var expedition_plan := Clock.plan_background(expedition_active.clock,"g",32,"0123456789abcdef0123456789abcdef")
	var expedition_done := Clock.complete_background(expedition_active.clock,expedition_plan.plan,11)
	check(expedition_done.ok and expedition_done.clock.game_ticks==80 and Clock.debt(expedition_done.clock,"g")==69,
		"partial background completion cannot credit unsimulated time")
	check(not Clock.complete_background(expedition_done.clock,expedition_plan.plan,11).ok,
		"stale extended-area completion refuses")
	check(Clock.canonical(JSON.parse_string(JSON.stringify(expedition_done.clock)))==expedition_done.clock,
		"seven-area canonical clock survives save representation")
	var malformed := Clock.fresh(Clock.EXPEDITION_IDS)
	malformed.areas.erase("g")
	check(not Clock.validate(malformed).is_empty(),"six-of-seven partial area shape refuses")
	check(not Clock.active(Clock.fresh(),"g",1).ok,"legacy clock cannot accept expedition area")
	var seen: Array[String] = ["a"]
	var cursor := 0
	while cursor<seen.size():
		var source := seen[cursor]
		for target: String in Routes.adjacent(source,true):
			check(source in Routes.adjacent(target,true),"expedition route is reciprocal: "+source+"-"+target)
			if not target in seen: seen.append(target)
		cursor+=1
	check(seen.size()==7 and Routes.metadata(true).size()==7 and Routes.metadata().size()==3,
		"seven-area connected graph retains unchanged legacy graph")
	var ranked := Routes.rank("d",Vector2(400,180),Vector2(96,96),Vector2(350,180),"",[],true)
	check(not ranked.is_empty() and ranked[0].area_id=="e" and int(ranked[0].priority)==70,
		"camera direction ranks the quarry-to-forest route")
	check(Fixtures.areas_for(Clock.EXPEDITION_IDS).size()==7 and Fixtures.areas_for().size()==3,
		"fixture descriptors keep legacy and expedition views separate")
	for id: String in Clock.EXPEDITION_IDS:
		var authored := Fixtures.create(id,PackedInt32Array())
		check(not authored.is_empty() and authored.extent==[512,512] and authored.edits.size()>5,
			"bounded authored start: "+id)
		check(authored.material in Setup.MATERIALS,"selected brush is admitted by legacy Workbench contract: "+id)
		for rect: Array in authored.edits:
			check(rect[0]>=0 and rect[1]>=0 and rect[2]>0 and rect[3]>0 and rect[0]+rect[2]<=512 and rect[1]+rect[3]<=512,
				"authored rectangle remains inside native extent: "+id)
	check(Store._recognized("area-g-0123456789abcdef0123456789abcdef.cypa",Clock.EXPEDITION_IDS)
		and not Store._recognized("area-g-0123456789abcdef0123456789abcdef.cypa"),
		"legacy store refuses expedition checkpoint names")
	# Pure protocol shape tests; no native receipt authority is implied.
	for id: String in Clock.EXPEDITION_IDS + ["h",""]:
		var identity := {"session_id":"1".repeat(32),"area_id":id,"incarnation":"2".repeat(32),
			"runtime_sha256":"3".repeat(64),"authored_source_sha256":"4".repeat(64)}
		var request := {"identity":identity,"operation_id":"5".repeat(32),"advance_only":true,
			"receipt":{"identity":identity.duplicate(true),"active":false},"max_ticks":2,"max_us":5000}
		check(WorkerProtocol.prefetch_error(request).is_empty()==(id in Clock.EXPEDITION_IDS),
			"bounded worker transport accepts exactly admitted area identity alphabet: "+id)
		request.receipt.active = true
		check(not WorkerProtocol.prefetch_error(request).is_empty(),"active native receipt cannot cross background transport: "+id)
	print("GEN006_CLOCK checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
