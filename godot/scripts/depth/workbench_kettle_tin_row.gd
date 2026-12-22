extends RefCounted
## Tin Row. The night shift's tram works, cut open: a lived-in gatehouse, one
## grand repair hall, a lift tower, and a warm brick cellar under the lot.
## The hall is built around Number Nine, a tram that used to be a kettle.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const Air = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const M = preload("res://scripts/workbench_kettle.gd")
const STREET := 558
const DARK := 27


static func furnish(kit: Kit) -> void:
	_beyond(kit)
	_hall_back(kit)
	_hall(kit)
	_number_nine(kit)
	_gatehouse(kit)
	_tower(kit)
	_cellar(kit)
	_solid(kit)
	_bedrock(kit)
	_terminus(kit)
	_recital(kit)


static func air() -> Array:
	return []


## Two barrels on the roof deck, waiting for something with rotors.
static func toys() -> Array:
	return [[610, 188], [636, 188]]


## Far: the next works along, in two flat hazy tones.
static func _beyond(kit: Kit) -> void:
	for s: Array in [[360, 1, 330, 250], [640, 0, 200, 330], [830, 4, 180, 210], [1060, 2, 150, 290], [120, 3, 220, 240]]:
		var b := kit.at("background", s[0], 640)
		Parts.silhouette(b, s[1], s[2], s[3], 140, 145)


## Middle: a second row of columns and a parallel crane, almost lost in haze.
static func _hall_back(kit: Kit) -> void:
	var b := kit.at("effects", 680, STREET)
	for x: int in [-250, -120, 150, 262]: Parts.mast(b, x, -300, 22, 300, "dark")
	Parts.girder(b, -330, -318, 700, 22, "dark", 36)
	Parts.clerestory(b, -300, -352, 640, 26, [146, 145])
	b.box(-330, -372, 700, 18, DARK)
	Parts.crane(b, -200, -262, 420, 250, 34, "dark")
	for i: int in 4:
		var x := -238 + i * 124
		b.box(x, -52, 104, 40, 50)
		b.box(x, -54, 104, 3, 117)
		for w: int in 5: b.box(x + 8 + w * 19, -44, 13, 14, [140, 2, 140, 140, 136][(i * 2 + w) % 5])
		for w: int in [16, 34, 72, 90]: b.disc(x + w, -7, 7, 7, DARK)
	b.box(-420, -3, 900, 30, 50)


static func _hall(kit: Kit) -> void:
	var b := kit.at("scripted", 680, STREET)
	# Roof: deep girder, glazed ribbon, lamps on drop rods.
	Parts.girder(b, -310, -352, 640, 30, "steel", 40)
	Parts.clerestory(b, -286, -314, 590, 28, [146, 145], "dark")
	Parts.girder(b, -310, -280, 640, 16, "steel", 40)
	for x: int in [-288, 270]:
		Parts.mast(b, x, -266, 30, 266, "steel")
		b.plate(x - 6, -12, 42, 12, [50, 117, 113])
		b.line(Vector2(x + (30 if x < 0 else 0), -210), Vector2(x + (88 if x < 0 else -58), -264), 6, 117)
	for i: int in 5:
		var x := -214 + i * 104
		b.box(x + 10, -264, 1, 12, DARK)
		Parts.strip(b, x, -252, 26, 60)
	# Crane, and the tram body it is carrying.
	var hook := Parts.crane(b, -270, -226, 548, 292, 18)
	b.box(hook.x - 60, hook.y + 2, 122, 4, 2)
	for x: int in [-58, 58]: b.box(hook.x + x, hook.y + 6, 2, 9, DARK)
	b.line(Vector2(hook.x, hook.y - 2), Vector2(hook.x - 58, hook.y + 3), 2, DARK)
	b.line(Vector2(hook.x, hook.y - 2), Vector2(hook.x + 58, hook.y + 3), 2, DARK)
	_shell(b.moved(hook.x - 66, hook.y + 15))
	Parts.banner(b, 196, -196, 46, 92, "orange")
	# Rail track, bay markings, a tidy amount of clutter.
	b.box(-300, -4, 620, 4, 117)
	b.box(-300, -4, 620, 1, 113)
	Parts.stores(b, -236, -4, 62, 11)
	Parts.stores(b, 206, -4, 58, 7, ["white", "orange"])
	Parts.rail(b, -246, -4, 84)


