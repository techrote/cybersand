extends SceneTree
# Replays the actual full-span pad failure at the original Workshop world edge.
# Native admission, capacity and finite motor contracts remain authoritative.
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions=preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
var checks:int=0
var failures:Array[String]=[]
var cases:Array=[]
func _initialize()->void:call_deferred("_run")
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures.append(message);printerr("OWNER_BOUNDARY_FAIL "+message)
func _run()->void:
	for direction:float in [1.0,-1.0]:
		var runtime:Node=Runtime.new();root.add_child(runtime)
		var definition:Dictionary=Definitions.entry("mammoth","raycast_virtual")
		# The original Dictionary.merge default silently kept Mammoth damping 26.
		# Apply the authored boundary specimen explicitly and verify the admitted
		# runtime values; never mistake a rejected override for this candidate.
		definition.merge({"support_span_ratio":1.0,"projected_wheel_radius":true,"spring_damping":40.0},true)
		check(runtime.configure({"definition":definition,"environment":"suspension","extent":Vector2i(1024,512),"workers":1}),"bounded wider support definition admits")
		if not runtime.active():runtime.free();continue
		var admitted:Dictionary=runtime.vehicle.definition
		check(is_equal_approx(float(admitted.spring_damping),40.0) and is_equal_approx(float(admitted.support_span_ratio),1.0) and bool(admitted.projected_wheel_radius) and is_equal_approx(float(admitted.drive_torque),4600.0),"actual boundary specimen admits intended damping and unchanged drive rating")
		var turns:int=2400 if direction>0 else 480
		var boundary_seen:bool=false
		var first_failure:Dictionary={}
		var maximum_moves:int=0
		for turn:int in range(turns):
			var previous:int=runtime.tick;var physical:int=runtime.bridge.manual_step_count()
			var state:Dictionary=runtime.step({"drive":direction if turn>=120 else 0.0,"brake":turn<120},true)
			var receipt:Dictionary=state.material.get("terramechanics",{})
			if runtime.failed or runtime.tick!=previous+1 or state.native_tick!=runtime.tick or runtime.bridge.manual_step_count()!=physical+1 or not receipt.get("ok",false):
				first_failure={"tick":previous,"error":runtime.last_error,"material":state.material,"vehicle":state.vehicle};break
			if int(receipt.get("lost_cells",1))!=0 or int(receipt.removed_cells)!=int(receipt.deposited_cells) or int(receipt.removed_cells)>48 or int(receipt.examined_cells)>24576:
				first_failure={"tick":previous,"error":"native conservation or capacity","material":state.material};break
			maximum_moves=maxi(maximum_moves,int(receipt.removed_cells))
			for row:Dictionary in receipt.get("contacts",[]):
				if int(row.left)<0 or int(row.left)+int(row.width)>1024:
					first_failure={"tick":previous,"error":"outside actual native pressure crop","row":row};break
				if (int(row.left)<8 or int(row.left)+int(row.width)>1016) and int(row.width)<15:boundary_seen=true
			if not first_failure.is_empty():break
		var final:Dictionary=runtime.observation()
		check(first_failure.is_empty() and runtime.tick==turns,"every original stair/edge turn completes")
		check(boundary_seen,"actual native pressure pad narrows at world boundary")
		check(final.position.x>985.0 if direction>0 else final.position.x<38.0,"real chassis reaches the colliding boundary")
		check(absf(float(final.vehicle.rotation))<0.1,"chassis remains upright against physical wall")
		cases.append({"direction":direction,"definition":Definitions.portable(admitted),"turns":runtime.tick,"position":final.position,"pitch":final.vehicle.rotation,"boundary_seen":boundary_seen,"maximum_moves":maximum_moves,"first_failure":first_failure})
		runtime.close();runtime.free();await process_frame
	print("OWNER_CONTACT_BOUNDARIES "+JSON.stringify({"checks":checks,"failures":failures,"cases":cases,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)
