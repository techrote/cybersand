extends RefCounted

## Thirteen authored specimens. Camera/probe paths are neutral; no aircraft forces.
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")

static func catalogue() -> Array[Dictionary]:
	return [
		{"id": "calm_day", "title": "Calm day", "subtitle": "Clear air, slow drift, an uninterrupted horizon", "color": "65d5ce"},
		{"id": "gust_front", "title": "Gust front", "subtitle": "A finite moving front, with smooth arrival and retreat", "color": "e9cc80"},
		{"id": "thermal_field", "title": "Thermal field", "subtitle": "Rising columns beside sinking air; lift is a query", "color": "f2a47e"},
		{"id": "ridge_flow", "title": "Ridge & lee", "subtitle": "Windward lift, a leeward rotor and a valley channel", "color": "9ed0a0"},
		{"id": "cloud_bank", "title": "Cloud bank", "subtitle": "Moisture condenses, mixes, drifts and evaporates", "color": "bbd8ee"},
		{"id": "storm_cell", "title": "Storm cell", "subtitle": "Rotating flow, a cold downdraft and rain-like transport", "color": "bda5df"},
		{"id": "forest_fire", "title": "Forest-fire plume", "subtitle": "Heat, smoke and canopy turbulence share the wind", "color": "f19e77"},
		{"id": "dust_basin", "title": "Dust basin", "subtitle": "Ground disturbance lifts dust into a bounded eddy", "color": "d2b17c"},
		{"id": "vapour_trails", "title": "Vapour-trail sky", "subtitle": "A neutral moving source leaves a transported trail", "color": "9edcea"},
		{"id": "vortex_street", "title": "Vortex street", "subtitle": "Alternating vortices bend a tracer-smoke stream", "color": "9db7f1"},
		{"id": "thermal_streets", "title": "Thermal streets", "subtitle": "Repeated rising columns feed a cloud deck", "color": "dda69e"},
		{"id": "ash_cloud", "title": "Ash cloud", "subtitle": "Hot ash rises, spreads and settles", "color": "c7aaa3"},
		{"id": "alien_field", "title": "Alien atmosphere", "subtitle": "Counter-rotating flow, luminous vapour and clean heat", "color": "b9d78a"}]

