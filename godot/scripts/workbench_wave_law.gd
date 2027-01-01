extends RefCounted
## The Wave law of the running World, for whoever owns that World: the simulation
## worker in ordinary play, Main while Structures holds it. A request is a whole
## law in the Workbench's own option names and the ticks to reach it in.

const LIMIT := 32 # World::kMaximumWaveInterests

static func valid(request: Dictionary) -> bool:
	return request.size() == 2 and request.get("options") is Dictionary and request.options.size() <= 128 \
		and request.get("ticks") is int and request.ticks >= 0 and request.ticks <= 36000

static func apply(world: Object, request: Dictionary) -> Dictionary:
	var why := "This runtime cannot change a running Wave law."
	if world.has_method(&"ramp_wave"): why = str(world.ramp_wave(request.options,int(request.ticks)))
	return {"accepted":why.is_empty(),"refusal":why,"ticks":int(request.ticks)}

# Water is solved in full around what is seen and around every actor. Actors that
# do not fit the list share its last place, so nobody is ever left out.
static func look(world: Object, camera: Rect2i, states: PackedFloat64Array, stride: int) -> void:
	if not world.has_method(&"wave_detail") or not world.wave_detail(): return
	var rects: Array[Rect2i] = []
	if camera.has_area(): rects.append(camera)
	for at: int in range(0,states.size()-states.size()%stride,stride):
		var center := Vector2(states[at+1],states[at+2])
		var half := Vector2(states[at+4],states[at+5])*0.5
		if not center.is_finite() or not half.is_finite() or center.abs().length() > 100000 or half.length() > 100000: continue
		var box := Rect2i(Vector2i((center-half).floor()),Vector2i((half*2.0).ceil())+Vector2i.ONE)
		var held := false
		for known: Rect2i in rects: held = held or known.encloses(box)
		if held: continue
		if rects.size() < LIMIT: rects.append(box)
		else: rects[-1] = rects[-1].merge(box)
	var packed := PackedInt64Array()
	for r: Rect2i in rects: packed.append_array([r.position.x,r.position.y,r.size.x,r.size.y])
	world.set_wave_view(packed)
