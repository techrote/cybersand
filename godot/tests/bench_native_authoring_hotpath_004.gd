extends SceneTree

# Actual versioned GDExtension ABI, isolated diagnostic World. No worker,
# UI, simulation ticks, scheduler gaps or framebuffer timing in these samples.
const Executor = preload("res://scripts/workbench_paint_editor_executor.gd")
var failures: Array[String] = []
var checks: int = 0
var allowed := PackedByteArray()

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("HOTPATH_ABI " + label)
	return value

func digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

func request(world: Variant, mode: int, n: int, offset: int, region: Rect2i,
		cells: PackedInt32Array, expected: PackedInt32Array, last_key: int = -1) -> Dictionary:
	return {"mode":mode,"length":n,"offset":offset,"region":region,
		"cells":cells,"expected":expected,"last_key":last_key,
		"revision":int(world.revision),"tick":int(world.tick_index),
		"allowed":allowed,"source_allowed":PackedInt32Array(),"protected":[],
		"paint_allowed":true,"erase_allowed":true}

func make_world() -> Variant:
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world != null and world.has_method("paint_authoring_slice_v1"),"actual native slice ABI"):
		return null
	if not check(world.diagnostic_reset({"extent":Vector2i(512,512),"workers":1,
			"workbench":true,"telemetry":false}),"fresh diagnostic native World"):
		return null
	return world

func negative_controls() -> void:
	var world: Variant = make_world()
	if world == null: return
	var r := Rect2i(0,0,256,1)
	var initial: String = world.get_physical_state_hash()
	var q := request(world,0,256,0,r,PackedInt32Array(),PackedInt32Array())
	q.protected = [Rect2i(129,0,1,1)]
	var reply: Dictionary = world.paint_authoring_slice_v1(q)
	check(reply.get("termination")=="refused" and int(reply.get("processed",-1))==129,
		"first guarded cell inside cached row refuses exact prefix")
	check(str(reply.get("reason"))=="Operation intersects protected source cells.",
		"guard precedence and reason")
	var triples := PackedInt32Array()
	for x: int in range(256):
		triples.append_array([x,0,58])
	triples[150*3] = 149
	q = request(world,1,256,0,Rect2i(),triples,PackedInt32Array())
	reply = world.paint_authoring_slice_v1(q)
	check(reply.get("termination")=="refused" and int(reply.get("processed",-1))==150
		and int(reply.get("last_key",-1))==149,"adjacent run then duplicate refuses exact prefix")
	triples[150*3] = 150
	triples[150*3+2] = 10
	q = request(world,1,256,0,Rect2i(),triples,PackedInt32Array())
	reply = world.paint_authoring_slice_v1(q)
	check(reply.get("termination")=="refused" and int(reply.get("processed",-1))==150,
		"invalid material inside cached row refuses exact prefix")
	q = request(world,0,256,0,r,PackedInt32Array(),PackedInt32Array())
	q.revision = int(q.revision)-1
	reply = world.paint_authoring_slice_v1(q)
	check(reply.get("termination")=="invalidated" and int(reply.get("processed",-1))==0,
		"stale source refused before any span")
	check(world.get_physical_state_hash()==initial,"negative controls do not mutate native World")
	check(world.diagnostic_fill_rect(Vector2i(127,0),Vector2i(1,1),2),"source-policy fixture")
	q = request(world,0,256,0,r,PackedInt32Array(),PackedInt32Array())
	q.source_allowed = PackedInt32Array([0])
	reply = world.paint_authoring_slice_v1(q)
	check(reply.get("termination")=="refused" and int(reply.get("processed",-1))==127
		and str(reply.get("reason"))=="Source material is protected by this caller's policy.",
		"source policy refuses first protected stored ID across chunk boundary")
	# Irregular preflight runs exercise scalar fallback and row-major order.
	var sparse := PackedInt32Array([1,2,58,3,2,58,4,2,58,6,2,58,127,3,58,129,3,58])
	q = request(world,1,6,0,Rect2i(),sparse,PackedInt32Array())
	reply = world.paint_authoring_slice_v1(q)
	check(reply.get("termination")=="completed" and int(reply.get("processed",-1))==6,
		"sparse and short preflight runs remain admitted")