## The body lifted off its bogies.
static func _shell(b: Kit.Brush) -> void:
	b.arc(66, 9, 68, 10, 0, 50, -1.0, 0.0)
	b.arc(62, 8, 58, 8, 2, 138, -1.0, -0.2)
	b.box(0, 8, 132, 32, 27)
	b.box(1, 9, 130, 30, 63)
	b.box(1, 9, 130, 2, 145)
	b.box(1, 28, 130, 2, 2)
	b.box(1, 35, 130, 4, 50)
	for i: int in 6:
		b.box(8 + i * 20, 13, 15, 13, DARK)
		b.box(9 + i * 20, 14, 13, 11, 140)
		b.box(9 + i * 20, 14, 4, 3, 145)


static func _person(b: Kit.Brush, x: int, foot: int, coat := 53, arm := 0) -> void:
	b.box(x, foot - 5, 2, 5, DARK)
	b.box(x + 3, foot - 5, 2, 5, DARK)
	b.box(x, foot - 11, 5, 6, coat)
	b.box(x + 1, foot - 14, 3, 3, 87)
	b.box(x, foot - 16, 5, 2, 2)
	if arm: b.box(x + (5 if arm > 0 else -3), foot - 11, 3, 2, coat)


static func _wheel(b: Kit.Brush, x: int, y: int, r: int) -> void:
	b.disc(x, y, r, r, DARK)
	b.disc(x, y, r - 2, r - 2, 117)
	b.disc(x, y, r - 5, r - 5, DARK)
	for i: int in 4:
		var a := i * PI / 4.0 + 0.2
		var d := Vector2(cos(a), sin(a)) * (r - 4)
		b.line(Vector2(x, y) - d, Vector2(x, y) + d, 3, 48)
	b.disc(x, y, 5, 5, 51)
	b.arc(x, y, r - 1, r - 1, 2, 113, -1.0, -0.5)


