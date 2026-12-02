extends "res://tests/pixeltanks/test_mechanogenesis_workshop_job.gd"
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")

func axis_keys(workshop:Node,target:Vector3)->void:
	var view:Dictionary=workshop.runtime.equipment.refresh_observation()
	var negative:Array[Key]=[KEY_S,KEY_A,KEY_Q]
	var positive:Array[Key]=[KEY_W,KEY_D,KEY_E]
	for index:int in range(3):
		var error:float=target[index]-float(view.actuators[index].target)
		key(negative[index],error<-.0101)
		key(positive[index],error>.0101)

func pose_turns(workshop:Node,target:Vector3,count:int)->void:
	for index:int in range(count):
		axis_keys(workshop,target)
		await turns(workshop,1)
	for code:Key in [KEY_S,KEY_A,KEY_Q,KEY_W,KEY_D,KEY_E]:key(code,false)

func find_button(node:Node,label:String)->Button:
	if node is Button and node.text==label:return node
	for child:Node in node.get_children():
		var found:Button=find_button(child,label)
		if found!=null:return found
	return null

func _run()->void:
	var started:int=Time.get_ticks_usec()
	root.size=Vector2i(1920,1080)
	check(DisplayServer.get_name()!="headless","actual graphical Atlas operation")
	if DisplayServer.get_name()=="headless":
		print("MECHANOGENESIS_ATLAS_WORKSHOP "+JSON.stringify({"checks":checks,"failures":failures,"headless":true}))
		quit(1)
		return
	check(change_scene_to_file("res://pixeltanks.tscn")==OK,"ordinary Workshop opens")
	await process_frame
	await process_frame
	var workshop:Node=current_scene
	workshop._vehicles.select(workshop.Definitions.ids().find("atlas"))
	workshop._worlds.select(workshop.Worlds.ENVIRONMENTS.find("proving_ground"))
	workshop._recommend_canvas(workshop._worlds.selected)
	workshop._open()
	var runtime:Node=workshop.runtime
	check(runtime.active() and runtime.config.definition.id=="atlas","ordinary catalogue selects Atlas")
	workshop._zoom=0
	workshop._camera_mode.select(1)
	workshop._toggle_equipment()
	key(KEY_DOWN,true)
	await pulse(workshop,KEY_O)
	await pose_turns(workshop,Vector3(-.65,1.3,-.45),239)
	var hook:Vector2=Equipment._pose(runtime.equipment.bodies()[runtime.equipment._bucket_index]).origin
	var placement:=Vector2(hook.x,361)
	workshop._object_kind.select(0)
	var place:Button=find_button(workshop,"Place object")
	check(place!=null,"ordinary object placement control exists")
	if place!=null:place.pressed.emit()
	await process_frame
	var content:Rect2=workshop._content_rect()
	var mouse:Vector2=workshop._canvas.global_position+content.position+(placement-Vector2(runtime.view.position))/Vector2(runtime.view.size)*content.size
	pointer(mouse)
	await process_frame
	var click:=InputEventMouseButton.new()
	click.position=mouse
	click.global_position=mouse
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	await process_frame
	click=click.duplicate() as InputEventMouseButton
	click.pressed=false
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	await process_frame
	check(runtime.objects.count()==1,"ordinary mouse placement admits one independent crate")
	if runtime.objects.count()!=1:
		print("ATLAS_WORKSHOP_DIAGNOSTIC "+workshop._message)
		await _finish_atlas(started,workshop,{})
		return
	await pose_turns(workshop,Vector3(-.65,1.3,-.45),120)
	var crate:RigidBody2D=runtime.objects.bodies()[0]
	var identity:int=crate.get_instance_id()
	var before:Vector2=Equipment._pose(crate).origin
	await screenshot("atlas-independent-object")
	for index:int in range(240):
		axis_keys(workshop,Vector3(-.2,1.3,-.45))
		key(KEY_M,index%4==0)
		await turns(workshop,1)
		if runtime.equipment.refresh_observation().grapple_attached:break
	key(KEY_M,false)
	check(bool(runtime.equipment.refresh_observation().grapple_attached),"ordinary M attaches the physical hook")
	await pose_turns(workshop,Vector3(-1.35,1.05,-.8),300)
	var raised:Vector2=Equipment._pose(crate).origin
	check(before.y-raised.y>15,"ordinary full keyboard axes lift actual independent mass")
	check(crate.get_instance_id()==identity and crate.mass==2 and runtime.objects.count()==1,"independent payload custody and mass remain exact")
	workshop._message="Supported Atlas lifted this independent mass-2 crate through finite powered joints. N releases the same physical object."
	await screenshot("atlas-powered-independent-lift")
	await pulse(workshop,KEY_N)
	check(not bool(runtime.equipment.refresh_observation().grapple_attached),"ordinary N releases the physical hook")
	await pose_turns(workshop,Vector3(-1.35,1.05,-.8),180)
	check(Equipment._pose(crate).origin.y>raised.y+15 and crate.get_instance_id()==identity,"released object falls under gravity with its identity")
	await screenshot("atlas-released-object")
	key(KEY_DOWN,false)
	await _finish_atlas(started,workshop,{"lift_cells":before.y-raised.y,"crate_mass":crate.mass,"placement":placement})

func _finish_atlas(started:int,workshop:Node,details:Dictionary)->void:
	workshop._canvas.texture=null
	workshop.runtime.close()
	check(not workshop.runtime.active(),"complete actual Workshop retirement")
	workshop.queue_free()
	await process_frame
	await process_frame
	print("MECHANOGENESIS_ATLAS_WORKSHOP "+JSON.stringify({"checks":checks,"failures":failures,"screenshots":frames,"actual_coupled_turns":coupled_turns,"details":details,"headless":DisplayServer.get_name()=="headless","wall_ms":(Time.get_ticks_usec()-started)/1000.0,"physical_owner_acceptance":false,"scope":"ordinary graphical controls and object placement; no live pose injection","workshop_sha256":FileAccess.get_sha256("res://scripts/pixeltanks/pixeltanks_workshop.gd"),"observer_sha256":FileAccess.get_sha256("res://tests/pixeltanks/test_mechanogenesis_workshop_atlas.gd")}))
	quit(0 if failures.is_empty() else 1)
