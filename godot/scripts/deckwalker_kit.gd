extends RefCounted

# A bounded rack of heads on the existing permanent ACT-005 chassis. The rack
# never owns a body, charge, cooldown, processor stock or cellular command.
const Catalog = preload("res://scripts/usable_catalog.gd")
const Stock = preload("res://scripts/industry_stock.gd")
const LIMIT := 6
const MIN_POWER := 0.1


static func defaults() -> Dictionary:
	return {"items":["rotary_borer", "water_lance", "sticky_delay_charge", "stone_grinder"], "power":0.85}


static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 2 or not value.get("items") is Array \
			or value.items.size() > LIMIT or not (value.get("power") is float or value.get("power") is int) \
			or not is_finite(float(value.power)) or float(value.power) < MIN_POWER or float(value.power) > 1.0:
		return false
	var seen := {}
	for head: Variant in value.items:
		if not head is String or not Catalog.has_usable(StringName(head)) or seen.has(head):
			return false
		seen[head] = true
	return true


static func first_index(value: Dictionary) -> int:
	return Catalog.index_for(StringName(value.items.front())) if not value.items.is_empty() else -1


static func configure(session, slot: int, value: Dictionary, industry: Dictionary = {}) -> bool:
	if not valid(value) or session == null or slot < 0 or slot >= session._equipment.size():
		return false
	var heads := PackedInt32Array()
	for head: String in value.items:
		heads.append(Catalog.index_for(StringName(head)))
	var start := {}
	if not industry.is_empty():
		if not industry.has_all(["tools","machines"]): return false
		start = {"tools":industry.tools,"machines":industry.machines}
	return session._equipment[slot].install_rack(heads, float(value.power), start)


static func extend(action: Dictionary, cycle: bool, interact: bool, stick: Vector2) -> void:
	if not action.has("equipment"): return
	# Do not steer a rig's motor when aiming its head using the right stick.
	if stick.length_squared() > 0.09: action.equipment.aim = stick.normalized()
	action.equipment.cycle = cycle
	action.equipment.interact = interact


static func hint(index: int, active: Dictionary = {}, stock: Dictionary = {}) -> String:
	var item := Catalog.entry(index) if active.is_empty() else active
	if item.is_empty(): return "Empty mount. Nearby devices still work."
	var usage := ""
	match item.category:
		Catalog.CATEGORY_TOOL:
			usage = "Hold to repeat · Alternate pulses at 35%"
		Catalog.CATEGORY_PROJECTILE:
			usage = "Tap to launch"
			if item.id in [&"sticky_delay_charge", &"timer_airburst", &"oil_igniter"]:
				usage += " · Alternate fires the oldest armed payload"
		Catalog.CATEGORY_OBJECT:
			usage = "Use, then step clear while it settles. Recover within 8 cells."
			usage += "\nCyan in → amber out · "
			if stock.get("devices",true): usage += "%d cycles · %ds" % [item.stock, item.lifetime]
			elif Stock.batch_limited(stock,item.id): usage += "%d sealed pulses" % item.stock
			else: usage += "continuous"
	var effect := str(item.description)
	if not active.is_empty():
		effect = item.name
		if item.has("collect"): effect += " · Collect" if item.collect else " · Sink"
		for key: String in ["material","filter","replacement"]:
			if item.get(key,0) > 0:
				effect += (" → " if key == "replacement" else " · ") + str(Stock.MATERIALS.get(item[key],""))
		effect += " ·"
	var cost := "%.2f charge" % item.cost if stock.get("charge",true) else "Free"
	return "%s %s\n%s · %.2fs cooldown" % [effect, usage, cost, item.cooldown]


static func inspect(item: Dictionary, handling: Dictionary) -> String:
	if not item.has("rack"): return ""
	var controls := PackedStringArray()
	for key: String in ["cycle","trigger","alternate","drop","attach","interact"]:
		var binding := OS.get_keycode_string(handling.bindings[key])
		controls.append("%s %s" % [binding, key.capitalize() if key != "attach" else "Recover"])
	var names := PackedStringArray()
	for head: int in item.rack: names.append(item.name if head == item.usable_index else Catalog.name_for(head))
	var detail := hint(item.usable_index,item.get("industry",{}),item.get("stock",{}))
	return "%s\n%s\n%s\n%s" % ["  ·  ".join(controls), " / ".join(names), detail,
		"Power %d%% · %s" % [roundi(item.power * 100.0), item.last_result.replace("_"," ")]]


static func summary(item: Dictionary) -> String:
	if item.is_empty() or not item.has("rack"): return ""
	var context: Dictionary = item.get("interaction", {})
	var nearby := ""
	if not context.is_empty():
		nearby = " · " + str(context.label)
	var label := str(item.name)
	if item.rack.size() > 1:
		label = "%d/%d %s" % [item.rack.find(item.usable_index) + 1, item.rack.size(), label]
	var detail := str(item.last_result).replace("_"," ")
	var stock: Dictionary = item.get("stock",{})
	var batches := Stock.batch_limited(stock,item.get("usable_id",""))
	if item.get("jam",0.0) > 0.0:
		detail = "jam %.2fs" % item.jam
	elif item.pending:
		detail = "pending"
	elif item.state == "deployed" and item.processor_state.has("stock"):
		var device: Dictionary = item.processor_state
		detail = str(device.state)
		if batches: detail += " · %d left" % device.stock
		if stock.get("devices",true): detail += " · %ds" % ceili(maxf(0, device.lifetime - device.age))
	elif item.deploy_intent:
		detail = "settling · step clear"
	elif item.state == "fixed" and item.last_result == "blocked_port":
		detail = "blocked port · step back and retry"
	elif item.released:
		detail += " · recover" if item.reattach_ready else " · grip %.0f/8" % item.reattach_distance
	elif item.cooldown > 0.001:
		detail = "%.2fs" % item.cooldown
	elif not item.clearance and item.usable_index >= 0:
		detail = "muzzle blocked"
	elif item.ready and detail in ["equipped","cooldown","applied","launched","cancelled","resource","equipped release to arm","reattached release to arm"]:
		detail = "ready"
	if not item.released and batches and item.processor_state.has("stock"):
		detail += " · %d left" % item.processor_state.stock
	var battery := "%.0f%%" % item.charge
	if not stock.get("charge",true): battery = "free"
	elif stock.get("capacity",100) != 100: battery = "%.0f/%d" % [item.charge,stock.capacity]
	if not stock.get("in_flight",{}).is_empty(): detail += " · cargo in flight"
	return "%s · %s · %s%s" % [label, battery, detail, nearby]
