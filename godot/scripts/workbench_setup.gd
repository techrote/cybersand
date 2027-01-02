extends RefCounted

const CanvasLimits = preload("res://scripts/workbench_canvas_limits.gd")
const Deckwalker = preload("res://scripts/deckwalker_start.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")

# A starting construction recipe. Native runtime state and command leases are never serialized.
const Fleet = preload("res://scripts/gcr_review_fleet.gd")
const FileTransaction = preload("res://scripts/workbench_file_transaction.gd")
const ActorCatalog = preload("res://scripts/workbench_actor_catalog.gd")
const SandboxCapacity = preload("res://scripts/workbench_sandbox_capacity.gd")
const AmbientAuthoring = preload("res://scripts/ambient/ambient_authoring.gd")
const Pixelboats = preload("res://scripts/pixelboats_config.gd")
const BoatProfile = preload("res://scripts/pixelboat_profile.gd")
const FlotationDamping = preload("res://scripts/pixelboat_flotation_damping.gd")
const BARREL := "reference_barrel"
const RESPONSES := ["LA-SELECTIVE", "LA", "LA-EVENT-OFF", "RFT"]
# The first nine are the powders a 4 x 24 source may emit; later entries are
# paint-only (liquids, reactive and thermal materials) and stay appended.
const MATERIALS := [2,14,29,13,19,23,25,26,27,3,58,0,8,16,12,7,9,28]
const MATERIAL_NAMES := ["Sand","Dust","Rust","Stone","Seed","Salt","Sodium","Gunpowder","Coal","Water","Hard wall","Erase",
	"Lava","Oil","Acid","Wood","Ice","Metal"]
# Workbench-only construction budget; other MicroScenario starts still
# enforce 4096. Ordinary/generated JSON manifests retain the 1 MiB budget;
# GEN-008 standalone baselines use a separately bounded raw material payload.
const MAX_RUNS := 32768
const MAX_STAMPS := 32768
const MAX_CANVAS_SIDE := 8192
const MAX_CANVAS_CELLS := 8192 * 1024
const DIRECTORY := "user://workbench"
const BYTE_LIMIT := 1024 * 1024
const DEFAULT_OPTIONS := {"budget":20.0,"mass_multiplier":1.0,"inertia_multiplier":1.0,
	"thrust_multiplier":1.0,"torque_multiplier":1.0,"boost_multiplier":2.0}
# Optional authored Play rectangle [x,y,width,height]. Never stores pilot progress.
const FINISH_REGION := "finish_region"
# Only the ordered recipe is authored. Progress, possession and pending
# actions are always local to a live play session.
const ROUTE_EVENTS := "route_events"
const MAX_ROUTE_EVENTS := 16
const ROUTE_ACTIONS := ["mark","pause","pilot","release","together","board","carry","tow","lift","survey","checkpoint","operate","process","produce","supply","service"]
const ROUTE_KEYS := ["label","actor","region","action","target"]
# Survey goals travel with the start. Live samples and pass/fail do not.
const SURVEYS := "surveys"
# Optional: the GEN Places recipe this canvas was made from, so the land can be continued. The cells are the start, not this.
const GEN_PLACES := "gen_places"
const MAX_SURVEYS := 16
const MAX_SURVEY_SIDE := 2048 # PAINT's native capture rectangle limit.
const MAX_SURVEY_CELLS := 65536
const MAX_GATE_CELLS := 4096
const SURVEY_KEYS := ["label","hint","region","material","change","gate","ink"]
# Reject control/format characters, line separators and padded labels.
static var _invalid_route_text := RegEx.create_from_string("[\\p{C}\\p{Zl}\\p{Zp}]|\\A\\p{Zs}|\\p{Zs}\\z")
const ROOT_KEYS := ["version","extent","actors","next_id","selected","edits","response","liquid_policy",
	"normalize","rule_radius","source","material","brush","fire"]

# Refuse to author an un-reopenable start against an older installed DLL/SO.
# The bridge object reports only immutable constructor capability, not a World.
static func native_rectangle_budget() -> int:
	if not ClassDB.class_exists(&"CyberDemoBridge"): return 4096
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	if bridge == null or not bridge.has_method(&"workbench_start_rectangle_capacity"):
		return 4096
	return clampi(int(bridge.call(&"workbench_start_rectangle_capacity")),4096,MAX_RUNS)


static func fresh(policy: PackedInt32Array, extent := Vector2i(2048,2048)) -> Dictionary:
	return {"version":2,"extent":[extent.x,extent.y],"actors":[],"next_id":1,"selected":0,"edits":[],
		"response":"LA-SELECTIVE","liquid_policy":Array(policy),"normalize":false,"rule_radius":2,
		"source":[],"material":2,"brush":8,"fire":false}

const DEFAULT_LABEL := "my-canvas"
const BENCH_LABEL := "bench-canvas"
const WATER := 3
const SAND := 2
const WALL := 58
const STONE := 13
const LAVA := 8
const OIL := 16
const ACID := 12
const WOOD := 7
const ICE := 9
const METAL := 28
const SALT := 23
const SODIUM := 25
const GUNPOWDER := 26
const COAL := 27
const STRESS_LABEL := "stress-canvas"
const BUILTIN_LABELS := [DEFAULT_LABEL,BENCH_LABEL,STRESS_LABEL]
# Actor workshop is an additive ordinary authored start. Keep the historical
# terrain-fixture BUILTIN_LABELS inputs stable.
const MIXED_ACTOR_LABEL := "mixed-actor-workshop"
const ACTOR_LABELS := [MIXED_ACTOR_LABEL]
# IN-TOOLS #361 integrated leak / drain / nozzle apparatus. Kept apart from
# BUILTIN_LABELS so terrain-only fixture exporters keep their exact inputs.
const LIQUID_LAB_LABEL := "liquid-lab"
const RESERVOIR_LAB_LABEL := "reservoir-lab"
const EQUIPMENT_LABELS := [LIQUID_LAB_LABEL,RESERVOIR_LAB_LABEL]
const Equipment = preload("res://scripts/workbench_liquid_equipment.gd")
# Optional root key. Absent = no equipment; a setup without it keeps exactly
# the Setup-v2 bytes and older builds refuse (never silently drop) one with it.
const EQUIPMENT_KEY := "equipment"
# Optional root key: the look catalogue a start was painted with. Present only when some cell
# carries a look, so a plain start keeps its exact bytes and older builds refuse a dressed one
# instead of dropping the author's choice.
const LOOKS_KEY := "material_looks"

static func stamp_looks(setup: Dictionary, dressed_plane: bool = false) -> void:
	setup.erase(LOOKS_KEY)
	if dressed_plane or setup.edits.any(func(stamp: Array) -> bool: return CyberMaterialFinish.finish_of(int(stamp[-1])) != 0):
		setup[LOOKS_KEY] = CyberMaterialFinish.VERSION
const SMOKE := 4
const FIRE := 6
const PLANT := 11
const DUST := 14
const MITE := 15
const ROCKET := 17
const FUNGUS := 18
const SEED := 19
const SLUSH := 21
const STEAM := 22
const BRINE := 24
const RUST := 29
const CEMENT := 30
const TOXIC_SLUDGE := 32
const MERCURY := 33
const SPARK := 34
const GLASS := 35
const MOLTEN_GLASS := 36
const OAK_TIMBER := 46
const THATCH := 47
const PINE_PLANKS := 81
const CARDBOARD := 93
const MARBLE := 98
const CHALK := 99
const BASALT := 100
const OBSIDIAN := 101
const ADOBE := 102
const RAW_CLAY := 103
const PACKED_SNOW := 105
const ROCK_SALT := 106
const GYPSUM := 107
const QUICKLIME := 108
const RAMMED_EARTH := 109
const SANDBAG := 110
const ZINC := 113
const MAGNESIUM := 115
const THERMITE := 116
const BARE_IRON := 117
const GLASS_BLOCK := 120
const FROSTED_GLASS := 121
const QUARTZ := 122
const URANIUM_GLASS := 123
const SUGAR_GLASS := 124
const WAX := 125
const SULFUR := 126
const PHOSPHOR := 127
const POLYMER := 128
# Starting paint may also use these staged materials (built-in stress canvas);
# the brush palette and powder sources stay limited to MATERIALS.
const STAGED_MATERIALS := [SMOKE,FIRE,PLANT,MITE,ROCKET,FUNGUS,SLUSH,STEAM,BRINE,CEMENT,TOXIC_SLUDGE,
	MERCURY,SPARK,GLASS,MOLTEN_GLASS,OAK_TIMBER,THATCH,PINE_PLANKS,CARDBOARD,MARBLE,CHALK,BASALT,OBSIDIAN,
	ADOBE,RAW_CLAY,PACKED_SNOW,ROCK_SALT,GYPSUM,QUICKLIME,RAMMED_EARTH,SANDBAG,ZINC,MAGNESIUM,THERMITE,
	BARE_IRON,GLASS_BLOCK,FROSTED_GLASS,QUARTZ,URANIUM_GLASS,SUGAR_GLASS,WAX,SULFUR,PHOSPHOR,POLYMER]

static func _box(edits: Array, from: Vector2i, to: Vector2i, material: int) -> void:
	edits.append([from.x,from.y,to.x-from.x,to.y-from.y,material])

static func _fill(edits: Array, from: Vector2i, to: Vector2i, radius: int, material: int) -> void:
	# Disc centres stay inset by the radius, so a fill never paints outside its box.
	for x: int in range(from.x+radius,to.x-radius+1,radius):
		for y: int in range(from.y+radius,to.y-radius+1,radius):
			edits.append([x,y,radius,material])

static func _wall(edits: Array, from: Vector2i, to: Vector2i, radius: int = 4) -> void:
	var length := maxi(absi(to.x-from.x),absi(to.y-from.y))
	for step: int in range(0,length+1,radius):
		var at := Vector2(from).lerp(Vector2(to),float(step)/float(maxi(length,1)))
		edits.append([int(at.x),int(at.y),radius,WALL])

