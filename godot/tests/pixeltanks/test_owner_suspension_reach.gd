extends SceneTree
# Actual spawn fall and original Traction Laboratory ledge. The long geometric
# search ray must not become a longer strut or provide a distant damping force.
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions=preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
var checks:int=0
var failures:Array[String]=[]
var cases:Array=[]
var output:String=OS.get_environment("CYBERSAND_OWNER_TANKS_OUTPUT")
var graphical:bool=false
var picture:TextureRect
var images:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func _capture(runtime:Node,label:String)->void:
	if not graphical:return
	var position:Vector2=runtime.observation().position
	runtime.set_view(Rect2i(Vector2i(position)-Vector2i(128,72),Vector2i(256,144)))
	runtime.refresh_render(true)
	await process_frame
	await RenderingServer.frame_post_draw
	var path:String=output.path_join(label+".png")
	var frame:Image=root.get_texture().get_image()
	if not frame.is_empty() and frame.save_png(path)==OK:images.append(path)
	else:failures.append("actual graphical capture "+label)
func _case(model:String,environment:String,turns:int)->void:
	var runtime:Node=Runtime.new();root.add_child(runtime)
	var definition:Dictionary=Definitions.entry(model,"raycast_virtual")
	if model=="mammoth":definition.merge({"support_span_ratio":1.0,"projected_wheel_radius":true,"rigid_footprint_normals":true,"spring_damping":40.0})
	_check(runtime.configure({"definition":definition,"environment":environment,"extent":Vector2i(1024,512),"workers":1}),model+" actual course admission")
	if not runtime.active():runtime.free();return
	if graphical:picture.texture=runtime.viewport.get_texture()
	runtime.vehicle.show_overlay=true
	await process_frame
	var unreachable_rows:int=0
	var invalid_reactions:int=0
	var drop_witnesses:int=0
	var first_invalid:Dictionary={}
	var terminal:Dictionary={}
	var window:Array=[]
	var maximum_x:float=0.0
	var native_ok:bool=true
	for turn:int in range(turns):
		var pose:Transform2D=PhysicsServer2D.body_get_state(runtime.vehicle.chassis_body().get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var down:Vector2=pose.y.normalized()
		var previous:int=runtime.tick;var physics:int=runtime.bridge.manual_step_count()
		var action:Dictionary={"brake":turn<120,"drive":0.65 if model=="mammoth" and turn>=120 else 0.0}
		var state:Dictionary=runtime.step(action,true)
		var soil:Dictionary=state.material.get("terramechanics",{})
		if runtime.failed or runtime.tick!=previous+1 or state.native_tick!=runtime.tick or runtime.bridge.manual_step_count()!=physics+1:
			terminal={"before_tick":previous,"error":runtime.last_error,"state":state};break
		native_ok=native_ok and bool(soil.get("ok",false)) and int(soil.get("lost_cells",1))==0 and int(soil.get("removed_cells",-1))==int(soil.get("deposited_cells",-2)) and int(soil.get("removed_cells",999))<=48 and int(soil.get("examined_cells",999999))<=24576
		maximum_x=maxf(maximum_x,state.position.x)
		var witnessed:Array=[]
		for row:Dictionary in runtime.vehicle.raycast_contact_rows():
			if row.source=="none" or row.track_side!="left":continue
			var normal:Vector2=row.normal
			var cosine:float=-down.dot(normal)
			if cosine<0.25 or normal.dot(Vector2.UP)<0.25:continue
			var span:float=float(definition.chassis_size.x)*float(definition.get("support_span_ratio",0.72))
			var local_mount:=Vector2(lerpf(-span*0.5,span*0.5,float(row.station)/float(int(definition.wheel_count)-1)),float(definition.chassis_size.y)*0.25)
			var mount:Vector2=pose*local_mount
			var actual_extension:float=mount.distance_to(Vector2(row.position))+float(row.get("support_distance_offset",0.0))-float(definition.wheel_radius)/cosine
			if actual_extension<=float(definition.suspension_travel)+0.001:continue
			unreachable_rows+=1
			if state.position.x>390.0 and state.position.x<445.0:drop_witnesses+=1
			var witness:Dictionary={"tick":runtime.tick,"mount":mount,"point":row.position,"normal":normal,"required_extension":actual_extension,"maximum_extension":definition.suspension_travel,"normal_load":row.normal_load,"contact":row.contact,"geometric_contact":row.geometric_contact,"input":action,"pose":pose}
			witnessed.append(witness)
			if bool(row.contact) or absf(float(row.normal_load))>0.000001:
				invalid_reactions+=1
				if first_invalid.is_empty():first_invalid=witness.duplicate(true)
		if model=="mammoth" and runtime.tick>=1160 and runtime.tick<=1280:window.append({"tick":runtime.tick,"position":state.position,"pitch":state.vehicle.rotation,"unreachable":witnessed,"contacts":runtime.vehicle.raycast_contact_rows(),"material":soil})
		if graphical and ((model=="excavator" and runtime.tick in [8,16,24]) or (model=="mammoth" and runtime.tick>=1160 and runtime.tick<=1280 and runtime.tick%4==0)):await _capture(runtime,"reach-"+model+"-"+str(runtime.tick))
	_check(unreachable_rows>0,model+" real surface observed beyond suspension reach")
	_check(invalid_reactions==0,model+" no spring or damping reaction beyond physical reach")
	_check(terminal.is_empty() and runtime.tick==turns,model+" exactly one native and Rapier step per turn")
	_check(native_ok,model+" native conservation and original finite budgets")
	if model=="mammoth":_check(maximum_x>420.0 and drop_witnesses>0,"original ledge reached with actual distant-ground witnesses")
	cases.append({"model":model,"environment":environment,"definition":Definitions.portable(definition),"turns":runtime.tick,"unreachable_rows":unreachable_rows,"invalid_reactions":invalid_reactions,"drop_witnesses":drop_witnesses,"maximum_x":maximum_x,"first_invalid":first_invalid,"terminal_refusal":terminal,"original_drop_interval":window,"input_sequence":[{"from":1,"through":120,"brake":true},{"from":121,"through":turns,"drive":0.65 if model=="mammoth" else 0.0}],"drop_gameplay_qualified":false})
	if graphical:picture.texture=null
	runtime.close();runtime.free();await process_frame
func _run()->void:
	if output.is_empty():output="user://pixeltanks/owner-suspension-reach"
	DirAccess.make_dir_recursive_absolute(output)
	graphical=DisplayServer.get_name()!="headless"
	if graphical:
		root.size=Vector2i(1280,720)
		picture=TextureRect.new();picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;root.add_child(picture)
	await _case("excavator","owner_workyard",180)
	await _case("mammoth","traction",1600)
	var sources:Dictionary={}
	for path:String in ["scripts/pixeltanks/pixeltanks_vehicle.gd","scripts/pixeltanks/pixeltanks_vehicle_definition.gd","scripts/pixeltanks/pixeltanks_worlds.gd","track_lab/models/raycast_track.gd","tests/pixeltanks/test_owner_suspension_reach.gd"]:sources[path]=FileAccess.get_sha256("res://"+path)
	var report:Dictionary={"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"sources_sha256":sources,"godot":Engine.get_version_info(),"dt":Runtime.DT,"checks":checks,"failures":failures,"cases":cases,"screenshots":images,"owner_physically_qualified":false}
	var file:=FileAccess.open(output.path_join("reach.json"),FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print("OWNER_SUSPENSION_REACH "+JSON.stringify({"checks":checks,"failures":failures,"report":output.path_join("reach.json")}))
	quit(0 if failures.is_empty() else 1)
