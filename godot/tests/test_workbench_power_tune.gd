extends "res://tests/test_workbench_demolition.gd"

# Overpowered setups. They are an actor's own saved option and change nothing
# else; and the core carry is decided by driving. The same Scout on the same
# rubble bridge brings the core over at a crawl and throws it off when floored.
const Tune = preload("res://scripts/workbench_power_tune.gd")
const Setup2 = preload("res://scripts/workbench_setup.gd")
const SCOUT := "pixeltank_scout_virtual"

func scoped() -> void:
	for model: String in Tune.TRACKS.keys()+Tune.RIGS.keys():
		var stock: Dictionary = Setup2.ActorCatalog.definition(model)
		var before := var_to_str(stock)
		var hot := Tune.applied(stock)
		check(var_to_str(stock) == before and var_to_str(hot) != before,"tuning copies the definition / "+model)
		check(var_to_str(Setup2.ActorCatalog.definition(model)) == before,"the catalogue keeps the stock machine / "+model)
	var doc: Dictionary = Shift.build(Shift.read(),SCOUT,PackedInt32Array(ui.applied.liquid_policy))
	check(Setup2.validate(doc).is_empty() and doc.actors[0].options.tune == Tune.HOT,"a start carries its tune")
	check(Setup2.canonical_start(JSON.parse_string(JSON.stringify(doc))).actors[0].options.tune == Tune.HOT,"and keeps it through a saved file")
	doc.actors[0].options.tune = "hotter"
	check(not Setup2.validate(doc).is_empty(),"an unknown tune is refused")
	doc.actors[0].options.erase("tune")
	doc.actors[1].options["tune"] = Tune.HOT
	check(not Setup2.validate(doc).is_empty(),"a barrel has no tune")
	var plain: Dictionary = Shift.build(Shift.read(),SCOUT,PackedInt32Array(ui.applied.liquid_policy),false)
	check(not plain.actors[0].options.has("tune"),"stock power leaves the option out")

func aboard() -> bool:
	var away: Vector2 = shift._position(2)-shift._position(1)
	return absf(away.x) < 24.0 and away.y < -4.0 and away.y > -21.0

func steer(target: float, gentle: bool) -> bool:
	# The keys a player has, and nothing else.
	for i: int in 900:
		var state: Dictionary = ui.body_state(1)
		var off: float = target-state.position.x
		if absf(off) < 3.0 and absf(state.linear_velocity.x) < 1.5: break
		var want := signf(off) if absf(off) > absf(state.linear_velocity.x)*0.5 or off*state.linear_velocity.x < 0.0 else 0.0
		key(KEY_SHIFT,gentle or absf(off) < 70.0)
		key(KEY_D,want > 0.0)
		key(KEY_A,want < 0.0)
		if not await turns(1): return false
	for code: Key in [KEY_SHIFT,KEY_D,KEY_A]: key(code,false)
	return true

func carry(full: bool) -> bool:
	if not check(shift.start("core",SCOUT),"start core / "+str(ui.message)): return false
	if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get("shared_workbench") != null \
			and current_scene.shared_workbench.demolition.phase == Shift.Phase.READY and current_scene.shared_workbench.demolition.job.id == "core","site ready"): return false
	adopt(current_scene)
	key(KEY_D,true)
	if not await until(func() -> bool: return not host.paused,"first key drives"): return false
	if not await steer(388.0,false): return false
	for mark: Dictionary in shift.site.marks: if mark.id in ["link-a","link-b"]: check(shift.cut(Vector2i(int(mark.at[0]),int(mark.at[1]))),"cut "+str(mark.name))
	if not await turns(70) or not await steer(404.0,true): return false
	check(shift.cut(Vector2i(404,244)),"burn the shelf")
	if not await turns(70): return false
	if not check(aboard(),"the core dropped onto the deck"): return false
	if full:
		key(KEY_D,true)
		if not await turns(150): return false
		key(KEY_D,false)
		check(not aboard(),"flooring it throws the core")
		key(KEY_S,true)
		if not await turns(90): return false
		key(KEY_S,false)
		check(absf(wrapf(float(ui.body_state(1).rotation),-PI,PI)) < 0.6,"and the brake sets the machine back on its tracks")
	else:
		if not await steer(622.0,true) or not await turns(60): return false
		check(aboard() and shift.core_tick > 0 and shift.lift == "low","a careful driver brings it over the rubble bridge")
		check(int(shift.ridden.get(1,0)) > 60,"across a loose deck")
	return check(ctl.fault.is_empty() and ui.holds.recoveries == 0,"no hold")

# The road opens when both posts are cut and not before. The step lands a few
# cells short of the spill, and every machine bridges a dip that narrow.
func road() -> bool:
	var way: Dictionary = shift.site.ways.filter(func(row: Dictionary) -> bool: return row.id == "direct")[0]
	check(not shift.survey(way).open,"the road starts shut")
	for id: String in ["plug","step"]:
		var mark: Dictionary = shift.site.marks.filter(func(row: Dictionary) -> bool: return row.id == id)[0]
		check(ctl.cut(Vector2i(int(mark.at[0]),int(mark.at[1]))).get("accepted",false),"cut the "+id)
		if not await turns(150): return false
		check(bool(shift.survey(way).open) == (id == "step"),"after the %s / %s" % [id,shift.survey(way)])
	return true

# Landing on the roof costs time, not the run: either lean key brings it back.
func righted(model: String, fix: Key) -> bool:
	if not check(shift.start("road",model),"start "+model+" / "+str(ui.message)): return false
	if not await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get("shared_workbench") != null \
			and current_scene.shared_workbench.demolition.phase == Shift.Phase.READY and current_scene.shared_workbench.demolition.ride == model,"site ready"): return false
	adopt(current_scene)
	key(KEY_S,true)
	if not await until(func() -> bool: return not host.paused,"first key drives"): return false
	key(KEY_S,false)
	if not await turns(20): return false
	if model == "stuntbuggy" and not await road(): return false
	key(KEY_SPACE,true)
	if not await turns(26): return false
	key(KEY_SPACE,false)
	key(KEY_A,true)
	var over := false
	for i: int in 200:
		if not await turns(1): return false
		if absf(wrapf(float(ui.body_state(1).rotation),-PI,PI)) > 2.2: over = true; break
	key(KEY_A,false)
	if not check(over,model+" can be turned right over") or not await turns(120): return false
	key(fix,true)
	if not await turns(150): return false
	key(fix,false)
	if not await turns(60): return false
	return check(absf(wrapf(float(ui.body_state(1).rotation),-PI,PI)) < 0.5,"%s rights itself / %s" % [model,ui.body_state(1).rotation]) and check(ctl.fault.is_empty(),"no hold")

func exercise() -> bool:
	current_scene = host
	node_added.connect(focus)
	adopt(host)
	scoped()
	if not await carry(false) or not await carry(true): return false
	return await righted("stuntbuggy",KEY_A) and await righted("trialsbike",KEY_D)