## Number Nine: 372 long, half stripped, up on four jacks.
static func _number_nine(kit: Kit) -> void:
	var b := kit.at("scripted", 660, STREET)
	var brass := [136, 2, 139]
	for x: int in [-128, -30, 68, 146]:
		b.poly([Vector2(x - 16, -4), Vector2(x + 16, -4), Vector2(x + 9, -28), Vector2(x - 9, -28)], 147)
		b.box(x - 20, -7, 40, 4, 76)
		b.box(x - 12, -32, 24, 5, 2)
		b.box(x - 12, -32, 24, 1, 139)
		b.box(x - 4, -27, 8, 21, 136)
		b.box(x - 3, -27, 2, 21, 2)
	# Frame and wheels hang clear of the rail.
	b.box(-186, -46, 372, 13, DARK)
	b.box(-184, -45, 368, 3, 117)
	b.box(-184, -42, 368, 6, 50)
	for x: int in [-88, -34, 20]: _wheel(b, x, -34, 23)
	b.box(-92, -37, 118, 5, 51)
	b.box(-92, -37, 118, 1, 113)
	for x: int in [-150, 100, 140]: _wheel(b, x, -27, 15)
	# Boiler: banded copper with three hoops.
	for i: int in 58:
		var u := (i + 0.5) / 58.0
		var ink: int = [89, 53, 104, 125, 104, 53, 53, 48, 89, 85, 84][mini(10, int(u * 11.0))]
		b.box(-160, -104 + i, 226, 1, ink)
	b.box(-161, -105, 228, 1, DARK)
	for x: int in [-128, -66, -4, 52]:
		b.box(x, -106, 6, 61, 136)
		b.box(x, -106, 6, 22, 2)
		b.box(x + 1, -98, 2, 6, 139)
	# Smokebox and lamp.
	b.arc(-160, -75, 26, 31, 0, DARK)
	b.arc(-160, -75, 24, 29, 0, 50)
	b.arc(-164, -80, 16, 18, 3, 117, -1.0, 0.1)
	b.ball(-172, -76, 9, [136, 2, 139])
	b.box(-196, -86, 10, 14, DARK)
	b.box(-197, -84, 6, 10, M.AMBER)
	b.poly([Vector2(-196, -44), Vector2(-178, -44), Vector2(-178, -26), Vector2(-214, -8), Vector2(-214, -14)], 48)
	# Chimney, dome, valves: the kettle it once was.
	b.poly([Vector2(-150, -104), Vector2(-126, -104), Vector2(-120, -142), Vector2(-156, -142)], DARK)
	b.poly([Vector2(-147, -105), Vector2(-134, -105), Vector2(-136, -140), Vector2(-152, -140)], 50)
	b.box(-159, -146, 42, 5, 2)
	b.arc(-50, -104, 25, 24, 0, 84, -1.0, 0.0)
	b.arc(-50, -104, 23, 22, 0, 136, -1.0, 0.0)
	b.arc(-52, -104, 19, 20, 0, 2, -1.0, 0.0)
	b.arc(-56, -108, 9, 12, 0, 139, -1.0, -0.1)
	b.box(-53, -133, 6, 7, 136)
	b.ball(-50, -135, 4, brass)
	for x: int in [18, 30]:
		b.box(x, -114, 4, 10, 136)
		b.box(x - 1, -116, 6, 3, 2)
	# Cutaway: tubes, brick and a sleepy fire.
	b.box(66, -108, 44, 66, DARK)
	for i: int in 8: b.pipe(68, -100 + i * 6, 40, 4, [89, 53, 125])
	b.box(70, -56, 36, 12, 135)
	b.box(76, -53, 22, 6, M.AMBER)
	b.light(88, -50, 60, 44, Kit.WARM, 3)
	# Cab.
	b.box(110, -136, 74, 92, DARK)
	b.box(111, -135, 72, 90, 63)
	b.box(111, -135, 72, 3, 145)
	b.box(111, -70, 72, 2, 2)
	b.box(111, -52, 72, 6, 50)
	for x: int in [119, 151]:
		b.box(x, -124, 25, 30, DARK)
		b.box(x + 1, -123, 23, 28, 2)
		b.box(x + 1, -123, 23, 8, 125)
		b.box(x + 12, -123, 1, 28, 84)
	_person(b, 157, -95, 63)
	b.box(152, -96, 23, 4, 84)
	b.arc(147, -136, 48, 13, 0, DARK, -1.0, 0.0)
	b.arc(145, -136, 45, 11, 0, 50, -1.0, 0.0)
	b.arc(136, -137, 36, 9, 2, 138, -1.0, -0.2)
	# Scaffold and crew.
	for x: int in [58, 114]: b.box(x, -122, 2, 118, 147)
	for y: int in [-112, -46]: b.box(54, y + 2, 66, 3, 2)
	Parts.ladder(b, 122, -44, 40)
	_person(b, 72, -110, 53, 1)
	_person(b, 92, -110, 146)
	_person(b, -182, -4, 53, 1)
	_person(b, 178, -4, 54, -1)
	b.box(-170, -17, 5, 4, 113)


## Gatehouse: three floors open to the street, stairs outside.
static func _gatehouse(kit: Kit) -> void:
	var b := kit.at("scripted", 210, STREET)
	Parts.mass(b, -170, -420, 286, 420, "concrete", 3)
	# Upper block steps out over the hall.
	Parts.mass(b, -170, -470, 236, 120, "concrete", 9)
	b.poly([Vector2(66, -350), Vector2(66, -380), Vector2(116, -330), Vector2(116, -290)], 50)
	Parts.mass(b, -120, -500, 84, 34, "dark", 4)
	Parts.antenna(b, -150, -470, 66)
	Parts.antenna(b, -138, -470, 44)
	Parts.rail(b, -30, -470, 94)
	# Clock without numerals. The kettle hour is marked in red.
	b.disc(-40, -406, 37, 37, DARK)
	b.disc(-40, -406, 34, 34, 2)
	b.disc(-40, -406, 30, 30, 125)
	for i: int in 12:
		var a := i * PI / 6.0
		b.box(-41 + int(cos(a) * 25), -407 + int(sin(a) * 25), 3, 3, 182 if i == 10 else 50)
	b.line(Vector2(-40, -406), Vector2(-24, -421), 3, DARK)
	b.line(Vector2(-40, -406), Vector2(-40, -384), 2, DARK)
	b.disc(-40, -406, 3, 3, 182)
	for i: int in 5: b.poly([Vector2(16 + i * 9, -362), Vector2(21 + i * 9, -362), Vector2(29 + i * 9, -376), Vector2(24 + i * 9, -376)], 53)
	# Rooms, top to bottom: bunks, dispatch, stores.
	for f: Array in [[-292, "bunk", 5, true], [-206, "office", 1, false], [-120, "stores", 14, false]]:
		Parts.room(b, -160, f[0], 262, 74, f[1], f[2], f[3])
		Parts.slab(b, -170, f[0] + 74, 330, "concrete", 11)
	Parts.room(b, -160, -34, 262, 34, "bare", 2)
	Parts.stores(b, -150, 0, 240, 23)
	_person(b, -70, -218 + 86, 146, 1)
	_person(b, 58, -46, 53)
	_person(b, 20, -132, 54, -1)
	# Outside stair, folding down through every landing.
	for i: int in 3:
		var y: int = [-218, -132, -46][i]
		Parts.slab(b, 112, y, 80, "concrete", 8)
		Parts.rail(b, 150, y, 42)
	Parts.stair(b, 188, -218, 128, -132)
	Parts.stair(b, 128, -132, 188, -46)
	Parts.stair(b, 188, -46, 142, 0)
	Parts.pipe_run(b, [Vector2(116, -300), Vector2(116, 0)], 9, "orange")
	Parts.pipe_run(b, [Vector2(-176, -330), Vector2(-176, 0)], 12, "orange")


