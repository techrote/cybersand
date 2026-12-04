extends "res://tests/test_workbench_salva_session.gd"
## Two real populations meet in the same native basin; admission is shared.

func grid(origin: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for y: int in range(8):
		for x: int in range(8): result.append(origin+Vector2(x*8,y*8))
	return result

func paired_step(peer: RefCounted) -> bool:
	if not check(fluid.can_prepare_step(generation,revision).accepted and peer.can_prepare_step(generation,revision).accepted,"both population frontiers preflight"): return false
	if not check(fluid.before_step(generation,revision).accepted and peer.before_step(generation,revision).accepted,"both populations prepare one existing interval"): return false
	if not check(owner.advance().accepted,"one shared mechanical interval"): return false
	if not check(fluid.after_step(generation).accepted and peer.after_step(generation).accepted,"both completed populations observed"): return false
	return check(native.simulation_tick(),"native World advances between fluid intervals")

func run() -> void:
	fresh()
	var peer: RefCounted = Salva.new()
	check(peer.bind(board,owner,generation,Vector2i(512,512),4.0,"native_transfer").accepted,"second owner binds actual same space")
	check(peer.set_enabled(true).accepted,"second authority enabled")
	var first := grid(Vector2(100,80))
	var second := grid(Vector2(240,80))
	check(fluid.admit(first).get("admitted",0)==64,"first grid admitted")
	var duplicate: Dictionary = peer.admit_transferred(first,Vector2.ZERO,"duplicate-control")
	check(not duplicate.accepted and duplicate.reason=="occupied_or_capacity","coincident transfer refuses before backend admission")
	check(peer.telemetry().count==0 and not peer.telemetry().fluid_allocated and fluid.telemetry().count==64,"duplicate refusal preserves both populations")
	check(peer.admit_transferred(second,Vector2.ZERO,"separated-control").get("admitted",0)==64,"separated transferred grid admitted")
	var inverse: Dictionary = fluid.admit(PackedVector2Array([second[0]]))
	check(not inverse.accepted and inverse.reason=="occupied_or_capacity","external paint also refuses a transferred point")
	check(fluid.telemetry().count==64 and peer.telemetry().count==64,"inverse refusal preserves both populations")
	var all_contained := true
	var first_escape: Dictionary = {}
	var extrema := Rect2(Vector2(100,80),Vector2.ZERO)
	var mixed_contacts := false
	for interval: int in range(600):
		if not paired_step(peer): break
		var a: PackedVector2Array = fluid.snapshot().positions
		var b: PackedVector2Array = peer.snapshot().positions
		check(a.size()==64 and b.size()==64,"both populations retain exact64 counts")
		var finite := true
		var contained := true
		for points: PackedVector2Array in [a,b]:
			for point: Vector2 in points:
				finite = finite and point.is_finite()
				contained = contained and point.x>=20 and point.x<=492 and point.y>=20 and point.y<=452
				extrema = extrema.expand(point)
		check(finite,"all completed positions remain finite")
		if not contained and first_escape.is_empty(): first_escape={"interval":interval+1,"bounds":str(extrema)}
		all_contained = all_contained and contained
		if not mixed_contacts:
			for point: Vector2 in a:
				for other: Vector2 in b:
					if point.distance_squared_to(other)<16.0*16.0: mixed_contacts=true
	check(all_contained,"initially separated populations remain retained through600 full intervals")
	check(mixed_contacts,"permitted populations naturally meet within a particle neighborhood")
	var before_handoff: Dictionary = fluid.snapshot()
	var held_position: Vector2 = before_handoff.positions[0]
	check(viewport.world_2d.get_meta(Salva.WORLD_ADMISSION_OWNERS_META,{}).size()==2,"both admission registrations are bounded to the World")
	check(fluid.take_handoff().accepted,"value handoff accepted")
	check(viewport.world_2d.get_meta(Salva.WORLD_ADMISSION_OWNERS_META,{}).size()==1,"handoff removes old space registration")
	check(fluid.bind(board,owner,generation,Vector2i(512,512),4.0).accepted and fluid.set_enabled(true).accepted,"handoff rebind registers successor frontier")
	var held_refusal: Dictionary = peer.admit_transferred(PackedVector2Array([held_position]),Vector2.ZERO,"held-control")
	check(not held_refusal.accepted and held_refusal.reason=="occupied_or_capacity","rebound handoff positions remain reserved before restore")
	check(fluid.restore_handoff().accepted and fluid.telemetry().count==64,"handoff restores exact population")
	var retirement_point: Vector2 = fluid.snapshot().positions[0]
	check(fluid.clear().accepted,"external population deletion submitted")
	var pending_refusal: Dictionary = peer.admit_transferred(PackedVector2Array([retirement_point]),Vector2.ZERO,"pending-control")
	check(not pending_refusal.accepted and pending_refusal.reason=="occupied_or_capacity","pending retirement remains occupied until completed observation")
	check(paired_step(peer),"shared interval acknowledges retirement")
	check(fluid.telemetry().count==0 and peer.telemetry().count==64,"retirement changes only its own authority")
	var final_peer: Dictionary = peer.telemetry()
	peer.shutdown("control_finish")
	check(viewport.world_2d.get_meta(Salva.WORLD_ADMISSION_OWNERS_META,{}).size()==1,"peer shutdown removes its registration")
	fluid.shutdown("control_finish")
	check(not viewport.world_2d.has_meta(Salva.WORLD_ADMISSION_OWNERS_META),"last owner retires admission registry")
	records.append({"case":"same_space_population_admission","separated_population_counts":[64,64],"retained_intervals":600,"mixed_neighborhood_observed":mixed_contacts,"all_contained":all_contained,"first_escape":first_escape,"bounds":str(extrema),"duplicate_refusal":duplicate,"inverse_refusal":inverse,"held_refusal":held_refusal,"pending_refusal":pending_refusal,"final_peer":final_peer})
	close_fixture()
	print("WORKBENCH_SALVA_PEERS ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,"scope":"same-space component control; actual host refund qualification is separate"}))
	quit(0 if failures.is_empty() else 1)
