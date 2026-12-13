extends SceneTree

# Actual native owner, with an independent scalar observation oracle. No Main
# worker runs concurrently with these direct World reads. Existing PAINT tests
# separately exercise the ordinary queued owner and replacement lifecycle.
const Executor = preload("res://scripts/workbench_paint_editor_executor.gd")
const Coupling = preload("res://scripts/rigid_body_coupling.gd")
var checks := 0
var failures: Array[String] = []
var observations: Array = []

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("PAINT_CAPTURE_SLICE " + label)
	return ok

func scalar_slice(world: Variant, region: Rect2i, first: int, limit: int,
		guards: Array = [], allowed: PackedInt32Array = PackedInt32Array()) -> Dictionary:
	var values := PackedInt32Array()
	var checked := 0
	for index: int in range(first,mini(region.get_area(),first+limit)):
		var point := region.position+Vector2i(index%region.size.x,index/region.size.x)
		for guard: Rect2i in guards:
			if guard.has_point(point):
				return {"checked":checked,"materials":PackedInt32Array(),"error":"Operation intersects protected source cells."}
		if world.rigid_body_id_at(point.x,point.y) != 0:
			return {"checked":checked,"materials":PackedInt32Array(),"error":"Move or remove the body before editing or copying its covered cells."}
		var material: int = world.stored_material_at(point.x,point.y)
		if not allowed.is_empty() and material not in allowed:
			return {"checked":checked,"materials":PackedInt32Array(),"error":"Source material is protected by this caller's policy."}
		values.append(material)
		checked += 1
	return {"checked":checked,"materials":values,"error":""}

func compare(world: Variant, region: Rect2i, first: int, limit: int,
		guards: Array = [], allowed: PackedInt32Array = PackedInt32Array()) -> void:
	var expected := scalar_slice(world,region,first,limit,guards,allowed)
	var actual: Dictionary = world.capture_stored_material_slice(region,first,limit,guards,allowed)
	check(actual == expected,"exact scalar order, identities and refusal prefix %s/%s/%s" % [region,first,limit])

func context(world: Variant) -> Dictionary:
	return {"epoch":1,"generation":1,"authoring_generation":1,"revision":int(world.revision),
		"tick":int(world.tick_index),"paused":true,"settings_revision":0,"error":"",
		"paint_allowed":true,"erase_allowed":true}

func capture_owner(world: Variant, region: Rect2i) -> RefCounted:
	var request := {"kind":"capture","region":region,"expected_generation":1,
		"expected_revision":int(world.revision),"expected_tick":int(world.tick_index),
		"expected_authoring_generation":1,"operation_id":1,"_epoch":1,"_settings_revision":0}
	var owner := Executor.new()
	owner.begin(request,Vector2i(2048,512),Executor.native_materials())
	return owner

