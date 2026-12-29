extends RefCounted
## The Meridian itinerary uses ordinary Wideworld geometry. Survey gates are
## authored edits previewed in amber. Measurements always come from Play.
const Setup = preload("res://scripts/workbench_setup.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const Wide = preload("res://scripts/workbench_wideworld.gd")

static func furnish(data: Dictionary) -> void:
	data[Setup.SURVEYS] = tasks()
	# At Cinder, a thin bed of real Dust on the wood forms a severable fuse.
	# The end caps keep a fresh charge still until the player lights it.
	data.edits.append_array([[5525,243,3,20,Wide.IRON],[5622,243,3,20,Wide.IRON],
		[5528,245,94,18,Setup.DUST],[5525,242,3,2,Wide.AMBER],[5622,242,3,2,Wide.CYAN]])



static func tasks() -> Array:
	return [
		_task("Beacon · Sand clock","Drain the hidden ballast below Scout's runway.",
			[431,394,30,4],[340,398,220,57],Setup.SAND,320),
		_task("Ochre · First pour","Open the left hopper. Can you build a dune over the first divider?",
			[1358,330,24,6],[1290,336,236,106],Setup.SAND,500),
		_task("Ochre · Oxide","Release the second charge. Paint a ramp first to steer the rust into the sand.",
			[1662,330,24,6],[1510,336,250,106],Setup.RUST,500),
		_task("Highwater · Spillway","Break the west sluice. Watch the stream under the arch.",
			[2369,248,6,30],[2275,278,252,166],Setup.WATER,80),
		_task("Leviathan · Last bite","Empty the skull into the spaces between its teeth.",
			[4908,282,32,6],[4820,288,190,58],Setup.SAND,240),
		_task("Cinder · Fire line","Light the fuse. On a fresh start, cut a gap across the dust bed to spare its far end.",
			[5528,245,8,18],[5536,245,86,18],Setup.DUST,-200,Setup.FIRE),
		_task("Prism · Refraction","Pierce the ice reservoir. Catch Water between the crystals.",
			[6590,242,10,20],[6480,262,230,185],Setup.WATER,80),
		_task("Orrery · Starfall","Crack the hourglass. Try a hand-drawn funnel in the lower orbits.",
			[7668,278,24,10],[7570,288,220,152],Setup.DUST,120)
	]

static func _task(title: String, hint: String, gate: Array, region: Array, material: int,
		change: int, ink: int = 0) -> Dictionary:
	return {"label":title,"hint":hint,"gate":gate,"region":region,"material":material,"change":change,"ink":ink}

static func panorama() -> Dictionary:
	var doc := Layers.default_document(Wide.EXTENT)
	doc.presentation.enabled = true
	doc.presentation.fog_strength = 0.29
	doc.presentation.parallax_strength = 0.0
	var back := Layers.plane(doc,"background")
	var fx := Layers.plane(doc,"effects")
	back.opacity = 0.92
	back.depth = 0.79
	fx.opacity = 0.82
	fx.depth = 0.48
	var sky: Script = load("res://scripts/depth/workbench_meridian_sky.gd")
	sky.draw(back.rectangles,fx.rectangles)
	return doc