# Built-in "my-canvas" water evaluation start (used only while no user file of
# that name exists). One 480 × 270 view at the default camera holds, left to
# right: a free-standing dam-break column (wall of water / face release), a sand
# bank in its path (LA-Selective × Water), a pool under two staggered barrels
# (Rapier impact splash) and an unequal U-tube (pressure equalization; equal
# final levels are the vented/shared-pressure control). The Water family and
# the experimental spray controls stay whatever the panels select.
static func water_evaluation(policy: PackedInt32Array) -> Dictionary:
	var data := fresh(policy,Vector2i(512,512))
	var edits: Array = data.edits
	_fill(edits,Vector2i(8,112),Vector2i(84,258),8,WATER)        # dam-break column
	_fill(edits,Vector2i(150,214),Vector2i(328,258),8,WATER)     # barrel pool
	_fill(edits,Vector2i(338,120),Vector2i(398,258),6,WATER)     # U-tube high limb
	_fill(edits,Vector2i(398,228),Vector2i(472,258),6,WATER)     # U-tube low limb and bend
	for x: int in range(92,140,4):                               # sand ramp rising to the weir
		_fill(edits,Vector2i(x,258-(x-86)*3/5),Vector2i(x+6,258),3,SAND)
	_wall(edits,Vector2i(0,264),Vector2i(511,264))               # floor
	_wall(edits,Vector2i(3,24),Vector2i(3,264))                  # left boundary
	_wall(edits,Vector2i(477,24),Vector2i(477,264))              # right boundary
	_wall(edits,Vector2i(146,200),Vector2i(146,264),3)           # pool weir (dam surge spills over)
	_wall(edits,Vector2i(333,108),Vector2i(333,264))             # pool / U-tube wall
	_wall(edits,Vector2i(404,112),Vector2i(404,240),3)           # U-tube divider, open below
	data.actors = [instance(BARREL,1,Vector2(206,36)),instance(BARREL,2,Vector2(270,124))]
	data.next_id = 3
	data.material = WATER
	return data

# Built-in "bench-canvas" whole-engine benchmark start (used only while no user
# file of that name exists). 1024 x 512 with eight barrels over four reacting
# zones, left to right: a Water dam column against a sand dune under a falling
# sand curtain; a lava basin fed by a Water shelf and hanging ice; an oil-on-
# Water tank under a wood deck with gunpowder, coal and a lava drip; an acid
# bath taking falling metal beside a brine pool with salt and sodium. Powder,
# liquid, thermal, combustion, chemistry and body coupling all run at once.
static func engine_benchmark(policy: PackedInt32Array) -> Dictionary:
	var data := fresh(policy,Vector2i(1024,512))
	var edits: Array = data.edits
	# A: dam and dune.
	_fill(edits,Vector2i(8,296),Vector2i(92,500),12,WATER)
	for x: int in range(98,246,6):
		_fill(edits,Vector2i(x,500-(x-92)*6/10),Vector2i(x+8,500),4,SAND)
	_fill(edits,Vector2i(132,150),Vector2i(232,214),8,SAND)
	# B: lava basin, Water shelf and hanging ice.
	_fill(edits,Vector2i(268,436),Vector2i(494,500),10,LAVA)
	_fill(edits,Vector2i(272,236),Vector2i(398,296),10,WATER)
	_fill(edits,Vector2i(420,360),Vector2i(472,412),8,ICE)
	# C: oil on Water, wood deck, gunpowder, coal and a lava drip.
	_fill(edits,Vector2i(518,462),Vector2i(754,500),8,WATER)
	_fill(edits,Vector2i(518,418),Vector2i(754,462),8,OIL)
	_fill(edits,Vector2i(690,340),Vector2i(742,366),6,GUNPOWDER)
	_fill(edits,Vector2i(530,342),Vector2i(586,366),6,COAL)
	_fill(edits,Vector2i(616,292),Vector2i(660,332),8,LAVA)
	# D: acid bath with falling metal; brine pool with salt and sodium.
	_fill(edits,Vector2i(778,448),Vector2i(890,500),8,ACID)
	_fill(edits,Vector2i(800,380),Vector2i(864,428),8,METAL)
	_fill(edits,Vector2i(902,440),Vector2i(1010,500),8,WATER)
	_fill(edits,Vector2i(916,356),Vector2i(964,404),8,SALT)
	_fill(edits,Vector2i(978,376),Vector2i(1002,400),4,SODIUM)
	# Structure, painted last.
	_wall(edits,Vector2i(0,506),Vector2i(1023,506))
	_wall(edits,Vector2i(3,24),Vector2i(3,506))
	_wall(edits,Vector2i(1020,24),Vector2i(1020,506))
	_wall(edits,Vector2i(262,404),Vector2i(262,506))
	_wall(edits,Vector2i(500,404),Vector2i(500,506))
	_wall(edits,Vector2i(270,302),Vector2i(400,302),3)
	_wall(edits,Vector2i(512,376),Vector2i(512,506))
	_wall(edits,Vector2i(760,376),Vector2i(760,506))
	for x: int in range(520,752,4): edits.append([x,372,3,WOOD])
	_wall(edits,Vector2i(772,404),Vector2i(772,506))
	_wall(edits,Vector2i(896,404),Vector2i(896,506),3)
	_wall(edits,Vector2i(1014,404),Vector2i(1014,506))
	var spots := [[60,240],[176,96],[330,190],[452,300],[600,250],[716,300],[832,320],[950,300]]
	data.actors = []
	for i: int in spots.size():
		data.actors.append(instance(BARREL,i+1,Vector2(spots[i][0],spots[i][1])))
	data.next_id = spots.size()+1
	data.material = LAVA
	return data

# Built-in "stress-canvas" heavy-activity start (used only while no user file
# of that name exists). 2048 x 1024, two tiers of eight zones; the shelf
# between them has pour gaps so upper-tier products fall into the lower tier.
# Most simulated materials and every reactive building material are staged
# against their authored pair partners, thermal sources or combustion, with
# eight barrels dropped into the pools. Cloner is excluded (unbounded growth).
static func stress_canvas(policy: PackedInt32Array) -> Dictionary:
	var data := fresh(policy,Vector2i(2048,1024))
	var e: Array = data.edits
	# ---- Upper tier (shelf at y 512). ----
	# U0 snowfield: packed snow and ice under salt, with a steam pocket.
	_box(e,Vector2i(12,420),Vector2i(244,508),PACKED_SNOW)
	_box(e,Vector2i(40,330),Vector2i(120,410),ICE)
	_box(e,Vector2i(150,360),Vector2i(230,410),STEAM)
	_box(e,Vector2i(60,200),Vector2i(200,240),SALT)
	# U1 glassworks: glass pillars under a hanging lava slab.
	var glasses := [GLASS,GLASS_BLOCK,FROSTED_GLASS,QUARTZ,URANIUM_GLASS]
	for i: int in glasses.size():
		_box(e,Vector2i(268+i*46,400),Vector2i(306+i*46,508),glasses[i])
	_box(e,Vector2i(272,250),Vector2i(496,310),LAVA)
	# U2 pyrotechnics: woods, gunpowder, magnesium and thermite under fire.
	var fuels := [PINE_PLANKS,OAK_TIMBER,THATCH,CARDBOARD,WOOD,GUNPOWDER,MAGNESIUM,THERMITE]
	for i: int in fuels.size():
		_box(e,Vector2i(524+i*30,420),Vector2i(552+i*30,508),fuels[i])
	_box(e,Vector2i(524,404),Vector2i(672,420),FIRE)              # fire on the woods
	_box(e,Vector2i(674,410),Vector2i(762,420),SPARK)             # sparks on the charges
	_box(e,Vector2i(560,300),Vector2i(720,330),OIL)               # oil slick dripping onto the fire
	# U3 foundry: wax, sulfur, polymer, phosphor and sugar glass under lava.
	var melts := [WAX,SULFUR,POLYMER,PHOSPHOR,SUGAR_GLASS]
	_box(e,Vector2i(918,420),Vector2i(956,430),FIRE)              # phosphor needs open fire
	for i: int in melts.size():
		_box(e,Vector2i(780+i*46,430),Vector2i(818+i*46,508),melts[i])
	_box(e,Vector2i(790,300),Vector2i(1010,350),LAVA)
	_box(e,Vector2i(960,200),Vector2i(1010,250),WATER)
	# U4 avalanche: sand, dust, rust and coal hills over a pour gap.
	_box(e,Vector2i(1036,120),Vector2i(1150,360),SAND)
	_box(e,Vector2i(1150,160),Vector2i(1268,360),DUST)
	_box(e,Vector2i(1060,380),Vector2i(1140,470),RUST)
	_box(e,Vector2i(1160,380),Vector2i(1250,470),COAL)
	# U5 biology: plant, seed, fungus and mites by a pool.
	_box(e,Vector2i(1292,440),Vector2i(1420,508),WATER)
	_box(e,Vector2i(1430,400),Vector2i(1524,508),PLANT)
	_box(e,Vector2i(1300,360),Vector2i(1400,400),SEED)
	_box(e,Vector2i(1440,330),Vector2i(1520,380),FUNGUS)
	_box(e,Vector2i(1320,250),Vector2i(1500,290),MITE)
	# U6 sludge: toxic sludge, Water, mercury and slush.
	_box(e,Vector2i(1548,450),Vector2i(1660,508),TOXIC_SLUDGE)
	_box(e,Vector2i(1560,300),Vector2i(1660,380),WATER)
	_box(e,Vector2i(1680,450),Vector2i(1780,508),MERCURY)
	_box(e,Vector2i(1690,330),Vector2i(1780,400),SLUSH)
	# U7 oil depot: oil tank under sparks, cement with Water, a rocket stack.
	_box(e,Vector2i(1804,430),Vector2i(1940,508),OIL)
	_box(e,Vector2i(1820,330),Vector2i(1920,360),SPARK)
	_box(e,Vector2i(1950,440),Vector2i(2036,508),CEMENT)
	_box(e,Vector2i(1956,300),Vector2i(2030,360),WATER)
	_box(e,Vector2i(1860,412),Vector2i(1900,430),ROCKET)          # rockets on the oil tank
	# ---- Lower tier (floor at y 1016). ----
	# L0 volcano: lava lake, basalt and obsidian under Water rain.
	_box(e,Vector2i(12,930),Vector2i(244,1012),LAVA)
	_box(e,Vector2i(30,850),Vector2i(110,930),BASALT)
	_box(e,Vector2i(140,850),Vector2i(220,930),OBSIDIAN)
	_box(e,Vector2i(40,600),Vector2i(220,680),WATER)
	# L1 quench trough under the glassworks pour gap, with molten glass.
	_box(e,Vector2i(268,930),Vector2i(496,1012),WATER)
	_box(e,Vector2i(300,700),Vector2i(460,760),MOLTEN_GLASS)
	# L2 chemistry: acid bath taking metals, marble and chalk.
	_box(e,Vector2i(524,900),Vector2i(760,1012),ACID)
	var reagents := [METAL,BARE_IRON,ZINC,MARBLE,CHALK]
	for i: int in reagents.size():                                # submerged blocks
		_box(e,Vector2i(536+i*46,950),Vector2i(566+i*46,1012),reagents[i])
	_box(e,Vector2i(560,780),Vector2i(720,820),METAL)             # falling metal powder
	# L3 salt lake: Water with salt, rock salt and sodium; brine under fire.
	_box(e,Vector2i(780,930),Vector2i(890,1012),WATER)
	_box(e,Vector2i(900,930),Vector2i(1010,1012),BRINE)
	_box(e,Vector2i(800,960),Vector2i(840,1012),ROCK_SALT)        # submerged rock salt
	_box(e,Vector2i(790,860),Vector2i(850,900),SALT)
	_box(e,Vector2i(860,820),Vector2i(890,850),SODIUM)
	_box(e,Vector2i(920,840),Vector2i(1000,880),FIRE)
	# L4 earthworks: Water released over clays, earths, gypsum and quicklime.
	var earths := [ADOBE,RAW_CLAY,RAMMED_EARTH,GYPSUM,QUICKLIME,SANDBAG]
	for i: int in earths.size():
		_box(e,Vector2i(1036+i*38,930),Vector2i(1068+i*38,1012),earths[i])
	_box(e,Vector2i(1040,700),Vector2i(1260,780),WATER)
	# L5 refinery fire: oil on Water with coal and a fire front.
	_box(e,Vector2i(1292,960),Vector2i(1524,1012),WATER)
	_box(e,Vector2i(1292,910),Vector2i(1524,960),OIL)
	_box(e,Vector2i(1300,860),Vector2i(1380,910),COAL)
	_box(e,Vector2i(1420,896),Vector2i(1510,910),FIRE)            # fire front on the oil
	# L6 dam break against a sand bank.
	_box(e,Vector2i(1548,620),Vector2i(1650,1012),WATER)
	for x: int in range(1660,1780,8):                              # stepped bank
		_box(e,Vector2i(x,1012-(x-1650)*5/8),Vector2i(x+8,1012),SAND)
	# L7 thermal clash: lava against ice and packed snow, glass shards.
	_box(e,Vector2i(1804,940),Vector2i(1920,1012),LAVA)
	_box(e,Vector2i(1930,900),Vector2i(2036,1012),PACKED_SNOW)
	_box(e,Vector2i(1830,760),Vector2i(1920,840),ICE)
	_box(e,Vector2i(1940,760),Vector2i(2020,820),GLASS)
	# ---- Structure, painted last. ----
	_box(e,Vector2i(0,1012),Vector2i(2048,1024),WALL)              # floor
	_box(e,Vector2i(0,16),Vector2i(8,1012),WALL)                   # sides
	_box(e,Vector2i(2040,16),Vector2i(2048,1012),WALL)
	# Shelf with pour gaps under the glassworks, avalanche and sludge zones.
	for span: Array in [[8,380],[400,1180],[1220,1600],[1620,2040]]:
		_box(e,Vector2i(span[0],508),Vector2i(span[1],516),WALL)
	for x: int in range(256,2048,256):                             # zone dividers
		_box(e,Vector2i(x-4,420),Vector2i(x+4,508),WALL)
		_box(e,Vector2i(x-4,880),Vector2i(x+4,1012),WALL)
	_box(e,Vector2i(268,316),Vector2i(496,322),GLASS)              # glass shelf under the lava slab (melts)
	var spots := [[350,560],[640,700],[840,700],[960,760],[1150,600],[1400,700],[1600,540],[1980,640]]
	for i: int in spots.size():
		data.actors.append(instance(BARREL,i+1,Vector2(spots[i][0],spots[i][1])))
	data.next_id = spots.size()+1
	data.material = WATER
	return data

