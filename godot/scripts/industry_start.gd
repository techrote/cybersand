extends RefCounted

# One authored configuration, enrolled on the stable runner in Deckwalker.
# Older v1 starts omit this block entirely. Runtime store, grips and receipts
# never become a new stock allowance through Save start.
const Heads = preload("res://scripts/industry_heads.gd")
const Layout = preload("res://scripts/industry_machine_layout.gd")
const Grip = preload("res://scripts/industry_grip.gd")


static func fresh() -> Dictionary:
	return {"version":1,"tools":Heads.defaults(),"machines":Layout.fresh(),"grip":Grip.stock(),"hits":false}


static func problem(value: Variant, extent: Vector2i) -> String:
	if not value is Dictionary or value.size()!=5 or not value.has_all(fresh().keys()) \
			or not Heads.Stock.number(value.version,1,1) or not value.hits is bool:
		return "Unsupported Industry start."
	var error := Heads.problem(value.tools)
	if error.is_empty(): error = Grip.problem(value.grip)
	if error.is_empty(): error = Layout.problem(value.machines,extent)
	return error


static func canonical(value: Dictionary) -> void:
	value.version = 1
	value.tools = Heads.canonical(value.tools)
	value.machines = Layout.canonical(value.machines)
	value.grip = Grip.canonical(value.grip)