static func make(id: String) -> Dictionary:
	var info: Dictionary = {}
	for entry: Dictionary in catalogue():
		if entry.id == id: info = entry.duplicate(true)
	if info.is_empty(): return {}
	var wind: Dictionary = Wind.default_config()
	wind.merge({"seed": 20261201, "prevailing": [18.0, 0.0], "shear": [6.0, 0.0], "turbulence": 5.0}, true)
	var cloud: Dictionary = {"seed": 20261201, "ambient_humidity": 0.28,
		"background_cloud": 0.015, "cloud_layer_y": 300.0, "cloud_layer_depth": 240.0,
		"background_drift_x": 18.0}
	var sources: Array[Dictionary] = []
	var primitives: Array[Dictionary] = []
	match id:
		"calm_day":
			wind.prevailing = [4.0, 0.0]; wind.shear = [0.0, 0.0]; wind.turbulence = 0.3
			cloud.background_drift_x = 4.0
		"gust_front":
			wind.prevailing = [22.0, 0.0]; wind.turbulence = 10.0
			sources.append(gust(0))
		"thermal_field":
			wind.prevailing = [8.0, 0.0]
			primitives.append(primitive("thermal", Vector2(850, 550), Vector2(160, 440), 95.0, "hot-ground"))
			primitives.append(primitive("downdraft", Vector2(1270, 480), Vector2(190, 360), 65.0, "cool-return"))
			cloud.ambient_humidity = 0.46
		"ridge_flow":
			wind.prevailing = [36.0, 0.0]
			primitives.append(primitive("ridge", Vector2(1100, 910), Vector2(420, 420), 52.0, "ridge"))
			primitives.append(primitive("valley", Vector2(1510, 735), Vector2(280, 160), 30.0, "channel"))
		"cloud_bank":
			wind.prevailing = [25.0, 0.0]; cloud.ambient_humidity = 0.25; cloud.background_cloud = 0.025
			cloud.cloud_layer_y = 420.0; cloud.cloud_layer_depth = 350.0
			# Local wet volumes form weather instead of condensing the whole residency rectangle.
			for i: int in 3:
				var position := Vector2(790 + i * 170, 495 - (i % 2) * 40)
				sources.append({"kind": "cloud", "position": position, "radius": 120.0, "amount": 1.0})
				sources.append({"kind": "humidity", "position": position, "radius": 145.0, "amount": 0.9, "heat": -1.0})
		"storm_cell":
			wind.prevailing = [30.0, 4.0]; wind.turbulence = 23.0
			primitives.append(primitive("vortex", Vector2(1040, 420), Vector2(330, 300), 125.0, "storm-rotation"))
			primitives.append(primitive("downdraft", Vector2(1230, 650), Vector2(150, 330), 100.0, "cold-core"))
			cloud.merge({"ambient_humidity": 0.26, "background_cloud": 0.035, "cloud_layer_y": 370.0,
				"cloud_layer_depth": 360.0, "rain_threshold": 0.35, "rain_rate": 0.8}, true)
			sources.append({"kind": "cloud", "position": Vector2(1020, 495), "radius": 200.0, "amount": 1.6})
			sources.append({"kind": "humidity", "position": Vector2(1040, 490), "radius": 190.0, "amount": 1.3, "heat": -2.0})
		"forest_fire":
			wind.prevailing = [16.0, 0.0]
			primitives.append(primitive("thermal", Vector2(970, 650), Vector2(200, 420), 75.0, "fire-lift"))
			primitives.append(primitive("canopy", Vector2(1190, 800), Vector2(370, 110), 56.0, "canopy"))
			for i: int in 5: sources.append(puff("fire-" + str(i), "smoke", Vector2(820 + i * 65, 827), 12.0, 3.0, 1.4))
		"dust_basin":
			wind.prevailing = [28.0, 0.0]
			primitives.append(primitive("vortex", Vector2(1130, 700), Vector2(300, 200), 65.0, "basin-eddy"))
			for i: int in 4: sources.append(puff("dust-" + str(i), "dust", Vector2(740 + i * 110, 835), 14.0, 0.65, 1.3))
		"vapour_trails":
			wind.prevailing = [12.0, 0.0]; cloud.ambient_humidity = 0.30
			cloud.evaporation_rate = 0.18; cloud.cloud_decay = 0.025
		"vortex_street":
			wind.prevailing = [24.0, 0.0]
			for i: int in 5:
				primitives.append(primitive("vortex", Vector2(670 + i * 175, 480 + (i % 2) * 160), Vector2(145, 145), 75.0 if i % 2 == 0 else -75.0, "eddy-" + str(i)))
			sources.append(puff("tracer", "smoke", Vector2(650, 540), 22.0, 0.0, 0.8))
		"thermal_streets":
			wind.prevailing = [20.0, 0.0]; cloud.ambient_humidity = 0.25
			cloud.background_cloud = 0.02; cloud.cloud_layer_y = 310.0
			for i: int in 4: primitives.append(primitive("thermal", Vector2(720 + i * 210, 600), Vector2(90, 430), 90.0, "street-" + str(i)))
		"ash_cloud":
			wind.prevailing = [25.0, 0.0]
			primitives.append(primitive("thermal", Vector2(870, 650), Vector2(180, 400), 65.0, "ash-lift"))
			sources.append(puff("ash-vent", "ash", Vector2(870, 810), 55.0, 2.7, 2.2))
		"alien_field":
			wind.prevailing = [6.0, 0.0]; wind.turbulence = 14.0
			primitives.append(primitive("vortex", Vector2(890, 460), Vector2(270, 270), 110.0, "alien-a"))
			primitives.append(primitive("vortex", Vector2(1250, 540), Vector2(230, 280), -120.0, "alien-b"))
			cloud.merge({"ambient_humidity": 0.30, "background_cloud": 0.035, "cloud_layer_y": 500.0, "cloud_layer_depth": 500.0}, true)
			sources.append(puff("clean-heat", "clean_exhaust", Vector2(1024, 800), 40.0, 3.5, 1.8))
	wind.primitives = primitives
	info.config = {"wind": wind, "clouds": cloud, "plumes": {"seed": 20261201, "capacity": 1024}}
	info.sources = sources
	return info

