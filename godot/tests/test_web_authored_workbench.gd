extends "res://tests/test_persistent_areas_ordinary_launcher.gd"

# Native Workbench end-to-end counterpart to tools/web/test_play_files.mjs.
# Launch with -- --workbench. Exercise the post-chooser adapter directly so
# the desktop owner applies an actual 16-bit decoration and native Play cell.
const Files = preload("res://scripts/workbench_browser_files.gd")
const Strata = preload("res://scripts/depth/workbench_layer_document.gd")

func exercise() -> void:
	Files.mount(bench,bench._name.get_parent())
	var files := bench.get_node(Files.NODE_NAME)
	if not await until(settled,"Workbench installed"): return
	var start := Setup.fresh(bench._liquids.bridge.default_liquid_policy(),Vector2i(512,512))
	start.edits = [[256,104,4,5,301]]
	var name := "web-" + Crypto.new().generate_random_bytes(8).hex_encode()
	var prev: String = bench._name.text
	var existing := "import-" + name
	var path := Setup._path(existing)
	var destination := Setup._path(existing+"-2")
	if not check(not FileAccess.file_exists(path) and not FileAccess.file_exists(destination),"Fresh fixture names"): return
	var scene := Strata.default_document(Vector2i(512,512))
	Strata.plane(scene,"scripted").rectangles = [[28,35,8,8,256]]
	if not check(Strata.write_named(existing,start,{},{},scene).is_empty(),"Desktop authored fixture saved"): return
	var bytes := FileAccess.get_file_as_bytes(path)
	var hash := FileAccess.get_sha256(path)
	var generation: int = host.last_uploaded_world_generation
	files._selected(name+".cybersand",bytes.slice(0,-1))
	check(not files._confirm.visible and bench._name.text==prev and generation==host.last_uploaded_world_generation,"Truncated input retained the current World")
	files._selected(name+".cybersand",bytes)
	if not check(files._confirm.visible and bench._name.text==prev,"Import waits for confirmation"): return
	files._confirm.hide()
	files._confirm.canceled.emit()
	check(files._offer.is_empty() and generation==host.last_uploaded_world_generation and bench._name.text==prev,"Cancellation leaves the World and file selection alone")
	files._selected(name+".cybersand",bytes)
	files._confirm.hide()
	files._confirm.confirmed.emit()
	if not await until(func() -> bool: return settled() and generation!=host.last_uploaded_world_generation,"Confirmed import reached a fresh native World"): return
	if not check(bench._name.text==existing+"-2" and not FileAccess.file_exists(destination),"Imported world gets an unused name and waits for Save"): return
	check(await native_cell(Vector2i(257,105))==301,"Imported material ID 301 survived native admission")
	check(bench.strata.has_document() and Strata.plane(bench.strata._document,"scripted").rectangles==[[28,35,8,8,256]],"Decoration remains independent of Play")
	check(bench.save_setup(),"Shared Save admits the imported start")
	var reopened := Strata.read_named(bench._name.text)
	check(reopened.get("setup",{}).get("edits",[])==start.edits and reopened.get("document",{})==scene,"Shared Load preserves Play and decoration")
	check(FileAccess.get_sha256(path)==hash,"Original desktop file retained")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(destination)
