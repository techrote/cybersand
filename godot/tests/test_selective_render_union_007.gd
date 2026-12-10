extends SceneTree
## Source and option custody only. Rendered equality is a separate control.
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
const Domain = preload("res://scripts/palette_material_domain_variant.gd")
const Vapour = preload("res://scripts/vapour_source_certificate.gd")
const Upload = preload("res://scripts/exact_material_upload.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
var checks := 0
var failures := 0

func _init() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("SELECTIVE_RENDER_007 FAILED: ",label)

func run() -> void:
	var requested: bool = Selector.water_neighbour_reuse_requested
	check(requested == (OS.get_environment("CYBERSAND_WATER_NEIGHBOUR_REUSE_006A") == "1"), "006A launch configuration is explicit")
	var upload = Upload.new()
	var certificate = Certificate.new()
	check(upload.enabled == (OS.get_environment("CYBERSAND_EXACT_MATERIAL_UPLOAD") == "1"), "standalone upload option is independent")
	check(certificate.exact_upload_enabled == upload.enabled, "domain and standalone upload use the same explicit option")
	check(Palette.code.sha256_text() == Domain.SOURCE_SHA256, "canonical domain registration exact")
	var previous_domains: Array[Shader] = []
	var source_text := Palette.code
	for enabled: bool in [false,true,false]:
		Selector.water_neighbour_reuse_requested = enabled
		for prior: Shader in previous_domains:
			check(Selector.material_domain_identity(prior).is_empty(), "option change invalidates cached domain identity")
		previous_domains.clear()
		for driver: String in ["opengl3","opengl3_angle"]:
			for full: bool in [false,true]:
				var shader: Shader = Selector.full_history_for_driver(Palette,driver) if full else Selector.palette_for_driver(Palette,driver)
				var expected := source_text
				if driver == "opengl3_angle":
					expected = Selector.BOUNDED_CROSSFADE_DEFINE + (Selector.FULL_HISTORY_TRANSPORT_DEFINE if full else "") \
						+ (Selector.WATER_NEIGHBOUR_REUSE_DEFINE if enabled else "") + source_text
				check(shader.code == expected, "exact native/bounded/full-history source")
				check(Selector.source_shader(shader) == Palette, "canonical resource custody retained")
				var identity := Selector.provenance(shader)
				check(identity.source_bound, "selected programme provenance source-bound")
				check(identity.water_neighbour_reuse_006a == (enabled and driver == "opengl3_angle"), "effective 006A code identified")
				check(Vapour.new().palette_ignores_zero_history(shader), "exact palette vapour-zero registration")
		for mask: int in [31,7]:
			var shader := Selector.material_domain_for_driver(Palette,Selector.ANGLE_DRIVER_NAME,mask)
			var identity := Selector.material_domain_identity(shader)
			check(identity.get("absent_families",0) == mask, "both guarded measured domains remain available")
			check(identity.get("water_neighbour_reuse_006a") == enabled, "domain identity contains exact option")
			check(shader.code == Selector.BOUNDED_CROSSFADE_DEFINE \
				+ (Selector.WATER_NEIGHBOUR_REUSE_DEFINE if enabled else "") + Domain.transform(source_text,mask), "exact domain transformation and prefix")
			check(Vapour.new().palette_ignores_zero_history(shader), "guarded domain retains zero-history proof")
			shader.code += "\n// unowned variant mutation\n"
			check(Selector.material_domain_identity(shader).is_empty(), "edited domain source refuses")
			var restored := Selector.material_domain_for_driver(Palette,Selector.ANGLE_DRIVER_NAME,mask)
			check(restored != shader and not Selector.material_domain_identity(restored).is_empty(), "edited variant is replaced by exact programme")
			previous_domains.append(restored)
	var canonical: Shader = Palette
	canonical.code += "\n// canonical-source refusal control\n"
	for attempt: int in range(2):
		var altered := Selector.material_domain_for_driver(Palette,Selector.ANGLE_DRIVER_NAME,31)
		check(Selector.material_domain_identity(altered).is_empty(), "edited canonical source repeatedly refuses domain proof")
		check(not Vapour.new().palette_ignores_zero_history(altered), "edited canonical source repeatedly refuses zero-history proof")
	canonical.code = source_text
	Selector.water_neighbour_reuse_requested = requested
	upload.retire()
	certificate.retire()
	print("SELECTIVE_RENDER_007_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"palette_sha256":Palette.code.sha256_text(),"effective_launch_006a":requested,
		"scope":"exact source, option transition, both-history and guarded domain identities; no rendered or performance claim"}))
	quit(1 if failures else 0)
