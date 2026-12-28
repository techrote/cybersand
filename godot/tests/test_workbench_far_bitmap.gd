extends "res://tests/test_workbench_flagship_events.gd"

## One edition in a disposable Windows profile. Exercise only the distant sky.
const Plate = preload("res://scripts/depth/strata_far_bitmap.gd")
const Layout = preload("res://scripts/depth/workbench_layer_document.gd")


func exercise() -> bool:
	if not check(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","Vulkan Forward+"): return false
	# Tower L includes the embedded image replacement and reopen path below.
	if not OS.has_environment("CYBERSAND_FLAGSHIP"): site = "tower-l"
	var kind := site.get_slice("-",0)
	if not check(kind in Plate.PRESETS,"Choose a Places edition with a distant sky"): return false
	var preset := str(Plate.PRESETS[kind])
	if not check(Maps._install(ui,site,"","",false),"Open "+site): return false
	if not await until(func() -> bool: return installed() and not ui.presenting and ui._name.text==site,"Install "+site): return false
	var layers: Node = ui.strata
	var original: Dictionary = layers.document()
	var plate: TextureRect = layers.presenter._far
	if not check(plate.visible and original.presentation.far_bitmap.source==preset,"Distant bitmap enabled"): return false
	var plain: Dictionary = Layout.default_document(Vector2i(1024,1024))
	Plate.for_site(plain,{"places":{"sky":0}})
	if not check(not plain.presentation.has("far_bitmap") and Layout.plane(plain,"background").visible,"Classic material view intact"): return false
	if not check(Layout.plane(original,"effects").visible and Layout.plane(original,"scripted").visible and not Layout.plane(original,"background").visible,"True far only"): return false
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	for i: int in 6: await process_frame
	await capture("01-overview")
	ui.set_camera(0)
	ui._set_view(Vector2(160,0),Vector2i(1280,720))
	for i: int in 4: await process_frame
	var at := plate.position.x
	await capture("02-normal")
	ui._set_view(Vector2(460,0),Vector2i(1280,720))
	for i: int in 4: await process_frame
	var drift: float = (at - plate.position.x)*1280.0/layers.presenter._content.size.x
	if not check(drift>0.0 and drift<300.0,"Slower drift than foreground"): return false
	evidence.append({"camera_delta":300,"far_delta":drift})
	await capture("03-pan")
	if site != "tower-l": return true
	ui.open_strata()
	var panel: Control = layers._panel
	var sky: HBoxContainer = panel._sky
	if not check(sky._choice.selected==Plate.CHOICES.find(preset),"Selected preset"): return false
	layers._window.size = Vector2i(638,580)
	for i: int in 3: await process_frame
	await capture("04-layers")
	if not check(sky._remove.get_global_rect().end.x<=layers._window.size.x,"PNG controls fit at compact width"): return false
	sky._choice.item_selected.emit(0)
	if not check(not plate.visible and not layers.document().presentation.has("far_bitmap"),"Sky off"): return false
	if not check(layers.set_layer_option("background","visible",true),"Show retained material skyline"): return false
	layers._window.hide()
	await capture("05-material-far")
	if not check(layers.set_layer_option("background","visible",false),"Hide retained material skyline"): return false
	ui.open_strata()
	sky._choice.item_selected.emit(Plate.CHOICES.find("basin"))
	if not check(plate.visible and layers.document().presentation.far_bitmap.source=="basin","Change preset"): return false
	sky._browse()
	sky._picker.hide()
	sky._picker.file_selected.emit(ProjectSettings.globalize_path("res://data/horizons/hollow.png"))
	if not check(plate.visible and layers.document().presentation.far_bitmap.source=="custom","Load PNG / "+str(ui.message)): return false
	var selected: Dictionary = layers.document().presentation.far_bitmap
	if not check(not selected.png.contains("res://") and layers.document().planes==original.planes,"Pixels embedded, no material changes"): return false
	if not check(not layers.set_far_bitmap({"source":"custom","png":"00"}) and selected==layers.document().presentation.far_bitmap,"Malformed replacement retained original"): return false
	if not check(layers.set_mode("flat") and not plate.visible and layers.set_mode("stack") and plate.visible,"Flat and stack isolation"): return false
	layers._window.hide()
	await capture("06-imported")
	var serial: int = host._microscenario_request_serial
	ui._name.text = "sky-check"
	if not check(ui.save_setup(),"Save embedded sky / "+str(ui.message)): return false
	sky._remove.pressed.emit()
	if not check(not plate.visible,"Clear session choice"): return false
	if not check(ui.load_setup(),"Load saved sky / "+str(ui.message)): return false
	if not await until(func() -> bool: return host._microscenario_request_serial!=serial and installed() and not ui.presenting,"Reopen"): return false
	if not check(ui.strata.presenter._far.visible and ui.strata.document().presentation.far_bitmap==selected,"Restore exact embedded PNG"): return false
	if not check(ui.strata.document().planes==original.planes,"Four planes unchanged after reopen"): return false
	await capture("07-reopen")
	return true