static func builtin(label: String, policy: PackedInt32Array) -> Dictionary:
	if label == DEFAULT_LABEL: return water_evaluation(policy)
	if label == BENCH_LABEL: return engine_benchmark(policy)
	if label == STRESS_LABEL: return stress_canvas(policy)
	if label == LIQUID_LAB_LABEL: return liquid_lab(policy)
	if label == RESERVOIR_LAB_LABEL: return reservoir_lab(policy)
	if label == MIXED_ACTOR_LABEL: return mixed_actor_workshop(policy)
	return {}


# A normal Setup-v2 starting recipe, not a second application or live snapshot.
# Separate short patrol lanes make the six independent controllers readable.
# Sand is deliberately within the crawler's legitimate local equipment reach;
# the runner stamps bricks and the skimmer's mounted lance adds visible Water.
static func mixed_actor_workshop(policy: PackedInt32Array) -> Dictionary:
	var data := fresh(policy, Vector2i(1024,512))
	var e: Array = data.edits
	_box(e, Vector2i(0,376), Vector2i(1024,388), WALL)
	_box(e, Vector2i(0,80), Vector2i(8,376), WALL)
	_box(e, Vector2i(1016,80), Vector2i(1024,376), WALL)
	# Low traversable steps and breakable faces, with open space overhead.
	_box(e, Vector2i(180,368), Vector2i(196,376), WOOD)
	_box(e, Vector2i(202,360), Vector2i(218,376), WOOD)
	_box(e, Vector2i(322,368), Vector2i(382,376), SAND)
	_box(e, Vector2i(366,356), Vector2i(382,368), SAND)
	_box(e, Vector2i(536,368), Vector2i(552,376), WALL)
	_box(e, Vector2i(562,360), Vector2i(578,376), WALL)
	_box(e, Vector2i(800,348), Vector2i(896,352), WOOD)
	_box(e, Vector2i(790,372), Vector2i(800,376), WALL)
	_box(e, Vector2i(896,372), Vector2i(906,376), WALL)
	# Six live actors, each with a stable authored ID and explicit authority.
	var flyer := Fleet.stable_id(0)
	data.actors = [instance(flyer,1,Vector2(116,232)),
		instance("runner",2,Vector2(156,354)),
		# Ground traction needs actual Rapier support. Approach the loose sand
		# from the solid floor so the existing vacuum can clear its near face.
		instance("crawler",3,Vector2(300,350)),
		instance("skimmer",4,Vector2(834,278)),
		instance("stuntbuggy",5,Vector2(510,350)),
		instance(BARREL,6,Vector2(720,350))]
	for actor: Dictionary in data.actors:
		actor.control = ActorCatalog.default_control(str(actor.model))
	data.actors[4].control.source = "policy"
	data.actors[4].control.policy = "fixture"
	data.next_id = 7
	data.selected = 1
	data.material = SAND
	return data

# Built-in "liquid-lab" equipment apparatus (#361; used only while no user file
# of that name exists). Left to right in one 480 x 270 view: an elevated
# reservoir with a closed 8 x 4 bottom valve in its floor; a catch basin under
# and beside it with a bottom drain by its lip and a ledge carrying a barrel; a
# nozzle on the dry floor beyond the lip aimed back up over the ledge. The pump
# pipes drained Water to the nozzle, so the loop circulates a fixed quantity.
# The workbench requests inertial Water (radius 3) and ballistic Water for
# this start; the native validator decides, and refusals keep the policy given.
# A bottom valve is used because inertial Water gates horizontal-only moves by
# coherence: a side slot in a 4-cell wall leaks only about one cell per tick.
const LIQUID_LAB_VALVE := [56,220,8,4]
const LIQUID_LAB_DRAIN := [96,258,16,6,16]
const LIQUID_LAB_NOZZLE := [420,246,-141.0,5.5,2]
static func liquid_lab(policy: PackedInt32Array) -> Dictionary:
	var data := fresh(policy,Vector2i(512,512))
	var e: Array = data.edits
	_box(e,Vector2i(16,130),Vector2i(136,220),WATER)            # reservoir contents
	_box(e,Vector2i(0,264),Vector2i(512,272),WALL)              # floor
	_box(e,Vector2i(0,20),Vector2i(4,264),WALL)                 # left boundary
	_box(e,Vector2i(476,20),Vector2i(480,264),WALL)             # right boundary
	_box(e,Vector2i(12,110),Vector2i(16,224),WALL)              # reservoir left wall
	_box(e,Vector2i(12,220),Vector2i(140,224),WALL)             # reservoir floor incl. the closed valve gate
	_box(e,Vector2i(136,110),Vector2i(140,220),WALL)            # reservoir right wall
	_box(e,Vector2i(4,150),Vector2i(12,156),WALL)               # bracket to the left boundary
	_box(e,Vector2i(330,226),Vector2i(334,264),WALL)            # basin lip beside the drain
	_box(e,Vector2i(222,190),Vector2i(262,194),WALL)            # ledge under the barrel
	data.actors = [instance(BARREL,1,Vector2(242,180))]
	data.next_id = 2
	data.material = WATER
	data.rule_radius = 3
	data[EQUIPMENT_KEY] = {"version":Equipment.VERSION,"valves":[LIQUID_LAB_VALVE.duplicate()],
		"drain":LIQUID_LAB_DRAIN.duplicate(),"nozzle":LIQUID_LAB_NOZZLE.duplicate(),"supply":150,"pump":true,
		"pipe_capacity":Equipment.MAX_PIPE_CELLS}
	return data

# Built-in "reservoir-lab" (#361; used only while no user file of that name
# exists): a manually operated playground of connected reservoirs for the
# pressure Water family (the workbench requests "Water: pressure reference").
# Left to right in one 480 x 270 view:
#   A  two tanks sharing a wall with valve 1 at its foot (connected vessels);
#   B  three bins sharing walls, each shared wall with a low and a high valve
#      (valves 2-5): low valves equalize, high valves only spill above them;
#   C  an elevated sealed tank with an air pocket, a vent valve in its lid
#      (valve 6) and the drain in its floor: draining with the vent shut can
#      hold Water up under a vacuum, opening the vent lets air in;
#   D  a pool with the nozzle submerged near its floor; the pump pipes the
#      tank's drained Water into it, so the pool level rises.
const RESERVOIR_LAB_VALVES := [[56,244,4,16],[176,246,4,14],[176,150,4,14],[232,246,4,14],[232,180,4,14],[330,146,6,4]]
const RESERVOIR_LAB_DRAIN := [320,234,16,6,8]
const RESERVOIR_LAB_NOZZLE := [420,256,-90.0,1.0,2]
static func reservoir_lab(policy: PackedInt32Array) -> Dictionary:
	var data := fresh(policy,Vector2i(512,512))
	var e: Array = data.edits
	_box(e,Vector2i(4,150),Vector2i(56,264),WATER)              # A: full left tank
	_box(e,Vector2i(124,130),Vector2i(176,264),WATER)           # B: full bin 1
	_box(e,Vector2i(180,200),Vector2i(232,264),WATER)           # B: half bin 2
	_box(e,Vector2i(304,160),Vector2i(364,240),WATER)           # C: sealed tank below its air pocket
	_box(e,Vector2i(380,220),Vector2i(476,264),WATER)           # D: pool
	_box(e,Vector2i(0,264),Vector2i(512,272),WALL)              # floor
	_box(e,Vector2i(0,20),Vector2i(4,264),WALL)                 # left boundary
	_box(e,Vector2i(476,20),Vector2i(480,264),WALL)             # right boundary
	_box(e,Vector2i(56,100),Vector2i(60,264),WALL)              # A: shared wall incl. valve 1
	_box(e,Vector2i(112,100),Vector2i(116,264),WALL)            # A: right tank wall
	for x: int in [120,176,232,288]:                            # B: bin walls incl. valves 2-5
		_box(e,Vector2i(x,110),Vector2i(x+4,264),WALL)
	_box(e,Vector2i(300,146),Vector2i(368,150),WALL)            # C: lid incl. vent valve 6
	_box(e,Vector2i(300,146),Vector2i(304,244),WALL)            # C: walls and floor
	_box(e,Vector2i(364,146),Vector2i(368,244),WALL)
	_box(e,Vector2i(300,240),Vector2i(368,244),WALL)
	_box(e,Vector2i(376,196),Vector2i(380,264),WALL)            # D: pool wall
	data.material = WATER
	data[EQUIPMENT_KEY] = {"version":Equipment.VERSION,"valves":RESERVOIR_LAB_VALVES.duplicate(true),
		"drain":RESERVOIR_LAB_DRAIN.duplicate(),"nozzle":RESERVOIR_LAB_NOZZLE.duplicate(),"supply":0,"pump":true,
		"pipe_capacity":Equipment.MAX_PIPE_CELLS}
	return data

