extends "res://tests/test_deckwalker_rope.gd"

# Aim with the existing in-viewport sampler. The ordinary actor still
# articulates the wrist and owns the launch, recoil and delayed contact.
func _shutter() -> int:
	var world: Object = controller.material._world
	var extent := 0
	for x: int in range(1253,1259):
		for y: int in range(631,660):
			if world.stored_material_at(x,y) in [28,29,35]: extent+=1
	return extent


func exercise() -> void:
	if not check(bench.toggle_pause(),"run Industry"): return
	if not await turns(24): return
	var camera: Transform2D = host.workbench_presentation_frame.camera_mapping
	host.fixed_pointer = host._world_view_screen_transform().affine_inverse()*(camera*Vector2(1256,618))
	for step: int in 2:
		tap(KEY_COMMA)
		if not await turns(6): return
	if not await turns(45): return
	var before: Dictionary = bench.actor_observation(1).equipment
	var shutter := _shutter()
	print("PORT ",shutter," ",before.name," ",before.muzzle," ",before.aim_direction)
	if not check(before.name=="Snap charge" and shutter>120,"intact shutter and selected head"): return
	key(KEY_M,true)
	if not await turns(3): return
	key(KEY_M,false)
	if not await turns(20): return
	var shot: Dictionary = bench.actor_observation(1).equipment
	check(shot.accepted_uses==1 and shot.last_receipt.reason=="launched","one admitted shot")
	check(_shutter()==shutter,"no excavation from launch alone")
	await capture("industry-flight")
	if not await turns(77): return
	var after := _shutter()
	var gear: Dictionary = bench.actor_observation(1).equipment
	records.append({"original":shutter,"remaining":after,"muzzle":before.muzzle,"direction":before.aim_direction,"shot":shot.last_receipt})
	check(after<shutter and after>0,"delayed charge excavates the local shutter")
	check(gear.body_id==before.body_id and gear.machines.units[2].cycles>before.machines.units[2].cycles,
		"same equipment and independent production after impact")
	await capture("industry-breach")
