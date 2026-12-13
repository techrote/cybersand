extends SceneTree

const Upload = preload("res://scripts/exact_material_upload.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Vapour = preload("res://scripts/vapour_source_certificate.gd")

var checks := 0
var failures := 0
var readbacks := 0
var callback_count := 0
var nested := false
var graphical := false


func _init() -> void:
	call_deferred("run")


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("EXACT_MATERIAL_UPLOAD_006C FAILED: ", message)


func plane(channels: int, variant: int = 0) -> Image:
	var data := PackedByteArray()
	for index: int in range(35):
		data.append([0, 1, 2, 3, 161][index % 5])
		if channels == 2: data.append((index * 17 + variant) % 256)
	if channels == 1: data[34] = 1 + variant
	return Image.create_from_data(7, 5, false, Image.FORMAT_RG8 if channels == 2 else Image.FORMAT_R8, data)


func pixels(value: ImageTexture, expected: Image, label: String) -> void:
	if not graphical: return
	RenderingServer.force_draw(false)
	var actual := value.get_image()
	readbacks += 1
	expect(actual != null and actual.get_size() == expected.get_size() \
		and actual.get_format() == expected.get_format() and actual.get_data() == expected.get_data(), label)


func _foreign_callback() -> void:
	callback_count += 1


func _nested_callback(value: ImageTexture, replacement: Image) -> void:
	if nested: return
	nested = true
	value.update(replacement)


func _try_reentrant(owner: RefCounted, value: ImageTexture, replacement: Image) -> void:
	if nested: return
	nested = true
	expect(not owner.publish(value, replacement), "nested owner publication is refused")


func test_owner(channels: int) -> void:
	var proof := Upload.new()
	proof.enabled = true
	var a := plane(channels)
	var b := plane(channels, 1)
	var current := proof.create_texture(a)
	var previous := proof.create_texture(b)
	expect(current != null and previous != null, "two owned histories R%d" % channels)
	expect(proof.create_texture(a) == null, "third history refused")
	var current_rid := current.get_rid()
	var previous_rid := previous.get_rid()
	expect(proof.publish(current, a), "same bytes accepted")
	expect(proof.last_update.exact_upload_reused and proof.last_update.submitted_bytes == 0,
		"exact same full bytes suppress only transfer")
	expect(current.get_rid() == current_rid and previous.get_rid() == previous_rid,
		"both backing identities remain")
	pixels(current, a, "unchanged current actual texture")
	pixels(previous, b, "different previous history remains")
	var expected := a.duplicate()
	expect(proof.publish(current, a), "same mutable source accepted")
	a.set_pixel(0, 0, Color(1, 1, 0))
	pixels(current, expected, "caller poison after reuse cannot change queued resource")
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"changed material/condition forces full transfer")
	pixels(current, a, "changed authoritative image actual texture")
	expect(proof.publish(current, a) and proof.last_update.exact_upload_reused,
		"fresh literal upload establishes next exact proof")
	current.changed.connect(_foreign_callback)
	var before := callback_count
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"foreign changed listener keeps literal upload")
	expect(callback_count == before + 1, "foreign listener receives original changed notification")
	current.changed.disconnect(_foreign_callback)
	current.property_list_changed.connect(_foreign_callback)
	before = callback_count
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"foreign property-list listener keeps literal upload")
	expect(callback_count == before + 1, "property-list notification is retained")
	current.property_list_changed.disconnect(_foreign_callback)
	var callback: Callable = proof._records[current.get_instance_id()].callback
	current.changed.disconnect(callback)
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused \
		and not proof.last_update.proof_accepted, "removed owner observer cannot retain exact proof")
	current.changed.connect(callback)
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"restored observer requires a fresh literal transfer")
	current.set_block_signals(true)
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused \
		and not proof.last_update.proof_accepted, "blocked signals cannot certify an unchanged backing")
	current.set_block_signals(false)
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"unblocked resource must regain proof literally")
	proof.enabled = false
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"explicit disabled path stays literal")
	proof.enabled = true
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"reenabled path requires a new private full-input proof")
	proof._engine_supported = false
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused \
		and proof.last_update.content_revision == 0, "unsupported engine keeps literal transfer and no new exact identity")
	proof._engine_supported = Upload.engine_is_supported()
	current.update(b)
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"foreign update invalidates exact identity even when shape/RID survive")
	pixels(current, a, "foreign update repaired through literal authority")
	var nested_callback := _nested_callback.bind(current, b)
	nested = false
	current.changed.connect(nested_callback)
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused \
		and not proof.last_update.proof_accepted, "nested mutation poisons proof")
	current.changed.disconnect(nested_callback)
	expect(proof.publish(current, a) and not proof.last_update.exact_upload_reused,
		"nested proof cannot admit next reuse")
	pixels(current, a, "nested mutation repaired by subsequent literal transfer")
	var owner_callback := _try_reentrant.bind(proof, current, b)
	nested = false
	current.changed.connect(owner_callback)
	proof.publish(current, a)
	expect(not proof.last_update.proof_accepted, "owner reentry poisons outer proof")
	current.changed.disconnect(owner_callback)
	var foreign := ImageTexture.create_from_image(a)
	expect(not proof.publish(foreign, a), "unowned resource refused")
	var wrong := Image.create(9, 5, false, a.get_format())
	expect(not proof.publish(current, wrong), "shape mismatch refused")
	proof.retire()
	expect(proof.status().retained_bytes == 0 and not proof.publish(current, a),
		"retirement releases bytes and rejects former resources")