static func instance(model: String, id: int, pos: Vector2) -> Dictionary:
	var actor := {"id":id,"model":model,"hash":ActorCatalog.definition_hash(model),
		"spawn":[pos.x,pos.y],"options":DEFAULT_OPTIONS.duplicate()}
	# Keep original flyer/barrel saves byte-compatible until their controller is
	# explicitly edited. New physical models author their controller at creation.
	if Fleet.index_for_id(model) < 0 and model != BARREL:
		actor["control"] = ActorCatalog.default_control(model)
	if ActorCatalog.PixelFlyers.has_model(model): actor["pixelflyers"] = ActorCatalog.PixelFlyers.initial_state(model)
	return actor

static func extent_of(setup: Dictionary) -> Vector2i:
	return Vector2i(int(setup.extent[0]),int(setup.extent[1]))

static func point(pair: Array) -> Vector2:
	return Vector2(float(pair[0]),float(pair[1]))

static func bounds(model: String) -> Rect2:
	return ActorCatalog.bounds(model)

static func _keys(obj: Variant, fields: Array) -> bool:
	return obj is Dictionary and obj.size() == fields.size() and obj.has_all(fields)

static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high

static func _integer(value: Variant, low: int, high: int) -> bool:
	return _number(value,low,high) and floor(value) == value

static func _actor_error(a: Variant, size: Vector2i, response: String) -> String:
	if not a is Dictionary or not _keys(a,["id","model","hash","spawn","options"] + (["control"] if a.has("control") else []) \
			+ (["spawn_rotation_degrees"] if a.has("spawn_rotation_degrees") else []) + (["pixelflyers"] if a.has("pixelflyers") else []) + (["pixelflyers_motion"] if a.has("pixelflyers_motion") else [])) \
			or not _integer(a.id,1,2147483646) or not a.model is String:
		return "Invalid actor fields or instance ID."
	var model := str(a.model)
	if not ActorCatalog.has_model(model):
		return "Unavailable actor definition: " + model
	if ActorCatalog.PixelFlyers.has_model(model):
		var aircraft_error: String = ActorCatalog.PixelFlyers.validate_state(a.get("pixelflyers",{}),model)
		if not aircraft_error.is_empty(): return aircraft_error
	elif a.has("pixelflyers") or a.has("pixelflyers_motion"): return "Aircraft state belongs only to PixelFlyers."
	if a.has("pixelflyers_motion"):
		var motion: Variant = a.pixelflyers_motion
		if not _keys(motion,["velocity","angular_velocity"]) or not motion.velocity is Array or motion.velocity.size()!=2: return "Aircraft saved motion fields."
		if not _number(motion.velocity[0],-100000.0,100000.0) or not _number(motion.velocity[1],-100000.0,100000.0) or not _number(motion.angular_velocity,-1000.0,1000.0): return "Aircraft saved motion range."
	if a.hash != ActorCatalog.definition_hash(model):
		return "Definition changed for " + model + ". Reload definitions or use its original authoring records."
	if a.has("control"):
		var control_error := ActorCatalog.control_error(model,a.control)
		if not control_error.is_empty(): return control_error
	if not a.spawn is Array or a.spawn.size() != 2 or not _number(a.spawn[0],0,size.x) or not _number(a.spawn[1],0,size.y):
		return "Invalid saved spawn."
	if not _number(a.get("spawn_rotation_degrees",0.0),-180.0,180.0):
		return "Saved actor orientation must be finite and between -180 and 180 degrees."
	if not spawn_inside(model,point(a.spawn),deg_to_rad(float(a.get("spawn_rotation_degrees",0.0))),size,a.get("pixelflyers",{})):
		return "Place the whole body inside the canvas."
	if not a.options is Dictionary or not _keys(a.options,DEFAULT_OPTIONS.keys() \
			+ (["boat"] if a.options.has("boat") else []) \
			+ (["hydromechanics"] if a.options.has("hydromechanics") else []) \
			+ (["flotation_damping"] if a.options.has("flotation_damping") else []) \
			+ (["flotation_pitch_damping"] if a.options.has("flotation_pitch_damping") else []) \
			+ (["support_friction"] if a.options.has("support_friction") else []) \
			+ (["tune"] if a.options.has("tune") else []) \
			+ (["track_trial"] if a.options.has("track_trial") else [])):
		return "Missing or unknown body settings."
	if a.options.has("tune") and not preload("res://scripts/workbench_power_tune.gd").valid(model,a.options.tune):
		return "This machine has no overpowered setup."
	if a.options.has("track_trial") and (not a.options.track_trial is bool \
			or not ActorCatalog.Tracked.has_model(model) or not model.ends_with("_virtual")):
		return "Travel kit requires a virtual-track PixelTank and a boolean setting."
	if a.options.has("support_friction"):
		if not ActorCatalog.Tracked.has_model(model) or not _number(a.options.support_friction,0.0,1.0) \
				or not ActorCatalog.Tracked.definition(model).get("tracked_equipment",{}).get("outriggers",false):
			return "Support friction requires physical outriggers and a value from 0 to 1."


	for calm_key: String in ["flotation_damping","flotation_pitch_damping"]:
		if not a.options.has(calm_key): continue
		if not a.options.has("hydromechanics") and StringName(model) not in BoatProfile.IDS:
			return "Flotation calm applies only to Water bodies."
		if not FlotationDamping.valid_tau(a.options[calm_key]):
			return "Flotation calm must be 0–1 seconds."
	if a.options.has("boat"):
		if StringName(model) not in BoatProfile.IDS: return "Boat propulsion tuning requires a motorboat."
		var boat_error := BoatProfile.validate_boat(a.options.boat)
		if not boat_error.is_empty(): return boat_error
	if a.options.has("hydromechanics"):
		var hydro_error := BoatProfile.validate_hydro(a.options.hydromechanics)
		if not hydro_error.is_empty(): return hydro_error
	for key: String in DEFAULT_OPTIONS:
		var low := 5.0 if key == "budget" else (1.0 if key == "boost_multiplier" else (0.01 if key in ["mass_multiplier","inertia_multiplier"] else 0.0))
		var high := 80.0 if key == "budget" else (8.0 if key == "boost_multiplier" else 64.0)
		if not _number(a.options[key],low,high):
			return "Body setting outside admission: " + key
	if model != BARREL and Fleet.index_for_id(model) < 0:
		for key: String in ["thrust_multiplier","torque_multiplier","boost_multiplier"]:
			if a.options[key] != DEFAULT_OPTIONS[key]:
				return "The " + key.replace("_"," ") + " setting belongs to Workbench flyers; reset it before choosing " + model + "."
		if StringName(model) in ActorCatalog.Flight.IDS \
				and (a.options.mass_multiplier != 1.0 or a.options.inertia_multiplier != 1.0):
			return "4LY profiles retain their authored mass and inertia; both multipliers must be 1."
	if response == "RFT" and a.options.budget != 20.0:
		return "RFT requires a budget of 20 on every body."
	return ""

# Validate every prepared collider, including equipment, at the authored angle.
# A rotated artwork bounding box is not a substitute for physical geometry.
static func spawn_inside(model: String, origin: Vector2, angle: float, size: Vector2i, aircraft_state: Dictionary = {}) -> bool:
	var prepared := ActorCatalog.definition(model,aircraft_state)
	for part: Dictionary in prepared.get("parts",[]):
		var pose := Transform2D(angle + float(part.get("angle",0.0)),origin + Vector2(part.offset).rotated(angle))
		for rectangle: Dictionary in part.get("collision_rects",[{"center":Vector2.ZERO,"size":part.size}]):
			for x: float in [-1.0,1.0]:
				for y: float in [-1.0,1.0]:
					var corner: Vector2 = pose * (Vector2(rectangle.center) + Vector2(rectangle.size) * Vector2(x,y) * 0.5)
					if corner.x < 0 or corner.y < 0 or corner.x > size.x or corner.y > size.y: return false
	return not prepared.is_empty()

static func _material(value: Variant, powders_only := false) -> bool:
	return _integer(value,0,255) and int(value) in (MATERIALS.slice(0,9) if powders_only else MATERIALS)

# A stamp is a brush disc [x, y, radius, material] or an axis-aligned box
# [x, y, width, height, material] (built-in starts; never produced by the brush).
static func _stamp_valid(stamp: Variant, size: Vector2i) -> bool:
	if not stamp is Array or not _integer(stamp[0] if stamp.size() > 0 else null,0,size.x-1) 			or not _integer(stamp[1] if stamp.size() > 1 else null,0,size.y-1):
		return false
	if stamp.size() == 4:
		return _integer(stamp[2],2,24) and _stamp_material(stamp[3])
	return stamp.size() == 5 and _integer(stamp[2],1,size.x-int(stamp[0])) 		and _integer(stamp[3],1,size.y-int(stamp[1])) and _stamp_material(stamp[4])

