extends SceneTree
const Runtime = preload("res://scripts/pixelflyers/atmosphere_runtime.gd")
const Air = preload("res://scripts/pixelflyers/atmosphere.gd")
const View = preload("res://scripts/pixelflyers/atmosphere_view.gd")
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("WEATHER_VIEW: " + message)

func run() -> void:
	var weather = Runtime.new()
	check(weather.configure(Air.preset("storm_front"),Vector2(8192,1024),Vector2(1000,400)),"shared weather prepared")
	var view = View.new()
	root.add_child(view)
	view.size = Vector2(1280,720)
	await process_frame
	var before: Dictionary = weather.snapshot()
	var camera := Rect2(500,100,1000,600)
	var content := Rect2(20,30,1200,660)
	view.present(weather,camera,content)
	check(view.diagnostics().active,"ordinary camera projection admitted")
	check(view.mouse_filter == Control.MOUSE_FILTER_IGNORE,"overlay cannot steal flight controls")
	check(view._screen(camera.position) == content.position and view._screen(camera.end) == content.end,"camera endpoints map to actual content pixels")
	check(view.texture_rebuilds == 1,"initial bounded cloud texture prepared")
	check(Rect2(Vector2.ZERO,Vector2(View.GRID_SIZE)).encloses(view._cloud_source_rect()),"visible content crops a bounded source region from the padded cloud texture")
	check(view._clipped_radius(content.position+Vector2(2,100),20.0)==2.0,"edge puff presentation cannot tint letterbox pixels")
	check(view._clipped_radius(content.position-Vector2(2,0),20.0)==0.0,"off-content presentation puff is hidden without physical retirement")
	for index: int in 60:
		var point: Vector2 = camera.position+Vector2(index*17.0,index*7.0)
		check(weather.clouds.cloud_density(point) == float(weather.clouds.sample(point).cloud_density),"render-only condensate query equals semantic scalar exactly")
	check(weather.snapshot() == before,"presentation cannot advance or mutate semantic weather")
	view.present(weather,camera,content)
	check(view.texture_rebuilds == 1,"same-tick presentation reuses texture")
	camera.position += Vector2(40,0)
	view.present(weather,camera,content)
	check(view.texture_rebuilds == 1,"within-halo camera movement reprojects retained world-space texture")
	check(Rect2(Vector2.ZERO,Vector2(View.GRID_SIZE)).encloses(view._cloud_source_rect()),"panned content still addresses the retained texture within its bounds")
	view.vectors_visible = true
	view.present(weather,camera,content)
	check(view._vectors.size() == 60,"diagnostic field has bounded sixty-point population")
	check(weather.snapshot() == before,"diagnostic vectors cannot advance weather")
	camera.position += Vector2(1000,0)
	view.present(weather,camera,content)
	check(view.texture_rebuilds == 2,"outside-halo camera move refreshes coverage")
	camera.size *= 0.5
	view.present(weather,camera,content)
	check(view.texture_rebuilds == 3,"zoom refreshes correct camera coverage")
	for step: int in 6: check(weather.advance(1.0/60.0,Vector2(1000,400)).accepted,"semantic owner advances")
	view.present(weather,camera,content)
	check(view.texture_rebuilds == 4,"new scalar tick refreshes clouds")
	view.present(weather,Rect2(),content)
	check(not view.diagnostics().active,"invalid camera is safely hidden")
	view.present(weather,camera,content)
	check(view.diagnostics().active,"valid camera recovers without weather reset")
	var retained_builds: int = view.texture_rebuilds
	check(weather.reconfigure(Air.preset("gusts")),"legacy analytical field admitted without transport")
	var retained_legacy: Dictionary = weather.snapshot()
	view.present(weather,camera,content)
	check(view.diagnostics().active and not view.diagnostics().transport_active and view._vectors.size()==60,
		"explicit wind-vector request remains available on analytical-only weather")
	check(view.texture_rebuilds==retained_builds and view._particles.is_empty() and view._rain.is_empty(),
		"analytical diagnostic vectors do not activate cloud textures or transported particles")
	view.vectors_visible = false
	view.present(weather,camera,content)
	check(not view.diagnostics().active and weather.snapshot()==retained_legacy,
		"closing legacy diagnostic overlay leaves weather and transport unchanged")
	view.clear()
	check(not view.diagnostics().active and view._particles.is_empty(),"clear drops presentation references and draw buffers")
	var result: Dictionary = view.diagnostics()
	view.queue_free()
	await process_frame
	print("PIXELFLYERS_WEATHER_VIEW_RESULT " + JSON.stringify({"assertions":checks,"failures":failures,"measurements":result,
		"scope":"headless camera/buffer/lifecycle contract; actual pixel appearance requires graphical application gate"}))
	quit(0 if failures.is_empty() else 1)