func test_companion(channels: int) -> void:
	var proof := Upload.new()
	proof.enabled = true
	var companion := Vapour.new()
	var a := plane(channels)
	companion.classify_full(a, a.get_size(), true)
	var value := proof.create_texture(a, companion)
	expect(value != null and companion.certified_for(value, a), "initial vapour absence proof")
	for index: int in range(3):
		companion.classify_full(a, a.get_size(), true)
		expect(proof.publish(value, a, companion) and proof.last_update.exact_upload_reused \
			and companion.certified_for(value, a), "same source preserves fresh companion epochs %d" % index)
	a.set_pixel(0, 0, Color8(4, 10, 0))
	companion.classify_full(a, a.get_size(), true)
	expect(proof.publish(value, a, companion) and not proof.last_update.exact_upload_reused \
		and not companion.certified_for(value, a), "new vapour source revokes absence")
	pixels(value, a, "vapour-source transfer remains complete")
	companion.retire()
	proof.retire()


func test_domain(channels: int) -> void:
	var proof := Certificate.new()
	proof.exact_upload_enabled = true
	var a := plane(channels)
	var b := plane(channels, 1)
	var current := proof.create_texture(a)
	var previous := proof.create_texture(a)
	var identity := proof.pair_content_identity(current, previous)
	expect(not identity.is_empty() and identity.current == identity.previous,
		"identical full histories share exact content identity")
	var classified: int = proof.classified_bytes
	expect(proof.publish(previous, a) and proof.status().last_exact_upload_reused,
		"domain publication uses same exact transfer proof")
	expect(proof.classified_bytes == classified and proof.pair_content_identity(current, previous) == identity,
		"duplicate input retains exact domain/content without rescan")
	expect(proof.publish(previous, b) and not proof.status().last_exact_upload_reused,
		"different condition/full bytes force literal domain publication")
	var divergent := proof.pair_content_identity(current, previous)
	expect(not divergent.is_empty() and divergent.current != divergent.previous,
		"both divergent histories keep separate exact identities")
	pixels(current, a, "domain current exact readback")
	pixels(previous, b, "domain previous exact readback")
	previous.changed.connect(_foreign_callback)
	expect(proof.publish(previous, b) and not proof.status().last_exact_upload_reused,
		"unknown domain observer refuses duplicate transfer reuse")
	previous.changed.disconnect(_foreign_callback)
	previous.property_list_changed.connect(_foreign_callback)
	expect(proof.publish(previous, b) and not proof.status().last_exact_upload_reused,
		"unknown domain property-list observer takes literal transfer")
	previous.property_list_changed.disconnect(_foreign_callback)
	var reentrant_callback := _try_reentrant.bind(proof, previous, a)
	nested = false
	previous.property_list_changed.connect(reentrant_callback)
	expect(proof.publish(previous, b) and not proof.status().last_exact_upload_reused \
		and proof.pair_content_identity(current, previous).is_empty(),
		"domain property-list reentry poisons outer identity before changed notification")
	previous.property_list_changed.disconnect(reentrant_callback)
	expect(proof.publish(previous, b) and not proof.status().last_exact_upload_reused,
		"domain reentry requires a fresh literal proof")
	previous.update(a)
	expect(proof.pair_content_identity(current, previous).is_empty(),
		"foreign update synchronously revokes content identity")
	expect(proof.publish(previous, b), "restore complete domain before retirement adversary")
	previous.changed.connect(proof.retire)
	expect(proof.publish(previous, b) and not proof.status().last_exact_upload_reused \
		and proof.pair_content_identity(current, previous).is_empty(),
		"retirement inside literal callback cannot admit a retired exact proof")
	previous.changed.disconnect(proof.retire)
	expect(not proof.publish(previous, b), "retired owner refuses later publication")
	expect(proof.pair_content_identity(current, previous).is_empty(), "retired content cannot be reused")


func run() -> void:
	graphical = DisplayServer.get_name() != "headless"
	expect(Upload.engine_is_supported(), "inspected exact Godot 4.7 engine required for reuse controls")
	var native_domain := ClassDB.class_exists("CyberNativeCellWorld") \
		and ClassDB.class_has_method("CyberNativeCellWorld", "presentation_material_domain")
	expect(native_domain, "pinned native classifier required for complete domain controls")
	for channels: int in [1, 2]:
		test_owner(channels)
		test_companion(channels)
		if native_domain: test_domain(channels)
	print("EXACT_MATERIAL_UPLOAD_006C_RESULT ", JSON.stringify({"checks":checks,"failures":failures,
		"engine":Engine.get_version_info(),"backend":RenderingServer.get_current_rendering_driver_name(),
		"graphical":graphical,"actual_texture_readbacks":readbacks,"native_domain":native_domain,
		"scope":"additive resource and exact-input controls; not whole-application performance"}))
	quit(1 if failures else 0)