# The same answer for a whole list. A large layered map checks some fifty thousand boxes
# several times while it opens, and five calls for each were most of that time.
static func _stamps_valid(stamps: Array, size: Vector2i, boxes_only: bool = false) -> bool:
	var known := {}
	for stamp: Variant in stamps:
		if stamp is Array and stamp.size() == 5:
			var x: Variant = stamp[0]; var y: Variant = stamp[1]; var w: Variant = stamp[2]; var h: Variant = stamp[3]; var m: Variant = stamp[4]
			if (x is int or x is float) and (y is int or y is float) and (w is int or w is float) and (h is int or h is float) and (m is int or m is float) \
					and x >= 0 and y >= 0 and x < size.x and y < size.y and w >= 1 and h >= 1 and w <= size.x-x and h <= size.y-y \
					and floor(x) == x and floor(y) == y and floor(w) == w and floor(h) == h and known.has(m): continue
		elif boxes_only: return false
		# Discs, a material met for the first time, and whatever is wrong.
		if not _stamp_valid(stamp,size): return false
		known[stamp[-1]] = true
	return true

# Rows a stamp can touch (the brush's coalesced-capacity estimate).
static func stamp_rows(stamp: Array) -> int:
	return int(stamp[3]) if stamp.size() == 5 else 2*int(stamp[2])+1

static var _extra_stamp_materials: Dictionary = {}

static func _stamp_material(value: Variant) -> bool:
	# A stamp may carry an authored look above its material ID (material_finish.gd).
	if not _integer(value,0,0xffffff) or not CyberMaterialFinish.valid_value(int(value)): return false
	value = CyberMaterialFinish.material_of(int(value))
	if _material(value) or int(value) in STAGED_MATERIALS: return true
	var id := int(value)
	if not _extra_stamp_materials.has(id):
		# PAINT uses the loaded native catalogue's validity check. This does not
		# expand powder sources or change the legacy selected-brush field.
		if not ClassDB.class_exists(&"CyberDemoBridge"): return false
		var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
		if not bridge.has_method(&"inspect_interaction"): return false
		var receipt: Dictionary = bridge.call(&"inspect_interaction",id,id,0)
		_extra_stamp_materials[id] = bool(receipt.get("ok",false))
	return bool(_extra_stamp_materials[id])

static func valid_finish_region(region: Variant, size: Vector2i) -> bool:
	return region is Array and region.size() == 4 \
		and _integer(region[0],0,size.x-1) and _integer(region[1],0,size.y-1) \
		and _integer(region[2],1,size.x-int(region[0])) and _integer(region[3],1,size.y-int(region[1]))

static func valid_route_label(label: Variant) -> bool:
	return label is String and label.length() >= 1 and label.length() <= 40 \
		and _invalid_route_text.search(label) == null


static func survey_error(row: Variant, size: Vector2i) -> String:
	if not _keys(row,SURVEY_KEYS): return "Missing or unknown survey fields."
	if not row.label is String or row.label.is_empty() or row.label.length() > 48 \
			or _invalid_route_text.search(row.label) != null:
		return "Use 1–48 printable characters for the survey name."
	if not row.hint is String or row.hint.length() > 160 or _invalid_route_text.search(row.hint) != null:
		return "Use up to 160 printable characters for the hint."
	if not valid_finish_region(row.region,size):
		return "Choose a non-empty survey region of whole cells inside the canvas."
	var region := Rect2i(int(row.region[0]),int(row.region[1]),int(row.region[2]),int(row.region[3]))
	if region.size.x > MAX_SURVEY_SIDE or region.size.y > MAX_SURVEY_SIDE:
		return "Each side of a survey region can span up to 2,048 cells."
	var area := region.get_area()
	if area > MAX_SURVEY_CELLS: return "Measure up to 65,536 cells per survey."
	if not _integer(row.change,-area,area) or int(row.change) == 0:
		return "Choose a nonzero gain or loss of at most %d cells." % area
	if not _stamp_material(row.material) or not _stamp_material(row.ink):
		return "Choose native materials for both the survey and its gate."
	if not row.gate is Array: return "Use a gate rectangle or an empty array."
	if not row.gate.is_empty():
		if not valid_finish_region(row.gate,size):
			return "Choose a gate of whole cells inside the canvas."
		var gate := Rect2i(int(row.gate[0]),int(row.gate[1]),int(row.gate[2]),int(row.gate[3]))
		if gate.get_area() > MAX_GATE_CELLS: return "A gate may cover up to 4,096 cells."
		if gate.intersects(region): return "Keep the gate outside the survey region."
	return ""


static func route_uses_target(action: String) -> bool:
	return action in ["pilot","together","board","carry","tow","lift"]


static func route_action_label(action: String) -> String:
	match action:
		"checkpoint": return "Checkpoint · recover"
		"operate": return "Operate device"
		"process": return "Process material"
		"produce": return "Run installation"
		"supply": return "Load storage"
		"service": return "Restore machinery"
		"mark": return "Mark progress"
		"pause": return "Pause"
		"pilot": return "Pilot another"
		"release": return "Release pilot"
		"together": return "Arrive together · pause"
		"board": return "Board · hand over"
		"carry": return "Carry · pause"
		"tow": return "Tow · pause"
		"survey": return "Fieldwork · survey"
		"lift": return "Lift · pause"
	return "Unknown action"


static func route_action_hint(action: String) -> String:
	match action:
		"checkpoint": return "Enter to record the split and restore health. Retry still rebuilds the start."
		"operate": return "Use a local control in this area. A new accepted interaction is required."
		"produce": return "Complete a new batch on an installed processor in this area."
		"supply": return "Transfer a cell into a hopper or Water sentry in this area."
		"service": return "Repair or place a machine in this area."
		"process": return "Complete a new recipe with a deployed processor inside this area."
		"mark": return "Enter from outside to mark the checkpoint."
		"pause": return "Enter from outside to pause."
		"pilot": return "Enter from outside to switch control to the target."
		"release": return "Enter from outside to release the pilot."
		"together": return "Arrive with both centres inside to pause. No contact is required."
		"board": return "Board and hold steady with both centres inside. Latch tracks with H. Control passes to the carrier."
		"carry": return "Carry the load at least 8 cells left or right. Both centres must be inside to pause."
		"tow": return "Attach with T. Tow at least 6 cells left or right. Both centres must be inside under tension to pause."
		"survey": return "Meet a Fieldwork target during this step. A trial copy earns no credit."
		"lift": return "Hook the barrel with M and lift with K. Play pauses with the barrel inside, 5 cells or more above pickup."
	return ""


static func route_actor_allowed(action: String, model: String) -> bool:
	match action:
		"tow": return StringName(model) in BoatProfile.IDS
		"lift": return ActorCatalog.Tracked.has_model(model) and \
			ActorCatalog.Tracked.definition(model).get("tracked_equipment",{}).get("kind","") == "crane"
	return action in ROUTE_ACTIONS and ActorCatalog.supports(model,"human")


static func route_target_allowed(action: String, model: String) -> bool:
	match action:
		"pilot","together","board": return ActorCatalog.supports(model,"human")
		"carry","tow": return ActorCatalog.has_model(model)
		# The shared grapple registers single, authored reference barrels.
		"lift": return model == BARREL
	return false


static func _has_route_driver(action: String, actors: Array, target: int) -> bool:
	for actor: Dictionary in actors:
		if actor.id != target and route_actor_allowed(action,actor.model): return true
	return false


# Called after validating the entire roster. References are stable instance
# IDs, never a roster offset, model, or transient physics body number.
static func route_power_allowed(action: String, model: String) -> bool:
	return action in ["mark","pause","pilot","carry"] and preload("res://scripts/workbench_powered_order.gd").supports(model)


static func _route_error(events: Variant, actors: Array, size: Vector2i, surveys: Array = []) -> String:
	if not events is Array or events.is_empty() or events.size() > MAX_ROUTE_EVENTS:
		return "Route events require 1–16 ordered steps. Remove the field to clear the route."
	var models := {}
	for actor: Dictionary in actors:
		models[int(actor.id)] = actor.model
	for index: int in events.size():
		var row: Variant = events[index]
		var prefix := "Route step %d · " % (index+1)
		if not row is Dictionary: return prefix+"Expected a checkpoint."
		var expected := ROUTE_KEYS.duplicate()
		for optional: String in ["powered","brief","reply","survey"]:
			if row.has(optional): expected.append(optional)
		if not _keys(row,expected): return prefix+"Missing or unknown fields."
		for key: String in ["brief","reply"]:
			if row.has(key) and (not row[key] is String or row[key].is_empty() or row[key].length()>100 \
					or _invalid_route_text.search(row[key])!=null):
				return prefix+"Use 1–100 printable characters for the radio message."
		if not valid_route_label(row.label):
			return prefix+"Use 1–40 printable characters without padding or line breaks."
		if not valid_finish_region(row.region,size):
			return prefix+"Choose a non-empty rectangle of whole cells inside the canvas."
		if not row.action is String or row.action not in ROUTE_ACTIONS:
			return prefix+"Unknown action."
		if not _integer(row.actor,0,2147483646) or (row.actor != 0 and not route_actor_allowed(row.action,models.get(int(row.actor),""))):
			if row.action == "tow": return prefix+"Choose a boat as the towing actor."
			if row.action == "lift": return prefix+"Choose a tracked crane as the lifting actor."
			return prefix+"Choose the current pilot or an existing pilotable actor."
		if not _integer(row.target,0,2147483646): return prefix+"Invalid target ID."
		if row.has("powered") and (not row.powered is bool or not row.powered or row.actor==0 \
				or not route_power_allowed(row.action,models.get(int(row.actor),""))):
			return prefix+"Powered requires a named driver with propulsion on a Mark, Pause, Pilot or Carry step."
		if row.action=="survey":
			if row.actor!=0 or row.target!=0 or not row.get("survey") is String:
				return prefix+"Link one named Fieldwork target without assigning a driver."
			if actors.is_empty(): return prefix+"A timed course needs an actor. Use Fieldwork alone on an empty map."
			var matched := 0
			for target: Dictionary in surveys:
				if target.label!=row.survey: continue
				if PackedInt32Array(target.region)!=PackedInt32Array(row.region):
					return prefix+"Survey region changed. Unlink the step before editing that target."
				matched += 1
			if matched!=1: return prefix+"Keep one survey named “%s”. Unlink this step before renaming or removing it." % row.survey.left(48)
		elif row.has("survey"): return prefix+"Only a Fieldwork step can name a survey."
		if route_uses_target(row.action):
			if row.action != "pilot" and row.actor == row.target: return prefix+"Choose two different actors."
			if not route_target_allowed(row.action,models.get(int(row.target),"")):
				if row.action == "lift": return prefix+"Choose a reference barrel for the grapple."
				if row.action in ["carry","tow"]: return prefix+"Choose an existing cargo actor."
				return prefix+"Choose an existing pilotable target."
			if row.actor == 0 and row.action in ["board","carry","tow","lift"] \
					and not _has_route_driver(row.action,actors,int(row.target)):
				return prefix+"No other actor can pilot this step. "+route_action_hint(row.action)
		elif row.target != 0: return prefix+"This action has no target."
	return ""

