extends SceneTree

const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Limits = preload("res://scripts/workbench_canvas_limits.gd")
const PAIRS := ["kiln","stockworks","glasshouse","skyjack","lastlift","matterworks","greenglass"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func packaged(path: String) -> bool:
	return path.get_file().get_basename() in PAIRS and FileAccess.file_exists(path)


func ids(rows: Array) -> Array:
	return rows.map(func(row: Array) -> String: return row[0])


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	expect(Limits.fits(Vector2i(2048,1024),true),"Deckwalker fits")
	expect(not Limits.fits(Vector2i(2048,1088),true),"Web cell ceiling")
	expect(not Limits.fits(Vector2i(2112,512),true),"Web side ceiling")
	expect(not Limits.fits(Vector2i(1000,512),true),"Web tile alignment")
	expect(Limits.fits(Vector2i(8192,1024),false),"Desktop capacity stays available")
	expect(ids(Maps.browser_maps(false,packaged)).size()==2,"Cellular edition offers two complete packaged starts")
	expect(Maps.browser_maps(false,func(path: String) -> bool: return path.ends_with(".json")).is_empty(),"Missing Play bytes cannot enter Maps")
	var choices := Maps.browser_maps(true,packaged)
	expect("expedition" not in ids(choices),"No over-size generated maps")
	expect("livingmachine" not in ids(choices),"No over-size file maps")
	for id: String in PAIRS+["cableworks","deckwalker","industry","equipment-lab","pressure"]:
		expect(id in ids(choices),"Packaged start "+id)
	var incomplete := Maps.browser_maps(true,func(path: String) -> bool: return packaged(path) and not path.ends_with("greenglass.play"))
	for id: String in Maps.WEB_BASES: expect(id not in ids(incomplete),"Missing base removes "+id)
	set_meta("cybersand_web_map","industry")
	expect(Maps.asked(self)=="industry" and Maps.asked(self)=="","Consume chosen map once")
	set_meta("cybersand_web_map","cableworks")
	expect(Maps.asked(self)=="cableworks","Returning to launcher allows an explicit second choice")
	var physics := CyberWebCapabilities.physics()
	print("WEB PLAY PROBE ",physics)
	expect(physics.ok and physics.is_read_only(),"Isolated Rapier manual stepping and native method")
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	for entry: Array in choices:
		var id: String = entry[0]
		var row := Maps.read(id)
		expect(not row.has("error"),id+" "+str(row.get("error","")))
		if row.has("error"): continue
		var start := Maps.make(row,bridge.default_liquid_policy())
		expect(Limits.fits(Maps.Setup.extent_of(start.setup),true),"Admitted extent "+id)
		var reason := Maps.Setup.validate(start.setup)
		expect(reason.is_empty(),"Authored start "+id+" "+reason)
		reason = Maps.Document.validate(start.document)
		expect(reason.is_empty(),"Layered start "+id+" "+reason)
		if id in Maps.WEB_BASES:
			expect(start.setup.has("deckwalker") and start.setup.start_pilot == start.setup.deckwalker.actor,"Runner "+id)
		if id in Maps.WEB_CELLULAR: expect(start.setup.actors.is_empty(),"Cellular starts have no physical actors")
		print("WEB PLAY START ",id," ",start.setup.extent," ",start.baseline.sha256)
	print("WEB PLAY CATALOGUE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
