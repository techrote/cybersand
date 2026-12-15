extends SceneTree

const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const Config = preload("res://scripts/pixelboats_config.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Lab = preload("res://scripts/pixelboats_lab.gd")

var checks := 0
var failures := 0

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures <= 24: push_error(message)

func _initialize() -> void:
	var policy := PackedInt32Array([1,0])
	var extents := [Vector2i(512,512),Vector2i(768,512),Vector2i(2048,512),Vector2i(1024,1024),Vector2i(2048,1024),Vector2i(4096,1024),Vector2i(8192,1024)]
	for entry: Dictionary in Config.SCENES:
		for extent: Vector2i in extents:
			var recipe := Scenes.create(str(entry.id),policy,extent)
			_expect(not recipe.is_empty(),"scene recipe "+str(entry.id))
			if recipe.is_empty(): continue
			_expect(recipe.extent == [extent.x,extent.y],"exact requested dimensions")
			var error := Setup.validate(recipe)
			_expect(error.is_empty(),"%s %s: %s"%[entry.id,extent,error])
			for edit: Array in recipe.edits:
				_expect(edit.size()==5,"rectangle recipe")
				_expect(int(edit[0])>=0 and int(edit[1])>=0 and int(edit[2])>0 and int(edit[3])>0 and int(edit[0])+int(edit[2])<=extent.x and int(edit[1])+int(edit[3])<=extent.y,"paint inside canvas")
			var driver := Config.driver(recipe[Config.KEY],extent)
			var region: Rect2i = driver.region
			_expect(region.size.x*region.size.y<=4096,"bounded driver work")
			_expect(Rect2i(Vector2i.ZERO,extent).encloses(region),"driver inside canvas")
	_expect(Config.SCENES.size()==17,"all sixteen successor scenes and the neutral flotation control present")
	var neutral := Scenes.create("neutral_flotation",policy)
	_expect(neutral.pixelboats.solver=="current" and not neutral.pixelboats.enabled,"neutral control names original Water and disables the external wave driver")
	var principal := Scenes.create("long_coast",policy)
	_expect(principal.extent==[8192,1024],"principal first-class default")
	_expect(Scenes.landmarks("long_coast",Vector2i(8192,1024)).size()==10,"ten journey landmarks")
	var sea := Scenes.waterline(Vector2i(8192,1024))
	# This is authored geometry evidence, not a physical traversal claim.
	for x: int in range(160,8032,16):
		for y: int in [sea-3,sea,sea+8,sea+16]:
			var material := 0
			for edit: Array in principal.edits:
				if x>=int(edit[0]) and x<int(edit[0])+int(edit[2]) and y>=int(edit[1]) and y<int(edit[1])+int(edit[3]): material=int(edit[4])
			_expect(material in [0,Setup.WATER],"continuous authored surface route")
	# Four new principal routes retain their actual authored navigable surface
	# and ordered positions. This is geometry, not successful navigation.
	for route: String in ["archipelago","coastal_trench","reef_passage","cargo_route"]:
		var recipe := Scenes.create(route,policy)
		_expect(recipe.get("extent",[])==[8192,1024],"principal route extent "+route)
		var marks := Scenes.landmarks(route,Vector2i(8192,1024))
		_expect(marks.size()==10,"ten route-specific landmarks "+route)
		var last_x: float=0.0
		for marker: Dictionary in marks:
			_expect(float(marker.x)>last_x and float(marker.x)<8192.0 and marker.position.y==sea,"ordered route landmark "+route)
			last_x=float(marker.x)
		for x: int in range(160,8032,64):
			var observed_water: bool=false
			for y: int in [sea-3,sea,sea+8,sea+16]:
				var material: int=0
				for edit: Array in recipe.edits:
					if x>=int(edit[0]) and x<int(edit[0])+int(edit[2]) and y>=int(edit[1]) and y<int(edit[1])+int(edit[3]): material=int(edit[4])
				_expect(material in [0,Setup.WATER],"surface geometry remains open "+route)
				observed_water=observed_water or material==Setup.WATER
			_expect(observed_water,"authored route contains actual Water "+route)
	_expect(Scenes.create("long_coast",policy,Vector2i(8192,8192)).is_empty(),"cell ceiling refusal")
	_expect(Scenes.create("flotation",policy).extent==[512,512],"historical compact extent")
	_expect(Scenes.create("inlet",policy).extent==[768,512],"historical inlet extent")
	for preset: Dictionary in Lab.PRESETS:
		var experiment = Lab.new()
		_expect(experiment.start(str(preset.id),100),"preset admitted")
		for tick: int in range(100,2102):
			var commands: Array = experiment.advance(tick)
			_expect(experiment.advance(tick).is_empty(),"duplicate tick cannot issue repeated impulse")
			for command: Dictionary in commands:
				if command.has("input"):
					_expect(command.input.size()==Lab.BUTTONS.size(),"complete normal input")
					for key: String in Lab.BUTTONS: _expect(command.input[key] is bool,"input boolean")
					_expect(command.move is Vector2 and command.move.is_finite() and command.move.length()<=1.001,"bounded movement")
		_expect(not experiment.is_running(),"finite experiment completes")
	var recorder = Lab.new()
	_expect(not recorder.start("unknown",0),"unknown experiment refused")
	for tick: int in range(1800):
		recorder.observe({"position":Vector2(tick,-tick),"velocity":Vector2(2,3),"hull_mass":3.5},{"physics_tick":tick,"native_tick":tick,"render_fps":60.0})
	var snapshot: Dictionary = recorder.snapshot()
	_expect(snapshot.history.size()==Lab.HISTORY_LIMIT,"history bounded")
	_expect(snapshot.history[0].physics_tick==900 and snapshot.history[-1].physics_tick==1799,"history chronological")
	_expect(not snapshot.history[0].has("simulation_ms"),"unavailable metrics remain absent")
	var csv := "user://pixelboats-contract-test.csv"
	_expect(recorder.export_csv(csv),"explicit CSV export")
	DirAccess.remove_absolute(csv)
	print(JSON.stringify({"suite":"pixelboats_renaissance_contracts","checks":checks,"failures":failures,"scene_canvas_pairs":Config.SCENES.size()*extents.size(),"preset_count":Lab.PRESETS.size()}))
	quit(1 if failures else 0)
