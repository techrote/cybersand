extends SceneTree

# Value-only oracle controls. No Main scene, World or physical step is created.
# The captured x/y endpoints are actual source6 observations; the missing native
# opening map and matching discovery identity are explicit synthetic controls.
const Subject = preload("res://tests/test_object_shard_m4_resilience.gd")
var checks: int = 0
var failures: Array[String] = []

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message)
	print("THERMAL_TRACKER_CONTROL ", "PASS " if value else "FAIL ", message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass captured-endpoints.json after --")
		quit(2)
		return
	var input: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var first: Dictionary = input.physical_last.duplicate(true)
	first.x = input.physical_first.x
	first.y = input.physical_first.y
	var last: Dictionary = input.physical_last.duplicate(true)
	var thermal: Dictionary = {7:first.duplicate(true)}
	var opening: int = int(input.floor_open_tick)
	var ending: int = int(input.after_tick)
	var old_frozen_native_map: Dictionary = {1:Vector2(10,10)}
	var later_native_map: Dictionary = {1:Vector2(10,10),7:Vector2(last.x,last.y)}
	var old_maximum: float = 0.0
	for id: int in old_frozen_native_map:
		if later_native_map.has(id) and thermal.has(id):
			old_maximum=maxf(old_maximum,later_native_map[id].distance_to(old_frozen_native_map[id]))
	check(old_maximum==0.0,"old frozen native-ID anchor cannot observe newly physical body 7")
	var tracked: Dictionary = {}
	check(Subject._track_thermal_motion(tracked,thermal,[first],opening,opening)==0.0,
		"first same-roster physical sample establishes a zero-distance anchor")
	var corrected: float = Subject._track_thermal_motion(tracked,thermal,[last],ending,opening)
	check(corrected>75.0 and corrected<76.0,
		"same physical body records retained 75.7119px travel despite missing native opening ID")
	check(absf(corrected-float(input.endpoint_travel))<0.0000001,
		"scalar physical endpoint travel matches the independent retained-endpoint calculation")
	check(tracked.size()==1 and tracked[7].anchor_native_tick==opening \
		and tracked[7].last_native_tick==ending and tracked[7].observations==2,
		"bounded anchor and last evidence retain actual sample order")

	var stationary: Dictionary = {}
	Subject._track_thermal_motion(stationary,thermal,[first],opening,opening)
	check(Subject._track_thermal_motion(stationary,thermal,[first],ending,opening)==0.0,
		"stationary actual body cannot earn travel")
	var pre_open: Dictionary = {}
	check(Subject._track_thermal_motion(pre_open,thermal,[first],opening-1,opening)==0.0 \
		and pre_open.is_empty(),"pre-opening physical position cannot become an anchor")
	check(Subject._track_thermal_motion(pre_open,thermal,[last],opening,opening)==0.0,
		"movement completed before the opening earns no post-opening distance")
	check(Subject._track_thermal_motion({},thermal,[last],ending,-1)==0.0,
		"unopened support cannot earn a motion witness")
	var missing: Dictionary = {}
	check(Subject._track_thermal_motion(missing,thermal,[],opening,opening)==0.0 \
		and missing.is_empty(),"missing physical body cannot be replaced by a native-only position")
	Subject._track_thermal_motion(missing,thermal,[first],opening+1,opening)
	check(Subject._track_thermal_motion(missing,thermal,[],ending,opening)==0.0 \
		and missing[7].observations==1,"absent later physical observation cannot manufacture travel")
	var late: Dictionary = {}
	Subject._track_thermal_motion(late,{},[first],opening,opening)
	check(late.is_empty(),"undiscovered body cannot earn a thermal motion witness")
	Subject._track_thermal_motion(late,thermal,[first],opening+2,opening)
	check(Subject._track_thermal_motion(late,thermal,[last],ending,opening)>75.0 \
		and late[7].anchor_native_tick==opening+2,
		"later thermal discovery starts at its first eligible actual physical sample")
	for field: String in ["generation","body_generation","geometry_revision","geometry_digest"]:
		var replaced: Dictionary = {}
		Subject._track_thermal_motion(replaced,thermal,[first],opening,opening)
		var changed: Dictionary = last.duplicate(true)
		changed[field] = str(last[field])+"-changed" if field=="geometry_digest" else int(last[field])+1
		check(Subject._track_thermal_motion(replaced,thermal,[changed],ending,opening)==0.0 \
			and replaced[7].observations==1,"changed "+field+" cannot inherit a physical anchor")
	for mass: float in [0.0,3.0]:
		var wrong_mass: Dictionary = last.duplicate(true)
		wrong_mass.mass=mass
		check(Subject._track_thermal_motion({},thermal,[wrong_mass],ending,opening)==0.0,
			"non-small physical mass "+str(mass)+" cannot earn the fragment witness")
	var nonfinite: Dictionary = last.duplicate(true)
	nonfinite.x=INF
	check(Subject._track_thermal_motion({},thermal,[nonfinite],ending,opening)==0.0,
		"nonfinite physical position cannot earn travel")
	print("THERMAL_TRACKER_INDEPENDENT_RESULT ",JSON.stringify({"schema":"objectshard-m4-thermal-tracker-independent-v1",
		"scope":"value-only exact helper controls; no Main, native World, Rapier interval or owner acceptance",
		"checks":checks,"failures":failures,"old_frozen_native_map_travel":old_maximum,
		"same_roster_physical_travel":corrected,"track":tracked,
		"fixture_source_sha256":FileAccess.get_sha256("res://tests/test_object_shard_m4_resilience.gd"),
		"captured_input_sha256":FileAccess.get_sha256(args[0])}))
	quit(0 if failures.is_empty() else 1)