## Lift tower at the east end: a chain of lights and somewhere to look up to.
static func _tower(kit: Kit) -> void:
	var b := kit.at("scripted", 1030, STREET)
	Parts.mass(b, -62, -430, 124, 430, "concrete", 21)
	Parts.mass(b, -78, -448, 156, 40, "concrete", 22)
	Parts.mass(b, -30, -486, 70, 40, "dark", 23)
	Parts.rail(b, -76, -448, 44)
	b.box(-22, -400, 44, 400, DARK)
	for x: int in [-20, 14]: Parts.mast(b, x, -400, 7, 400, "yellow", 14)
	for i: int in 9: b.box(-2, -384 + i * 44, 5, 18, M.CYAN)
	b.light(0, -200, 30, 200, Kit.COOL, 1)
	b.plate(-14, -190, 30, 40, [136, 2, 139])
	b.box(-9, -184, 20, 22, 145)
	_person(b, -3, -163, 53)
	Parts.banner(b, 32, -350, 22, 70, "orange")
	for y: int in [-300, -150]:
		Parts.slab(b, -78, y, 60, "concrete", 8)
		Parts.rail(b, -78, y, 44)


## Cellar: one long corridor of trades below the road, warm end to cool end.
static func _cellar(kit: Kit) -> void:
	var fits := [["plant", true, 1], ["stores", false, 31], ["office", false, 4], ["bunk", true, 8], ["plant", true, 5], ["stores", false, 40]]
	for i: int in fits.size():
		var b := kit.at("scripted", 163 + i * 180, 700)
		Parts.room(b, -96, -118, 192, 118, "bare" if fits[i][0] != "plant" else "plant", fits[i][2], fits[i][1], "wall", 0 if fits[i][0] == "plant" else 60)
		if fits[i][0] != "plant":
			b.box(-96, -58, 192, 5, 50)
			b.box(-96, -58, 192, 1, 138)
			for lx: int in [-59, 37]: Parts.strip(b, lx, -50, 22, 48, fits[i][1])
			match fits[i][0]:
				"stores":
					Parts.stores(b, -84, 0, 168, fits[i][2])
					Parts.stores(b, -80, -58, 120, fits[i][2] + 1, ["white", "yellow"])
					Parts.ladder(b, 60, -58, 58)
				"office":
					Parts.screen(b, -60, -104, 118, 34, 1)
					Parts.stores(b, -84, 0, 60, 3)
					Parts.door(b, 40, 0, 2, 34, 36)
					_person(b, -10, -58, 146)
				_:
					for k: int in 3:
						b.box(-80 + k * 54, -10, 44, 4, 51)
						b.box(-80 + k * 54, -16, 44, 6, [182, 54, 2][k])
						b.box(-80 + k * 54, -18, 10, 5, 107)
					Parts.stores(b, -84, -58, 160, 71, ["wood", "red"])
		b.box(-100, -120, 8, 122, DARK)


