extends RefCounted

# Explicit, one-way authored-start import from published PR #814. The frozen
# profile below is an identity oracle only; all spawned bodies use today's
# catalog. Live voyage capsules and unknown definition identities are refused.
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Predecessor = preload("res://scripts/pixelboat_predecessor_814.gd")
const PREDECESSOR_COMMIT := "99a28299703b94bb4403b27c2cfcd88852e134f1"

static func predecessor_hash() -> String:
	return "wb-physical-v1:" + JSON.stringify(Catalog._json_value(Predecessor.definition()),"",true,true).sha256_text()

static func convert_authored_start(value: Variant) -> Dictionary:
	if not value is Dictionary or not value.get("actors") is Array:
		return {"error":"Import accepts an ordinary authored starting setup, never a live voyage."}
	var setup: Dictionary = value.duplicate(true)
	var known := predecessor_hash()
	var current := Catalog.definition_hash(str(Predecessor.ID))
	var converted := 0
	for item: Variant in setup.actors:
		if not item is Dictionary:
			return {"error":"Invalid authored actor in predecessor import."}
		if item.get("model") != str(Predecessor.ID): continue
		if item.get("hash") == known:
			item.hash = current
			converted += 1
		elif item.get("hash") != current:
			return {"error":"Unknown Pixelboats definition identity; predecessor import refused."}
	if converted == 0:
		return {"error":"No exact PR #814 Pixelboats authored definition was found."}
	var reason := Setup.validate(setup)
	if not reason.is_empty(): return {"error":reason}
	# Match ordinary authored-file numeric canonicalization only after the
	# complete current validation, including all five-body bounds and capacity.
	for key: String in ["version","next_id","selected","rule_radius","material","brush"]:
		setup[key] = int(setup[key])
	for key: String in ["extent","source","liquid_policy"]:
		setup[key] = Array(PackedInt32Array(setup[key]))
	for i: int in setup.edits.size():
		setup.edits[i] = Array(PackedInt32Array(setup.edits[i]))
	for actor: Dictionary in setup.actors:
		Setup.canonical_actor_numbers(actor)
	if setup.has(Setup.EQUIPMENT_KEY):
		setup[Setup.EQUIPMENT_KEY] = Setup.Equipment.canonical(setup[Setup.EQUIPMENT_KEY])
	if setup.has("ambient_authoring"):
		setup.ambient_authoring = Setup.AmbientAuthoring.canonicalize(setup.ambient_authoring)
	if setup.has(Setup.Pixelboats.KEY):
		setup[Setup.Pixelboats.KEY] = Setup.Pixelboats.canonicalize(setup[Setup.Pixelboats.KEY])
	return {"setup":setup,"converted_actors":converted}

static func read_named(label: String) -> Dictionary:
	var source_path := Setup._path(label)
	if source_path.is_empty(): return {"error":"Invalid predecessor setup name."}
	var file := FileAccess.open(source_path,FileAccess.READ)
	if file == null: return {"error":"Named predecessor authored start could not be opened."}
	if file.get_length()>Setup.BYTE_LIMIT:
		file.close()
		return {"error":"Setup exceeds the file budget."}
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK:
		return {"error":"Invalid authored setup JSON; live voyage capsules are not imported."}
	var result: Dictionary = convert_authored_start(parser.data)
	if result.has("error"): return result
	# Import never writes. Also choose a distinct, unused Save-start label so
	# the normal next Save cannot replace the source or an existing import.
	var base := label.left(32)+"-renaissance"
	var suggested := base
	for suffix: int in range(1,1001):
		if not FileAccess.file_exists(Setup._path(suggested)): break
		suggested = base+"-"+str(suffix)
	if Setup._path(suggested).is_empty() or FileAccess.file_exists(Setup._path(suggested)):
		return {"error":"No unused imported setup name is available."}
	result["suggested_name"] = suggested
	result["source_path"] = source_path
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	result["source_sha256"] = digest.finish().hex_encode()
	return result