func run_case(side: int) -> Dictionary:
	var world: Variant = make_world()
	if world == null: return {}
	if not check(world.diagnostic_fill_rect(Vector2i(17,17),Vector2i(4,4),2),"stored Sand fixture"):
		return {}
	if not check(world.diagnostic_fill_rect(Vector2i(61,61),Vector2i(3,3),3),"stored Water fixture"):
		return {}
	var region := Rect2i(0,0,side,side)
	var source: Dictionary = world.diagnostic_snapshot(region.position,region.size,false)
	var source_bytes: PackedByteArray = source.get("cells",PackedByteArray())
	var count: int = side*side
	if not check(source_bytes.size()==count,"independent native source snapshot"): return {}
	var initial_revision: int = int(world.revision)
	var initial_hard: int = int(world.hard_surface_revision)
	var source_hash: String = world.get_physical_state_hash()
	var initial_packet: Dictionary = world.take_render_snapshot(true)
	if not check(initial_packet.get("cells",PackedByteArray()).size()==512*512*2,"baseline material/state publication"):
		return {}
	var triples := PackedInt32Array()
	triples.resize(count*3)
	for i: int in range(count):
		triples[i*3] = i%side
		triples[i*3+1] = i/side
		triples[i*3+2] = 58
	var before := PackedInt32Array()
	var phases: Dictionary = {}
	for mode: int in [0,1,2]:
		var total: int = 0
		var maximum: int = 0
		var last_key: int = -1
		var offset: int = 0
		while offset < count:
			var n: int = mini(4096,count-offset)
			var edits: PackedInt32Array = PackedInt32Array() if mode==0 else triples.slice(offset*3,(offset+n)*3)
			var expected: PackedInt32Array = PackedInt32Array() if mode==0 else before.slice(offset,offset+n)
			var q := request(world,mode,n,offset,region if mode==0 else Rect2i(),edits,expected,last_key if mode==1 else -1)
			var t: int = Time.get_ticks_usec()
			var reply: Dictionary = world.paint_authoring_slice_v1(q)
			var elapsed: int = Time.get_ticks_usec()-t
			total += elapsed
			maximum = maxi(maximum,elapsed)
			if not check(reply.get("termination")=="completed" and int(reply.get("processed",-1))==n,
					"actual native slice completed mode %d offset %d" % [mode,offset]): return {}
			var values: PackedInt32Array = reply.get("values",PackedInt32Array())
			if not check(values.size()==n,"exact immutable slice values"): return {}
			if mode==0:
				before.append_array(values)
			elif mode==1:
				if not check(values==expected,"preflight exact expected source"): return {}
				last_key = int(reply.last_key)
			else:
				if not check(values.count(58)==n,"per-cell native mutation readback"): return {}
			if not check(int(reply.revision)==int(world.revision),"receipt revision agrees with native World"): return {}
			offset += n
		phases[["capture","preflight","apply"][mode]] = {"total_usec":total,"maximum_slice_usec":maximum}
		if mode==0:
			var equal: bool = before.size()==count
			for i: int in range(count):
				if before[i]!=int(source_bytes[i]):
					equal=false
					break
			if not check(equal,"capture equals full independent stored material snapshot"): return {}
		if mode!=2 and not check(world.get_physical_state_hash()==source_hash
				and int(world.revision)==initial_revision,"read phases did not mutate native source"): return {}
	var final: Dictionary = world.diagnostic_snapshot(region.position,region.size,false)
	var final_bytes: PackedByteArray = final.get("cells",PackedByteArray())
	if not check(final_bytes.size()==count and final_bytes.count(58)==count,"independent complete native result"): return {}
	var packet: Dictionary = world.take_render_snapshot(false)
	var rects: PackedInt32Array = packet.get("rectangles",PackedInt32Array())
	var pixels: PackedByteArray = packet.get("cells",PackedByteArray())
	if not check(not rects.is_empty() and not pixels.is_empty(),"actual dirty render publication"): return {}
	var witness := {"cells":count,"source":source_hash,"source_ids":digest(source_bytes),
		"before":digest(before.to_byte_array()),"final_ids":digest(final_bytes),
		"final_physical":str(world.get_physical_state_hash()),"revision_delta":int(world.revision)-initial_revision,
		"hard_revision_delta":int(world.hard_surface_revision)-initial_hard,
		"publication_rects":digest(rects.to_byte_array()),"publication_bytes":digest(pixels),
		"publication_full":bool(packet.get("full_refresh",false))}
	return {"cells":count,"phases":phases,"witness":witness}

func run() -> void:
	allowed.resize(256)
	allowed.fill(0)
	for id: int in Executor.native_materials():
		allowed[id]=1
	if not check(allowed[58]==1 and allowed[10]==0,"compiled material roster"):
		quit(1)
		return
	negative_controls()
	var rows: Array[Dictionary] = []
	for side: int in [128,256,512]:
		var result: Dictionary = run_case(side)
		if not result.is_empty(): rows.append(result)
	print("HOTPATH_ABI ",JSON.stringify({"checks":checks,"failures":failures,
		"hotpath":OS.get_environment("CYBERSAND_PAINT_HOTPATH_004")=="1","rows":rows}))
	quit(int(not failures.is_empty() or rows.size()!=3))
