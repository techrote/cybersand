extends RefCounted

# A regular Equipment Lab recipe. All six heads keep their catalogue ID, body
# and stock rules. This is used when constructing a new start, never on pilot
# handoff, pickup, course checkpoint or recovery.
const Industry = preload("res://scripts/industry_start.gd")
const Kit = preload("res://scripts/deckwalker_kit.gd")


static func equip(deck: Dictionary, runner: Dictionary) -> void:
	if not deck.has("industry"): deck.industry = Industry.fresh()
	var tools := Industry.Heads.defaults()
	tools.mode = "finite"
	tools.stock.recharge = 2.0
	tools.stock.hold = 384
	tools.stock.start = {"3":108,"30":84,"28":90,"27":6}
	tools.heads = {
		"water_capsule":{"name":"Deluge pod","speed":176,"gravity":44,"radius":2,
			"cooldown":0.31,"cost":3,"damage":14,"recoil":0.8,"pitch":1.35},
		"cement_blob":{"name":"Mortar sling","speed":132,"gravity":86,"radius":2,
			"cooldown":0.46,"cost":5,"damage":22,"recoil":1.25,"pitch":0.73},
		"impact_slug":{"name":"Knuckle driver","ttl":0.23,"speed":99,"radius":2,
			"cooldown":0.44,"cost":7,"damage":36,"recoil":1.5,"pitch":0.58},
		"line_cutter":{"name":"Seam laser","range":74,"limit":5,"cooldown":0.11,
			"cost":0.9,"recoil":0.1,"pitch":1.6,"aim_speed":1.4},
		"rotary_borer":{"name":"Salvage auger","range":26,"radius":3,"limit":26,
			"cooldown":0.15,"cost":0.9,"collect":1},
		"liquid_drain":{"name":"Bilge siphon","range":42,"radius":5,"limit":60,
			"cooldown":0.12,"cost":0.6,"collect":1},
	}
	deck.industry.tools = Industry.Heads.canonical(tools)
	deck.industry.hits = true
	deck.kit = {"power":1.0,"items":tools.heads.keys()}
	runner.control.usable_index = Kit.first_index(deck.kit)