const GEN_SURFACES := ["Bond","Pipe","Glass","Bank","Liner"]
const GEN_PATH_POINTS := 4096


static func _gen_path_valid(path: Variant, size: Vector2i) -> bool:
	if not path is Array or path.is_empty() or path.size() > GEN_PATH_POINTS: return false
	for point: Variant in path:
		if not point is Array or point.size() != 2 or not _integer(point[0],0,size.x-1) or not _integer(point[1],0,size.y-1): return false
	return true


# Accepted pixels live in edits or in the baseline. The optional record only
# identifies a bounded mask and the pixels still eligible for a future proposal.
static func canonical_gen_regions(regions: Array) -> void:
	for spec: Dictionary in regions:
		for key: String in ["version","radius","seed"]: spec[key] = int(spec[key])
		for key: String in ["path","locks","owned","pins","omit"]:
			if not spec.has(key): continue
			for index: int in spec[key].size(): spec[key][index] = Array(PackedInt32Array(spec[key][index]))
		for stroke: Dictionary in spec.get("passes",[]):
			stroke.radius = int(stroke.radius)
			for i: int in stroke.path.size(): stroke.path[i] = Array(PackedInt32Array(stroke.path[i]))


static func _gen_regions_valid(regions: Variant, size: Vector2i, plane := "play") -> bool:
	if not regions is Array or regions.is_empty(): return false
	for row: Variant in regions:
		if not row is Dictionary: return false
		var keys := ["version","plane","recipe","path","radius","seed","locks","owned"]
		if row.has("pins"): keys.append("pins")
		if row.has("passes"): keys.append("passes")
		if row.has("omit"):
			if row.get("recipe") == "Deck" or not row.omit is Array or row.omit.is_empty(): return false
			for box: Variant in row.omit:
				if not valid_finish_region(box,size): return false
			keys.append("omit")
		var low := 0 if row.get("version")==2 else 1
		if not _keys(row,keys) \
				or not _integer(row.version,1,2) or row.plane != plane or (row.recipe not in GEN_SURFACES and (plane != "play" or row.recipe != "Deck")) \
				or not _integer(row.radius,low,24) or not _integer(row.seed,0,1000000) or not _gen_path_valid(row.path,size) \
				or not row.locks is Array or not row.owned is Array or row.owned.is_empty(): return false
		if row.has("passes"):
			if row.recipe == "Deck" or not row.passes is Array or row.passes.is_empty(): return false
			var count: int = row.path.size()
			for stroke: Variant in row.passes:
				if not stroke is Dictionary or not _keys(stroke,["path","radius"]) or not _integer(stroke.radius,low,24) or not _gen_path_valid(stroke.path,size): return false
				count += stroke.path.size()
				if count > GEN_PATH_POINTS: return false
		if row.has("pins"):
			if row.recipe != "Deck" or not row.pins is Array or row.pins.size() != 2: return false
			for pin: Variant in row.pins:
				if not pin is Array or pin.size() != 2 or not _integer(pin[0],0,size.x-1) or not _integer(pin[1],0,size.y-1): return false
		for box: Variant in row.locks:
			if not valid_finish_region(box,size): return false
		if not _stamps_valid(row.owned,size,true): return false
		var work := 0
		for item: Array in row.owned:
			if item.size() != 5 or int(item[4]) == 0: return false
			work += int(item[2])*int(item[3])
			if work > (262144 if plane == "play" else 16384): return false
	return true


static func validate(value: Variant, check_starting_paint: bool = true) -> String:
	if not value is Dictionary or not _keys(value,ROOT_KEYS + (["start_pilot"] if value.has("start_pilot") else []) + ([EQUIPMENT_KEY] if value.has(EQUIPMENT_KEY) else []) + ([LOOKS_KEY] if value.has(LOOKS_KEY) else []) \
			+ ([FINISH_REGION] if value.has(FINISH_REGION) else []) \
			+ ([ROUTE_EVENTS] if value.has(ROUTE_EVENTS) else []) \
			+ ([SURVEYS] if value.has(SURVEYS) else []) \
			+ ([GEN_PLACES] if value.has(GEN_PLACES) else []) \
			+ (["paint_context"] if value.has("paint_context") else []) \
			+ (["deckwalker"] if value.has("deckwalker") else []) \
			+ (["structures"] if value.has("structures") else []) \
			+ (["art_receipts"] if value.has("art_receipts") else []) \
			+ (["assemblies"] if value.has("assemblies") else []) \
			+ (["gen_regions"] if value.has("gen_regions") else []) \
			+ (["sandbox_capacity"] if value.has("sandbox_capacity") else []) \
			+ ([Pixelboats.KEY] if value.has(Pixelboats.KEY) else []) \
			+ (["ambient_authoring"] if value.has("ambient_authoring") else []) + (["pixelflyers_environment"] if value.has("pixelflyers_environment") else []) \
			+ (["pixelflyers_weather"] if value.has("pixelflyers_weather") else [])) \
			or not _integer(value.version,2,2):
		return "Unsupported starting setup format."
	if not value.extent is Array or value.extent.size() != 2:
		return "Invalid canvas extent."
	for side: Variant in value.extent:
		if not _integer(side,512,MAX_CANVAS_SIDE) or int(side) % 64 != 0:
			return "Each canvas side must be 512–8192 cells in multiples of 64."
	if int(value.extent[0]) * int(value.extent[1]) > MAX_CANVAS_CELLS:
		return "The authored canvas exceeds the 8,388,608-cell construction budget."
	var size := extent_of(value)
	if not CanvasLimits.valid(size): return CanvasLimits.error(size)
	if value.has("structures"):
		var structural_error := Structures.problem(value.structures,size,_stamp_material)
		if not structural_error.is_empty(): return structural_error
	if value.has("paint_context") and not preload("res://scripts/workbench_paint_context.gd").valid(value.paint_context,size):
		return "Invalid PAINT choices, selection or camera."
	if value.has("assemblies"):
		var piece_error: String = load("res://scripts/worldsmith/groups.gd").problem(value.assemblies,size)
		if not piece_error.is_empty(): return piece_error
	if value.has("art_receipts") and not preload("res://scripts/workbench_art_record.gd").valid(value.art_receipts,size):
		return "Invalid art review source, region or decision."
	if value.has("gen_regions") and not _gen_regions_valid(value.gen_regions,size):
		return "Invalid GEN brush mask, lock or provenance. The start is unchanged."
	if value.has(FINISH_REGION) and not valid_finish_region(value[FINISH_REGION],size):
		return "Finish region must be a non-empty rectangle of whole cells inside the canvas."
	if value.has(GEN_PLACES):
		var plan_error: String = load("res://scripts/gen_places.gd").problem(value[GEN_PLACES],size)
		if not plan_error.is_empty(): return plan_error
	if value.has(SURVEYS):
		var surveys: Variant = value[SURVEYS]
		if not surveys is Array or surveys.is_empty() or surveys.size() > MAX_SURVEYS:
			return "Add 1–16 surveys or remove the field to clear them."
		for index: int in surveys.size():
			var problem := survey_error(surveys[index],size)
			if not problem.is_empty(): return "Survey %d · " % (index+1) + problem
	if value.has("pixelflyers_weather"):
		var weather_error := preload("res://scripts/pixelflyers/atmosphere_runtime.gd").validate_snapshot(value.pixelflyers_weather)
		if not weather_error.is_empty(): return "Invalid shared weather: "+weather_error
		if Vector2(float(value.pixelflyers_weather.world_size[0]),float(value.pixelflyers_weather.world_size[1])) != Vector2(size): return "Shared weather canvas does not match this World."
	if value.response not in RESPONSES or not value.normalize is bool or not value.fire is bool:
		return "Invalid response, normalization or fire setting."
	if not _integer(value.rule_radius,2,3) or not _integer(value.brush,2,24) or not _material(value.material):
		return "Invalid brush, material or execution radius."
	if value.has("pixelflyers_environment"):
		var environment: Variant = value.pixelflyers_environment
		if not _keys(environment,["version","id","seed"]) or environment.version!=1 or environment.id not in preload("res://scripts/pixelflyers/environments.gd").IDS or not _integer(environment.seed,0,2147483647): return "Invalid PixelFlyers environment metadata."
	var capacity_format_error := SandboxCapacity.error(value.get("sandbox_capacity",SandboxCapacity.defaults()))
	if not capacity_format_error.is_empty(): return capacity_format_error
	var capacity: Dictionary = value.get("sandbox_capacity",SandboxCapacity.defaults())
	if not value.actors is Array or not _integer(value.next_id,1,2147483647):
		return "Invalid actor population or next instance identity."
	if value.actors.size() > int(capacity.logical_limit):
		return "Composition has %d actors; the configured logical limit is %d. Increase Sandbox Capacity before adding actors." % [value.actors.size(),int(capacity.logical_limit)]
	var ids := {}
	for a: Variant in value.actors:
		var error := _actor_error(a,size,str(value.response))
		if not error.is_empty(): return error
		if ids.has(int(a.id)) or a.id >= value.next_id: return "Duplicate or retired instance ID."
		ids[int(a.id)] = true
	if value.has(ROUTE_EVENTS):
		var route_error := _route_error(value[ROUTE_EVENTS],value.actors,size,value.get(SURVEYS,[]))
		if not route_error.is_empty(): return route_error
	var capacity_error := ActorCatalog.capacity_error(value.actors,capacity)
	if not capacity_error.is_empty(): return capacity_error
	if not _integer(value.selected,0,2147483646) or (value.selected != 0 and not ids.has(int(value.selected))):
		return "Selected instance does not exist."
	if value.has("start_pilot"):
		if not _integer(value.start_pilot,1,2147483646) or not ids.has(int(value.start_pilot)):
			return "Starting pilot does not exist."
		for a: Dictionary in value.actors:
			if int(a.id) != int(value.start_pilot): continue
			var control := ActorCatalog.control_for(a)
			if not control.enabled or control.source != "human": return "Starting pilot must have human control."
	# Pressure rules resolve valve indices against this optional block.
	if value.has(EQUIPMENT_KEY):
		var equipment_error := Equipment.validate(value[EQUIPMENT_KEY],size)
		if not equipment_error.is_empty(): return "Liquid equipment: " + equipment_error
	if value.has("deckwalker"):
		var why := Deckwalker.problem(value.deckwalker,value.actors,size)
		if not why.is_empty(): return why
		if value.deckwalker.has("pressure"):
			why = preload("res://scripts/pressure_campaign.gd").problem(value.deckwalker.pressure,value)
			if not why.is_empty(): return why
	# Only the enrolled runner receives installation readback. A generic
	# "current pilot" step can still be completed after transferring back.
	for job: Dictionary in value.get(ROUTE_EVENTS,[]):
		if job.action not in ["produce","supply","service"]: continue
		if not value.get("deckwalker",{}).has("industry"):
			return "Enable Industry or remove the installation steps in Course first."
		if job.actor!=0 and job.actor!=value.deckwalker.actor:
			return "Assign installation steps to the Industry runner or Current pilot in Course."
	if not value.edits is Array: return "Invalid starting paint history."
	if check_starting_paint:
		if value.edits.size() > MAX_STAMPS: return "Starting paint capacity exhausted."
		if not _stamps_valid(value.edits,size): return "Invalid brush stamp."
	if not value.source is Array or (not value.source.is_empty() and (value.source.size() != 3 or not _integer(value.source[0],0,size.x-4) or not _integer(value.source[1],0,size.y-24) or not _material(value.source[2],true))):
		return "Place the entire 4 × 24 powder source inside the canvas."
	if not value.liquid_policy is Array or value.liquid_policy.is_empty() or value.liquid_policy.size() > 4096:
		return "Invalid liquid policy envelope."
	for word: Variant in value.liquid_policy:
		if not _integer(word,-2147483648,2147483647): return "Invalid liquid policy word."
	if value.has("ambient_authoring"):
		var library_error: String = AmbientAuthoring.validate(value.ambient_authoring)
		if not library_error.is_empty(): return "Ambient profile library: " + library_error
	if value.has(Pixelboats.KEY):
		var boating_error := Pixelboats.validate(value[Pixelboats.KEY])
		if not boating_error.is_empty(): return boating_error
	if value.has(LOOKS_KEY) and not _integer(value[LOOKS_KEY],1,CyberMaterialFinish.VERSION):
		return "This start uses a newer material look catalogue."
	return ""