static func primitive(kind: String, center: Vector2, radius: Vector2, strength: float, id: String) -> Dictionary:
	return Wind.make_primitive(kind, center, radius, strength, id)

static func puff(id: String, kind: String, position: Vector2, rate: float, heat: float, amount: float) -> Dictionary:
	return {"id": id, "kind": kind, "position": position, "rate": rate,
		"heat": heat, "amount": amount, "radius": 9.0, "lifetime_ticks": 1800}

static func gust(tick: int) -> Dictionary:
	var source: Dictionary = primitive("gust", Vector2(620, 520), Vector2(460, 380), 92.0, "front-" + str(tick))
	source.propagation = [62.0, 0.0]
	source.lifetime_ticks = 360
	return source

static func seed(world: RefCounted, specimen: Dictionary) -> Array[Dictionary]:
	var receipts: Array[Dictionary] = []
	for source: Dictionary in specimen.sources: receipts.append(world.emit(source))
	return receipts

static func drive(world: RefCounted, id: String) -> Array[Dictionary]:
	var receipts: Array[Dictionary] = []
	var tick: int = world.tick
	if id == "gust_front" and tick > 0 and tick % 450 == 0: receipts.append(world.emit(gust(tick)))
	if tick % 3 != 0: return receipts
	if id == "vapour_trails":
		receipts.append(world.emit({"kind": "vapour", "position": trail_position(tick), "radius": 45.0, "amount": 0.17, "heat": -1.5}))
		if tick % 9 == 0:
			receipts.append(world.emit({"id": "trail-exhaust-" + str(tick), "kind": "clean_exhaust", "position": trail_position(tick), "radius": 5.0, "amount": 0.5, "heat": 1.2}))
	if id == "thermal_streets" and tick % 12 == 0:
		for i: int in 4:
			receipts.append(world.emit({"kind": "humidity", "position": Vector2(720 + i * 210, 700), "radius": 80.0, "amount": 0.22, "heat": 1.0}))
	if id == "forest_fire" and tick % 12 == 0 and tick < 1800:
		receipts.append(world.emit({"kind": "vapour", "position": Vector2(980, 770), "radius": 90.0, "amount": 0.035, "heat": 3.0}))
	if id == "alien_field" and tick % 9 == 0:
		receipts.append(world.emit({"kind": "mist", "position": Vector2(1050, 650), "radius": 80.0, "amount": 0.08, "heat": -1.0}))
	return receipts

static func trail_position(tick: int) -> Vector2:
	return Vector2(600.0 + fposmod(float(tick) * 100.0 / 30.0, 900.0), 390.0 + sin(float(tick) / 130.0) * 65.0)

static func terrain_height(id: String, x: float) -> float:
	if id == "ridge_flow":
		var q: float = maxf(0.0, 1.0 - pow((x - 1100.0) / 420.0, 2.0))
		return 910.0 - 0.55 * 420.0 * q * q
	if id == "dust_basin": return 865.0 - 80.0 * pow(clampf(absf(x - 1050.0) / 550.0, 0.0, 1.0), 2.0)
	return 870.0 + sin(x * 0.009) * 8.0 + sin(x * 0.025) * 4.0