func run() -> void:
	if not check(ClassDB.class_exists(&"CyberNativeCellWorld"),"actual native runtime registered"):
		quit(1); return
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world != null and world.has_method(&"capture_stored_material_slice"),"source-built bounded capture API"):
		quit(1); return
	if not check(world.diagnostic_reset({"workers":1,"extent":Vector2i(2048,512)}),"actual finite native capture world"):
		quit(1); return
	for row: Array in [[1,1,58],[63,63,2],[64,64,3],[127,15,167],[1024,20,197],[2047,511,100]]:
		check(world.diagnostic_fill_rect(Vector2i(row[0],row[1]),Vector2i.ONE,row[2]),"actual material identity seeded %s" % [row])
	var revision: int = world.revision
	var tick: int = world.tick_index
	for width: int in [1,3,63,64,257,511,512,1023,2048]:
		var height := mini(129,262144/width)
		var region := Rect2i(0,0,width,height)
		for first: int in [0,mini(1,region.get_area()-1),mini(4095,region.get_area()-1),region.get_area()-1]:
			compare(world,region,first,4096)
	compare(world,Rect2i(1020,12,1028,128),0,4096)
	compare(world,Rect2i(0,0,128,128),0,4096,[Rect2i(17,2,3,4)])
	compare(world,Rect2i(0,0,128,128),0,4096,[],PackedInt32Array([0]))
	compare(world,Rect2i(0,0,128,128),0,4096,[],PackedInt32Array([-1,0,58,300]))
	compare(world,Rect2i(0,0,128,128),0,4096,[Rect2i(1,1,1,1)],PackedInt32Array([0]))
	var states := PackedFloat32Array()
	Coupling.append_input(states,1,Vector2(34,34),0.0,Vector2(8,8),Vector2.ZERO,0.0,1.0,1)
	world.prepare_rigid_body_coupling(states,false)
	check(world.rigid_body_id_at(34,34)==1,"actual transient body protection installed")
	compare(world,Rect2i(0,0,128,128),4096,4096)
	compare(world,Rect2i(0,0,128,128),4096,4096,[Rect2i(30,30,8,8)],PackedInt32Array([58]))
	world.prepare_rigid_body_coupling(PackedFloat32Array(),false)
	var bad_rows: Array = [
		[Rect2i(0,0,1,1),-1,1,[],PackedInt32Array()],
		[Rect2i(0,0,1,1),1,1,[],PackedInt32Array()],
		[Rect2i(0,0,1,1),9223372036854775807,1,[],PackedInt32Array()],
		[Rect2i(0,0,1,1),0,0,[],PackedInt32Array()],
		[Rect2i(0,0,1,1),0,4097,[],PackedInt32Array()],
		[Rect2i(0,0,1,1),0,9223372036854775807,[],PackedInt32Array()],
		[Rect2i(0,0,0,1),0,1,[],PackedInt32Array()],
		[Rect2i(0,0,-1,1),0,1,[],PackedInt32Array()],
		[Rect2i(0,0,2049,1),0,1,[],PackedInt32Array()],
		[Rect2i(0,0,1024,257),0,1,[],PackedInt32Array()],
		[Rect2i(-1,0,1,1),0,1,[],PackedInt32Array()],
		[Rect2i(2048,0,1,1),0,1,[],PackedInt32Array()],
		[Rect2i(2147483647,0,2048,1),0,1,[],PackedInt32Array()],
		[Rect2i(0,0,1,1),0,1,[world],PackedInt32Array()],
		[Rect2i(0,0,1,1),0,1,[Rect2i(0,0,-1,1)],PackedInt32Array()]]
	var too_many_guards: Array = []; too_many_guards.resize(65); too_many_guards.fill(Rect2i())
	var too_many_ids := PackedInt32Array(); too_many_ids.resize(257)
	bad_rows.append([Rect2i(0,0,1,1),0,1,too_many_guards,PackedInt32Array()])
	bad_rows.append([Rect2i(0,0,1,1),0,1,[],too_many_ids])
	for args: Array in bad_rows:
		var refused: Dictionary = world.capture_stored_material_slice(args[0],args[1],args[2],args[3],args[4])
		check(not str(refused.error).is_empty() and refused.checked==0 and refused.materials.is_empty(),
			"malformed or over-capacity input refuses before reads")
	var retained: Dictionary = world.capture_stored_material_slice(Rect2i(1,1,1,1),0,1,[],PackedInt32Array())
	world.emit_disc(1,1,0,2)
	check(retained.materials==PackedInt32Array([58]),"returned bytes stay immutable after source mutation")
	var changed: PackedInt32Array = retained.materials; changed[0]=197
	check(world.stored_material_at(1,1)==2,"returned bytes cannot mutate native authority")
	world.emit_disc(1,1,0,58)
	var region := Rect2i(0,0,128,128)
	for field: String in ["epoch","generation","authoring_generation","revision","tick","settings_revision","paused","error"]:
		var owner := capture_owner(world,region)
		check(owner.step(world,context(world)).is_empty() and owner.checked==4096,"one bounded slice before invalidation")
		var invalid := context(world)
		if field=="paused": invalid.paused=false
		elif field=="error": invalid.error="The native simulation failed."
		else: invalid[field]+=1
		var result: Dictionary = owner.step(world,invalid)
		check(result.status==("cancelled" if field=="epoch" else "invalidated") and result.checked==4096 \
			and result.materials.is_empty() and result.applied==0,"capture cannot survive changed "+field)
	var owner := capture_owner(world,region)
	var receipt: Dictionary = {}
	for slice: int in 4: receipt=owner.step(world,context(world))
	check(receipt.status=="completed" and receipt.checked==region.get_area() and receipt.slices==4 \
		and receipt.applied==0 and receipt.changed==0,"complete owner receipt retains original slice and work counts")
	check(receipt.materials==scalar_slice(world,region,0,region.get_area()).materials,"complete receipt equals independent native scalar capture")
	check(int(world.tick_index)==tick and int(world.revision)==revision+2,"read-only work changes no native tick or revision")
	# Balanced same-process component observations; original whole applications
	# remain separate qualification gates and no timing threshold is altered.
	for arm: String in ["scalar","native","native","scalar"]:
		var began := Time.get_ticks_usec()
		var seen := 0
		for first: int in range(0,region.get_area(),4096):
			var result: Dictionary = scalar_slice(world,region,first,4096) if arm=="scalar" \
				else world.capture_stored_material_slice(region,first,4096,[],PackedInt32Array())
			seen += int(result.checked)
		check(seen==region.get_area(),"each component timing arm executes the complete same region")
		observations.append({"arm":arm,"cells":seen,"elapsed_usec":Time.get_ticks_usec()-began})
	print("PAINT_CAPTURE_SLICE ",JSON.stringify({"checks":checks,"failures":failures,"observations":observations,
		"scope":"bounded native capture and original executor fences; no application or physical acceptance"}))
	quit(int(not failures.is_empty()))