static func physical_definitions(setup: Dictionary) -> Array:
	var result := []
	for actor: Dictionary in setup.actors:
		var options: Dictionary = actor.options.duplicate()
		options.response = setup.response
		var control := ActorCatalog.control_for(actor)
		result.append({"model":actor.model,"instance_id":int(actor.id),"producer":ActorCatalog.producer_for(str(control.source)),
			"position":point(actor.spawn),"workbench_options":options,"canvas_extent":extent_of(setup),
			"spawn_rotation":deg_to_rad(float(actor.get("spawn_rotation_degrees",0.0))),
			"workbench_capacity":setup.get("sandbox_capacity",SandboxCapacity.defaults()).duplicate(true),
			"workbench_control":control,"usable_index":int(control.usable_index)})
		if actor.has("pixelflyers"): result[-1]["pixelflyers"] = actor.pixelflyers.duplicate(true)
		if actor.has("pixelflyers_motion"):
			result[-1]["retained_motion"] = {"rotation":deg_to_rad(float(actor.get("spawn_rotation_degrees",0.0))),"linear_velocity":point(actor.pixelflyers_motion.velocity),"angular_velocity":float(actor.pixelflyers_motion.angular_velocity)}
	return result

# One-entry memo of the last successful compilation. Restore re-submits the
# installed start unchanged; recompiling a 2048-row start costs a ~215 ms
# Main-thread frame on the physical owner machine. The key is the exact extent
# and a private deep copy of the stamps compared with strict Array equality, so
# any in-place edit or changed value recompiles. Callers receive a fresh copy.
# Only the Main thread reads or replaces the memo; the paint planner Thread and
# any other caller compile directly, so the static slot is never shared.
static var _rectangles_memo: Dictionary = {}
# Diagnostic only: whether the latest Main-thread compilation was served by the
# memo (1), compiled (0) or not attempted on Main (-1). Never a decision input.
static var last_rectangles_memo_hit: int = -1

static func rectangles(setup: Dictionary) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): return compile_rectangles(setup)
	var size := extent_of(setup)
	if not _rectangles_memo.is_empty() and _rectangles_memo.extent == size \
			and setup.edits is Array and _rectangles_memo.edits == setup.edits:
		last_rectangles_memo_hit = 1
		return {"runs":(_rectangles_memo.runs as Array).duplicate()}
	last_rectangles_memo_hit = 0
	var result := compile_rectangles(setup)
	if result.has("runs") and setup.edits is Array:
		_rectangles_memo = {"extent":size,"edits":(setup.edits as Array).duplicate(true),
			"runs":(result.runs as Array).duplicate()}
	return result

# Discs use the same integer circle and clipped extent as native paint_disc.
# Coalesce each affected row; repeated edits over the same area do not consume
# a rectangle for every historical stamp. Empty spans vanish from a blank recipe.
# Box-only environment recipes can be compiled by row bands and intervals.
# The output is the same canonical nonoverlapping run list as the cell oracle.
# Bound unfavorable overlap work and fall back to the existing dense algorithm.
static func _rectangles_boxes(setup: Dictionary) -> Dictionary:
	var edges := {}
	for stamp: Array in setup.edits:
		if stamp.size() != 5: return {}
		edges[int(stamp[1])] = true
		edges[int(stamp[1])+int(stamp[3])] = true
	if edges.is_empty(): return {"runs":[]}
	var boundaries: Array = edges.keys()
	boundaries.sort()
	var runs: Array = []
	var open := {}
	var work := 0
	# Sweep downwards with only the stamps that touch the current band. Order
	# within a band stays authored order, so later stamps still win.
	var starts := {}
	for index: int in setup.edits.size():
		var first := int(setup.edits[index][1])
		if not starts.has(first): starts[first] = PackedInt32Array()
		starts[first].append(index)
	var live := PackedInt32Array()
	for band: int in range(boundaries.size()-1):
		var top := int(boundaries[band])
		var bottom := int(boundaries[band+1])
		var row: Array[Vector3i] = []
		var kept := PackedInt32Array()
		for index: int in live:
			if int(setup.edits[index][1])+int(setup.edits[index][3]) > top: kept.append(index)
		if starts.has(top):
			kept.append_array(starts[top])
			kept.sort()
		live = kept
		work += live.size()
		if work > 4000000: return {}
		for index: int in live:
			var stamp: Array = setup.edits[index]
			var left := int(stamp[0])
			var right := left+int(stamp[2])
			var material := int(stamp[4])
			if row.is_empty() or left >= row[-1].y:
				if material != 0:
					if not row.is_empty() and left == row[-1].y and material == row[-1].z:
						var tail := row[-1]
						tail.y = right
						row[-1] = tail
					else:
						row.append(Vector3i(left,right,material))
				continue
			work += row.size()
			if work > 4000000: return {}
			var changed: Array[Vector3i] = []
			var inserted := false
			for span: Vector3i in row:
				if span.y <= left:
					changed.append(span)
				elif span.x >= right:
					if not inserted:
						if material != 0: changed.append(Vector3i(left,right,material))
						inserted = true
					changed.append(span)
				else:
					if span.x < left: changed.append(Vector3i(span.x,left,span.z))
					if not inserted:
						if material != 0: changed.append(Vector3i(left,right,material))
						inserted = true
					if span.y > right: changed.append(Vector3i(right,span.y,span.z))
			if not inserted and material != 0: changed.append(Vector3i(left,right,material))
			row = changed
		var joined: Array[Vector3i] = []
		for span: Vector3i in row:
			if not joined.is_empty() and joined[-1].y == span.x and joined[-1].z == span.z:
				var tail := joined[-1]
				tail.y = span.y
				joined[-1] = tail
			else:
				joined.append(span)
		for span: Vector3i in joined:
			var key := Vector3i(span.x,span.y-span.x,span.z)
			var previous: int = open.get(key,-1)
			if previous >= 0 and int(runs[previous+1])+int(runs[previous+3]) == top:
				runs[previous+3] = int(runs[previous+3])+bottom-top
				continue
			if runs.size() >= MAX_RUNS*5:
				return {"error":"Starting terrain exceeds the %d-rectangle construction budget." % MAX_RUNS}
			open[key] = runs.size()
			runs.append_array([span.x,top,span.y-span.x,bottom-top,span.z])
	return {"runs":runs}


# Uncached compiler; also the regression oracle for the memo above.
static func compile_rectangles(setup: Dictionary) -> Dictionary:
	var boxes := _rectangles_boxes(setup)
	if not boxes.is_empty(): return boxes
	var size := extent_of(setup)
	var rows := {}
	for stamp: Array in setup.edits:
		if stamp.size() == 5:
			for row_y: int in range(int(stamp[1]),int(stamp[1])+int(stamp[3])):
				if not rows.has(row_y):
					var blank := PackedInt32Array()
					blank.resize(size.x)
					rows[row_y] = blank
				var box_row: PackedInt32Array = rows[row_y]
				for column: int in range(int(stamp[0]),int(stamp[0])+int(stamp[2])): box_row[column] = int(stamp[4])
			continue
		var x := int(stamp[0])
		var y := int(stamp[1])
		var radius := int(stamp[2])
		for dy: int in range(maxi(-radius,-y),mini(radius,size.y-1-y)+1):
			var half := floori(sqrt(radius*radius-dy*dy))
			var row_y := y+dy
			if not rows.has(row_y):
				var empty := PackedInt32Array()
				empty.resize(size.x)
				rows[row_y] = empty
			var row: PackedInt32Array = rows[row_y]
			for column: int in range(maxi(0,x-half),mini(size.x,x+half+1)):
				row[column] = int(stamp[3])
	# A run identical (start, width, material) to one ending on the previous
	# row extends that rectangle downward, so painted boxes cost one record.
	# The rectangles never overlap; they cover exactly the painted cells.
	var runs := []
	var open := {}
	var row_keys := rows.keys()
	row_keys.sort()
	for y: int in row_keys:
		var row: PackedInt32Array = rows[y]
		var x := 0
		while x < size.x:
			var start := x
			var mat := int(row[x])
			while x < size.x and row[x] == mat: x += 1
			if mat == 0: continue
			var key := Vector3i(start,x-start,mat)
			var index: int = open.get(key,-1)
			if index >= 0 and int(runs[index+1])+int(runs[index+3]) == y:
				runs[index+3] = int(runs[index+3])+1
				continue
			if runs.size() >= MAX_RUNS*5: return {"error":"Starting terrain exceeds the %d-rectangle construction budget." % MAX_RUNS}
			open[key] = runs.size()
			runs.append_array([start,y,x-start,1,mat])
	return {"runs":runs}


# The same starting cells as box stamps of the merged rectangles: erased and
# overpainted strokes disappear (Erase runs are never recorded).
static func compact_edits(setup: Dictionary) -> Dictionary:
	var result := rectangles(setup)
	if result.has("error"): return result
	return {"edits":edits_from_runs(result.runs)}