## What the wheels and rotors actually touch.
static func _solid(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	# Roof deck: the second street, for anything that flies.
	Parts.girder(p, 392, 200, 570, 16, "play_steel", 38)
	p.box(392, 197, 570, 3, M.ROAD)
	Parts.rail(p, 392, 197, 70, "play_yellow", 9)
	Parts.rail(p, 892, 197, 70, "play_yellow", 9)
	# Bank and bedrock.
	Parts.mass(p, 10, 300, 50, 262, "play_concrete", 2)
	Parts.slab(p, 60, 700, 1000, "play_concrete", 8)


## The same beds of rock the Cut slices open next door, before anyone dug.
static func _bedrock(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	var random := Parts.rng(31)
	p.box(10, 709, 1050, 303, 50)
	for bed: Array in [[736, 30, 100], [778, 8, 117], [822, 5, 85], [846, 38, 100], [904, 10, 117], [918, 3, 31], [952, 44, 100]]:
		var x := 1060
		var drift := 0
		while x > 10:
			var w := mini(random.randi_range(18, 46), x - 10)
			x -= w
			p.box(x, bed[0] + drift + int(sin((x + w) * 0.006) * 14.0), w, bed[1] + random.randi_range(-2, 2), bed[2])
			drift = clampi(drift + random.randi_range(-3, 3), -12, 12)
	# A riser from the cellar down to the forgotten line.
	Parts.pipe_run(p, [Vector2(236, 709), Vector2(236, 860), Vector2(306, 860)], 7, "play_copper")
	for spot: Array in [[96, 800, 9], [140, 884, 6], [790, 760, 7], [1000, 906, 9], [900, 780, 5], [70, 960, 7], [610, 980, 6]]:
		p.disc(spot[0], spot[1], spot[2] * 3 / 2, spot[2], 31)
		p.disc(spot[0] + 1, spot[1] + 2, spot[2] * 3 / 2 - 2, spot[2] - 2, 117)


## A rounded hole in the rock with a masonry lip and a floor to stand on.
static func _vault(p: Kit.Brush, half: int, tall: int) -> void:
	for y: int in range(0, tall + 8, 4):
		var wide := int((half + 8) * (1.0 if y > 34 else sqrt(1.0 - pow((34 - y) / 40.0, 2.0))))
		p.box(-wide, y - tall - 8, wide * 2, 4, 57)
	for y: int in range(0, tall, 4):
		var wide := int(half * (1.0 if y > 30 else sqrt(1.0 - pow((30 - y) / 36.0, 2.0))))
		p.box(-wide, y - tall, wide * 2, 4, 0)
	p.box(-half - 8, 0, half * 2 + 16, 3, 113)
	p.box(-half - 8, 3, half * 2 + 16, 7, 51)
	p.box(-half - 8, 10, half * 2 + 16, 4, 117)


## Terminus. This tram took a wrong turn years ago. Nobody on board minded.
static func _terminus(kit: Kit) -> void:
	_vault(kit.at("play", 520, 900), 214, 92)
	var b := kit.at("scripted", 520, 900)
	b.box(-236, -112, 472, 124, 84)
	b.box(-236, -112, 472, 40, 26)
	b.box(-236, -72, 472, 3, 48)
	b.box(-236, -30, 472, 30, 26)
	b.box(-236, -31, 472, 1, 85)
	for x: int in range(-190, 200, 76):
		b.box(x - 5, -104, 10, 104, 26)
		b.box(x - 5, -104, 2, 104, 85)
	# The tram: cream over red, lit from inside, one door left open.
	var t := b.moved(-196, -8)
	for w: int in [26, 48, 150, 172]: _wheel(t, w, 0, 9)
	t.box(4, -8, 192, 5, DARK)
	t.box(0, -54, 200, 46, DARK)
	t.box(2, -52, 196, 24, 23)
	t.box(2, -28, 196, 19, 48)
	t.box(2, -28, 196, 2, 2)
	t.box(2, -12, 196, 3, 85)
	t.box(6, -60, 188, 6, DARK)
	t.box(8, -59, 184, 3, 182)
	t.box(24, -65, 152, 5, 50)
	t.box(24, -65, 152, 1, 138)
	for i: int in 8:
		if i == 5: continue
		t.box(8 + i * 24, -48, 18, 17, DARK)
		t.box(9 + i * 24, -47, 16, 15, 147)
		t.box(9 + i * 24, -47, 16, 4, 139)
	for w: Array in [[0, 182, 1], [2, 146, 0], [3, 54, 1], [6, 182, 0]]: # still in their seats
		t.box(14 + w[0] * 24, -39, 6, 7, w[1])
		t.box(15 + w[0] * 24, -44, 4, 5, 87)
		t.box(14 + w[0] * 24, -46, 6, 2, DARK if w[2] else 2)
	t.box(126, -50, 20, 42, DARK)
	t.box(128, -48, 16, 40, 189)
	t.box(128, -48, 16, 5, 139)
	_person(t, 133, -9, 146)
	t.box(196, -26, 6, 8, 2)
	t.box(198, -24, 5, 4, 79)
	# The platform became a ballroom.
	for i: int in 9:
		var x := 14 + i * 22
		b.box(x, -70 + int(absf(i - 4.0) * -1.5), 2, 4, [2, 182, 145][i % 3])
		b.box(x - 1, -67 + int(absf(i - 4.0) * -1.5), 4, 3, [79, 194, 77][i % 3] if i % 4 == 0 else [139, 194, 121][i % 3])
	b.line(Vector2(8, -78), Vector2(100, -72), 1, DARK)
	b.line(Vector2(100, -72), Vector2(200, -78), 1, DARK)
	b.box(10, -4, 196, 4, 53)
	b.box(10, -4, 196, 1, 104)
	for pair: Array in [[48, 182, 146], [92, 54, 2], [138, 23, 48]]:
		_person(b, pair[0], -4, pair[1], 1)
		_person(b, pair[0] + 9, -4, pair[2], -1)
	# Gramophone on a crate, with a rather serious robot winding it.
	Parts.crate(b, 168, -4, 22, 14, "wood")
	b.box(172, -23, 14, 5, 84)
	b.poly([Vector2(180, -24), Vector2(198, -46), Vector2(206, -30)], 2)
	b.poly([Vector2(184, -28), Vector2(199, -42), Vector2(203, -32)], 139)
	b.box(154, -20, 9, 11, 51)
	b.box(155, -28, 7, 7, 113)
	b.box(156, -26, 5, 2, 154)
	b.box(155, -9, 2, 5, DARK)
	b.box(160, -9, 2, 5, DARK)
	b.box(163, -17, 7, 2, 117)


## A private recital. The worm takes requests.
static func _recital(kit: Kit) -> void:
	_vault(kit.at("play", 860, 980), 74, 58)
	var b := kit.at("scripted", 860, 980)
	b.box(-90, -76, 180, 88, 20)
	b.box(-90, -76, 180, 26, 26)
	Parts.strip(b, -44, -54, 24, 48, true)
	b.box(-46, -30, 40, 30, DARK) # piano
	b.box(-45, -29, 38, 11, 84)
	b.box(-45, -29, 38, 2, 91)
	b.box(-49, -18, 46, 4, 107)
	for i: int in 9: b.box(-47 + i * 5, -18, 2, 2, DARK)
	b.box(-45, -13, 38, 12, 84)
	b.box(-32, -36, 12, 7, 107)
	b.line(Vector2(38, -2), Vector2(14, -3), 8, 182)
	b.line(Vector2(14, -3), Vector2(10, -18), 8, 182)
	b.line(Vector2(10, -20), Vector2(0, -26), 8, 194)
	b.line(Vector2(36, -4), Vector2(16, -5), 2, 194)
	b.box(-3, -31, 7, 3, DARK)
	b.box(1, -29, 2, 2, DARK)
	b.poly([Vector2(6, -14), Vector2(12, -11), Vector2(18, -15), Vector2(18, -8), Vector2(12, -10), Vector2(6, -7)], DARK)
	for n: Array in [[-2, -44], [10, -50], [24, -42]]:
		b.box(n[0], n[1], 3, 2, 2)
		b.box(n[0] + 2, n[1] - 6, 1, 6, 2)
	for i: int in 3: # the audience
		b.disc(48 + i * 10, -3, 4, 3, [117, 53, 51][i])
		b.box(46 + i * 10, -7, 2, 2, 23)
