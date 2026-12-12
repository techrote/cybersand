extends RefCounted

## Exact source transform for the separately qualified material-domain experiment.
## The only removed bodies are called exclusively for the registered material-ID
## interval. All legacy flair arms, uniforms, call arguments, arithmetic, neighbour
## samples and current/previous selection remain byte-for-byte unchanged.
## A domain certificate must cover both complete sampled material planes. This
## source helper alone is never authority to bind its result to live resources.
const SOURCE_SHA256 := "919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396"
const MASK_BYTES := 32
const FAMILY_COUNT := 5
const FAMILIES := [
	[81, 131, "apply_building_finish"],
	[132, 149, "apply_exotic_material_finish"],
	[150, 160, "apply_living_material_finish"],
	[161, 166, "apply_laboratory_finish"],
	[167, 197, "apply_megaflora_finish"],
]
const BODY_REPLACEMENT := "{\n\t// Complete current/previous material-domain proof excludes this call.\n\treturn colour;\n}"


static func selection_policy(environment: String) -> String:
	# Default candidate uses only the two actually observed cold constructions:
	# ordinary Workbench31 and botanical/laboratory7. This is not admission.
	# The named 010 evaluator additionally selects its qualified building30 arm;
	# it does not promote that arm into the retained empty-environment default.
	# Explicit1 keeps the broader31-program diagnostic;0/other values refuse.
	if environment.is_empty(): return "measured"
	if environment == "baseline010": return "baseline010"
	if environment == "baseline010-conservative": return "baseline010-conservative"
	if environment == "baseline010-compact": return "baseline010-compact"
	if environment == "baseline010-compact-v2": return "baseline010-compact-v2"
	return "all" if environment == "1" else "off"


static func policy_allows(policy: String, absent: int) -> bool:
	if policy == "measured": return absent == 31 or absent == 7
	if policy == "baseline010": return absent == 31 or absent == 30 or absent == 7
	if policy == "baseline010-conservative": return absent == 31 or absent == 30 or absent == 7
	if policy == "baseline010-compact": return absent == 31 or absent == 30 or absent == 7
	if policy == "baseline010-compact-v2": return absent == 31 or absent == 30 or absent == 7
	# Retain a narrow explicit comparison policy for the regional diagnostic.
	if policy == "startup": return absent == (1 << FAMILY_COUNT) - 1
	return policy == "all" and absent > 0 and absent < (1 << FAMILY_COUNT)


static func program_absent_families(policy: String, exact_absent: int) -> int:
	if not policy_allows(policy, exact_absent): return 0
	# This explicit evaluator keeps the existing building-capable program for
	# ordinary and building-only worlds. It never removes an unproved family:
	# selected bits are a subset of the exact complete current/previous mask.
	# The shader text and all earlier policies remain unchanged.
	if policy in ["baseline010-conservative", "baseline010-compact", "baseline010-compact-v2"] and exact_absent == 31: return 30
	return exact_absent


static func program_construction(policy: String, absent: int) -> String:
	# A separate constructor retains every original program and policy. Only
	# selected30 proves all four local-finish families absent for this rewrite.
	if policy == "baseline010-compact-v2" and absent == 30: return "compact-v2"
	return "compact-v1" if policy == "baseline010-compact" and absent == 30 else ""


static func union(current: PackedByteArray, previous: PackedByteArray) -> PackedByteArray:
	if current.size() != MASK_BYTES or previous.size() != MASK_BYTES:
		return PackedByteArray()
	var result := PackedByteArray()
	result.resize(MASK_BYTES)
	for index: int in range(MASK_BYTES): result[index] = current[index] | previous[index]
	# The original fragment shades Empty outside the fitted view, and Water's
	# presentation projection can select Empty without storing it in either plane.
	result[0] |= 1
	return result


static func absent_families(domain: PackedByteArray) -> int:
	if domain.size() != MASK_BYTES: return 0
	var result := 0
	for family: int in range(FAMILY_COUNT):
		var absent := true
		for id: int in range(FAMILIES[family][0], FAMILIES[family][1] + 1):
			if domain[id >> 3] & (1 << (id & 7)):
				absent = false
				break
		if absent: result |= 1 << family
	return result


static func body_range(code: String, function: String) -> Vector2i:
	# The digest below seals the entire canonical source, including this grammar.
	# No unreviewed custom source is parsed or transformed. Track comments anyway
	# so a brace in an explanatory comment cannot become a transform boundary.
	var signature := "vec4 " + function + "("
	var start := code.find(signature)
	if start < 0 or code.find(signature, start + 1) >= 0: return Vector2i(-1, -1)
	var first := code.find("{", start)
	if first < 0: return Vector2i(-1, -1)
	var depth := 0
	var line_comment := false
	var block_comment := false
	var index := first
	while index < code.length():
		var c := code[index]
		var following := code[index + 1] if index + 1 < code.length() else ""
		if line_comment:
			if c == "\n": line_comment = false
		elif block_comment:
			if c == "*" and following == "/":
				block_comment = false
				index += 1
		elif c == "/" and following == "/":
			line_comment = true
			index += 1
		elif c == "/" and following == "*":
			block_comment = true
			index += 1
		elif c == "{":
			depth += 1
		elif c == "}":
			depth -= 1
			if depth == 0: return Vector2i(first, index + 1)
		index += 1
	return Vector2i(-1, -1)


static func transform(code: String, absent: int) -> String:
	if absent <= 0 or absent >= (1 << FAMILY_COUNT) or code.sha256_text() != SOURCE_SHA256:
		return ""
	var ranges: Array[Vector2i] = []
	for family: int in range(FAMILY_COUNT):
		if absent & (1 << family):
			var found := body_range(code, FAMILIES[family][2])
			if found.x < 0 or found.y <= found.x: return ""
			ranges.append(found)
	# Families are registered in their actual source order. Replace from the end
	# so every untouched byte retains its original identity and expression order.
	var result := code
	for index: int in range(ranges.size() - 1, -1, -1):
		var found := ranges[index]
		result = result.substr(0, found.x) + BODY_REPLACEMENT + result.substr(found.y)
	return result