static func edits_from_runs(runs: Array) -> Array:
	var edits := []
	for i: int in range(0, runs.size(), 5):
		edits.append([int(runs[i]), int(runs[i+1]), int(runs[i+2]), int(runs[i+3]), int(runs[i+4])])
	return edits

static func _path(label: String) -> String:
	if label.is_empty() or label.length() > 48:
		return ""
	for character: String in label:
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_":
			return ""
	return DIRECTORY + "/setup-" + label + ".json"

# Version the transported paint, not the live actor/terrain document. Unmarked
# files used eight bits each for material and finish. IDs such as 256 have
# different meanings in these two encodings, so never infer a version by value.
const PAINT_VERSION := 2

# Sorting a whole start recursively would reorder a Places catalogue. Later declarations may extend earlier ones.
static func sort_save_keys(setup: Dictionary) -> bool:
	return not setup.get(GEN_PLACES,{}).get("places",{}).has("catalogue")


static func for_save(setup: Dictionary) -> Dictionary:
	return setup.merged({"paint_version":PAINT_VERSION})


# Only call on private decoded data. Convert an old box or disc before ordinary
# validation, without narrowing malformed JSON floats or silently clearing bits.
static func upgrade_stamps(rows: Variant) -> bool:
	if not rows is Array: return false
	for row: Variant in rows:
		if not row is Array or row.size() not in [4,5] or not _integer(row[-1],0,65535): return false
		var old := int(row[-1])
		if (old & 255) > 253: return false
		row[-1] = CyberMaterialFinish.from_legacy(old)
	return true


static func upgrade_regions(regions: Variant) -> bool:
	if not regions is Array: return false
	for region: Variant in regions:
		if not region is Dictionary or not upgrade_stamps(region.get("owned")): return false
	return true


# A liquid policy names the material catalogue it was written against, and the
# native decoder refuses any other: strictly, and it stays that way. Catalogues
# that only gained solid stock have the same sixteen liquids, families and
# variants, so an authored start from one of these builds means today exactly
# what it meant then. Renew the name on the parsed copy; every assignment and
# parameter after it is still validated natively. Never add a build here whose
# liquid rows (kLiquidRows) differ. Runtime packets do not come this way.
# Materials in the catalogue: catalogue digest + capability digest.
const SAME_LIQUIDS := {
	167:"762f1f670e865afb14fbe1bb3d39a6d2a3935b66c4748f5845ee124d576de9b8ed3dfdf861a2ab721bb329851eac2dbd1a9f88b0d2097b87beeaeab2e7368c14",
	186:"44002c6d34f00228158d7b20bf39b7770c460d1ece62ab598a2fc085ff746cfa3b25b913130802fa005eb33db1cd9c8a15d1cddb7d14f995886b3bbf5f9c0216",
	198:"ad715dd45c3dd077246dbea723fb7d0e657bd56ec619ebc309ce0701177a257dc957ecf90e193e0ca861a52290630c7bcbdebf74f0bbe7d240f00ac8d3a02f92",
	235:"008bbca36b6a1276b3835f2ce86786931c811ccd8f227cabe7c130960e2f335d8954ae3b85006c07509ba7caa6f264bb62449e5c0865f920da17d2e2265f1d43",
	238:"12b73b66d44dfd357e94b12575279341b16d1d778026c84702c5524a3697d633d691892f5608600b276b21d26ccd279b12b1e8a2db4a4782df65d7f134a7602f",
	255:"c0f86e7e9efebaee3f1fc95fae69e6542b0f948f5a5f9f098123e3f41614b2e0bcfcac9e516cfeaaa6694f4b622b787fdb2d67b35e2932f8a85f45e7e53df911",
	302:"f84fe7e74557d002237092e3c89a97e789613df2ed8001b7c89854b48d6cf83f8f36add3c885184f4fc65eef733b324c25714b71a8133283d52122e200c54b4c",
	310:"1923708b3f19322650cc3786108a0329da35e7c387a25253052775d3608d4e26f9492991b9feb9fa523d9c9508b892faa8d25fce344acb533581745c5f15d976",
	318:"8d4ae215da885faf9c0ddefad1d2ec37d90112945b59b0331e294bb00e8c3e6b37d296a3f35adc86a1b8dcea179024a6b0440126b54e0a7ffff85820e8cc51b2",
}

static func renew_liquids(policy: Variant) -> void:
	if not policy is Array or policy.size() < 19 or not ClassDB.class_exists(&"CyberDemoBridge"): return
	var named := ""
	for i: int in range(3,19):
		if not _integer(policy[i],-2147483648,2147483647): return
		named += "%08x" % (int(policy[i]) & 0xffffffff)
	if named not in SAME_LIQUIDS.values(): return
	var now: PackedInt32Array = ClassDB.instantiate(&"CyberDemoBridge").default_liquid_policy()
	for i: int in range(3,19): policy[i] = now[i]


# At every file boundary, consume the discriminator once on the parsed copy.
# Only paint values carry finishes. Source selectors, art part IDs and actor
# metadata already contain material IDs and retain their original meanings.
static func decode_start(setup: Variant) -> String:
	if not setup is Dictionary: return "Missing starting setup."
	if setup.has("paint_version"):
		if not _integer(setup.paint_version,PAINT_VERSION,PAINT_VERSION):
			return "Unsupported starting paint encoding."
		setup.erase("paint_version")
	elif not upgrade_stamps(setup.get("edits")) or not upgrade_regions(setup.get("gen_regions",[])):
		return "Invalid legacy paint data."
	renew_liquids(setup.get("liquid_policy"))
	return validate(setup)


static func write_named(label: String, setup: Dictionary) -> String:
	var path := _path(label)
	if path.is_empty():
		return "Use 1–48 letters, digits, underscores or hyphens for the setup name."
	var error := validate(setup)
	if not error.is_empty():
		return error
	# Preserve fractional authored placement through ordinary Save and fresh reopen.
	var content := JSON.stringify(for_save(setup), "", sort_save_keys(setup), true)
	if content.to_utf8_buffer().size() > BYTE_LIMIT:
		return "Setup exceeds the file budget."
	if DirAccess.make_dir_recursive_absolute(DIRECTORY) != OK:
		return "Cannot create the setup directory."
	return str(FileTransaction.write_text(path, content, BYTE_LIMIT).error)


# All three authored formats use this after strict Setup.validate, so an
# optional control block has the same numeric types after ordinary, generated
# or material-baseline Save/Load. This never restores a live command or lease.
static func canonical_actor_numbers(actor: Dictionary) -> void:
	actor.id = int(actor.id)
	# Scene placement and the physical owner use Vector2 coordinates. JSON
	# text need not round-trip a promoted Vector2 component's double bits.
	# Restore the exact coordinate the canvas and physics use, without
	# quantising independent parameters such as the authored angle.
	var spawn := point(actor.spawn)
	actor.spawn = [spawn.x,spawn.y]
	if actor.has("control"):
		for key: String in ["version","decision_ticks","usable_index"]:
			actor.control[key] = int(actor.control[key])
		if actor.control.has("ambient"):
			actor.control.ambient = ActorCatalog.AmbientProfile.canonicalize(actor.control.ambient)


static func canonical_route_numbers(setup: Dictionary) -> void:
	# Call only after validation. JSON decodes whole numbers as floats.
	if setup.has(FINISH_REGION):
		setup[FINISH_REGION] = Array(PackedInt32Array(setup[FINISH_REGION]))
	for event: Dictionary in setup.get(ROUTE_EVENTS,[]):
		event.actor = int(event.actor)
		event.target = int(event.target)
		event.region = Array(PackedInt32Array(event.region))


static func read_named(label: String) -> Dictionary:
	var path := _path(label)
	if path.is_empty():
		return {"error":"Invalid setup name."}
	return read_path(path)


# Decode the same authored format from an explicitly selected transport path.
# All size, format, integrity and source validation below is shared with Save/Load.
static func read_path(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error":"Named setup could not be opened."}
	if file.get_length() > BYTE_LIMIT:
		return {"error":"Setup exceeds the file budget."}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {"error":"Invalid setup JSON at line %d." % parser.get_error_line()}
	var reason := decode_start(parser.data)
	if not reason.is_empty(): return {"error":reason}
	return {"setup":canonical_start(parser.data)}


# All save envelopes carry Setup-v2. Restore authored integer identities
# in place only after strict validation of the decoded JSON.
static func canonical_start(setup_data: Dictionary) -> Dictionary:
	if setup_data.has(LOOKS_KEY): setup_data[LOOKS_KEY] = int(setup_data[LOOKS_KEY])
	if setup_data.has("deckwalker"): Deckwalker.canonical(setup_data.deckwalker)
	if setup_data.has("structures"): Structures.canonical(setup_data.structures)
	for key: String in ["version","next_id","selected","rule_radius","material","brush"]:
		setup_data[key] = int(setup_data[key])
	for key: String in ["extent","source","liquid_policy"]:
		setup_data[key] = Array(PackedInt32Array(setup_data[key]))
	if setup_data.has("start_pilot"): setup_data.start_pilot = int(setup_data.start_pilot)
	canonical_route_numbers(setup_data)
	if setup_data.has(GEN_PLACES): setup_data[GEN_PLACES] = load("res://scripts/gen_places.gd").canonical(setup_data[GEN_PLACES])
	if setup_data.has("assemblies"): load("res://scripts/worldsmith/groups.gd").canonical(setup_data.assemblies)
	for receipt: Dictionary in setup_data.get("art_receipts",[]):
		preload("res://scripts/workbench_art_record.gd").canonical(receipt)
	canonical_gen_regions(setup_data.get("gen_regions",[]))
	for row: Dictionary in setup_data.get(SURVEYS,[]):
		for key: String in ["material","change","ink"]: row[key] = int(row[key])
		for key: String in ["region","gate"]: row[key] = Array(PackedInt32Array(row[key]))
	for i: int in setup_data.edits.size():
		setup_data.edits[i] = Array(PackedInt32Array(setup_data.edits[i]))
	for a: Dictionary in setup_data.actors:
		canonical_actor_numbers(a)
	if setup_data.has(EQUIPMENT_KEY):
		setup_data[EQUIPMENT_KEY] = Equipment.canonical(setup_data[EQUIPMENT_KEY])
	if setup_data.has("ambient_authoring"):
		setup_data["ambient_authoring"] = AmbientAuthoring.canonicalize(setup_data.ambient_authoring)
	if setup_data.has(Pixelboats.KEY): setup_data[Pixelboats.KEY] = Pixelboats.canonicalize(setup_data[Pixelboats.KEY])
	return setup_data
