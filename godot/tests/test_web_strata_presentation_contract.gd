extends SceneTree

# Actual prepared surfaces and shader resources; no browser, GPU pixel or
# native-layer simulation claim. Existing handoff/opacity witnesses remain intact.
const Surface = preload("res://scripts/depth/depth_layer_surface.gd")
const Presentation = preload("res://scripts/depth/workbench_strata_presentation.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")

var checks := 0
var failures: Array[String] = []


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("WEB_STRATA_PRESENTATION_CONTRACT: " + label)


func _initialize() -> void:
	call_deferred("run")


func _check_exact_static_transport() -> void:
	var surface: SubViewport = Surface.new()
	check(surface.configure("exact", true, Vector2i(8,8), Vector2i(8,8)), "static transport fixture configured")
	var empty := PackedByteArray()
	empty.resize(8*8*2)
	var packet := {"layer_id":"exact","reset_generation":1,"layer_tick":0,
		"serial":1,"channels":2,"full_refresh":true,
		"rectangles":PackedInt32Array([0,0,8,8,0,16]),"cells":empty}
	check(surface.apply_packet(packet,true) and surface.accepted_packets == 1
		and surface.upload_count == 0 and surface.bake_requests == 1
		and surface.render_target_update_mode == SubViewport.UPDATE_ONCE,
		"initial byte-identical publication avoids upload but still requests the first bake")
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	packet.serial = 2
	check(surface.apply_packet(packet,true) and surface.accepted_packets == 2
		and surface.last_serial == 2 and surface.upload_count == 0 and surface.bake_requests == 1
		and surface.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"advanced identical publication preserves identity without rescheduling a completed bake")
	var changed: PackedByteArray = empty.duplicate()
	changed[1] = 179
	packet.serial = 3
	packet.cells = changed
	check(surface.apply_packet(packet,true) and surface.cell_image.get_data() == changed
		and surface.upload_count == 1 and surface.uploaded_bytes == changed.size()
		and surface.bake_requests == 2,
		"condition-only change is transported byte-exactly and requests a new bake")
	var painted: PackedByteArray = changed.duplicate()
	painted[2] = 131
	packet.serial = 4
	packet.cells = painted
	check(surface.apply_packet(packet,true) and surface.cell_image.get_data() == painted
		and surface.upload_count == 2 and surface.bake_requests == 3,
		"material edit transports exact bytes and requests a bake")
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	packet.serial = 5
	check(surface.apply_packet(packet,true) and surface.upload_count == 2
		and surface.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"identical material publication skips redundant transfer and bake")
	var stats: Dictionary = surface.web_static_transport_observation()
	check(stats.exact_full_packets == 5 and stats.exact_uploads_avoided == 3
		and stats.exact_bytes_avoided == 3*empty.size() and stats.full_uploads == 2,
		"exact transport observations distinguish submitted and avoided bytes")
	packet.serial = 4
	check(not surface.apply_packet(packet,true) and surface.last_serial == 5
		and surface.cell_image.get_data() == painted and surface.upload_count == 2,
		"original stale serial guard runs before the exact route")
	packet.reset_generation = 2
	packet.serial = 1
	check(surface.apply_packet(packet,true) and surface.reset_generation == 2
		and surface.last_serial == 1 and surface.upload_count == 2,
		"new admitted generation can reuse identical presentation bytes")
	packet.serial = 2
	packet.cells = empty
	check(surface.apply_packet(packet,true) and surface.cell_image.get_data() == empty
		and surface.upload_count == 3 and surface.bake_requests == 4,
		"clearing the painted plane performs the full exact update")
	# Generic/default desktop caller still submits the identical complete image.
	packet.serial = 3
	check(surface.apply_packet(packet) and surface.upload_count == 4 and surface.bake_requests == 5,
		"default transport retains the original full-upload and bake behavior")
	surface.free()


func _check_wide_and_finish() -> void:
	var certificate = preload("res://scripts/palette_material_domain_certificate.gd")
	var plane := Image.create_from_data(2, 1, false, Image.FORMAT_RGBA8,
		PackedByteArray([81, 150, 0, 197, 132, 161, 1, 0]))
	var mask: PackedByteArray = certificate.classify(plane, true)
	check(mask.size() == 32 and mask[10] & 2 and mask[16] & 16 and not mask[18] & 64
		and not mask[20] & 2 and not mask[24] & 32,
		"conservative scan retains low-byte aliases and skips condition and alpha")
	check(certificate.classify(plane).is_empty(), "desktop refuses unqualified RGBA8 classifier")
	var surface: CyberDepthLayerSurface = Surface.new()
	check(surface.configure("wide", true, Vector2i(8,8), Vector2i(8,8)), "wide fixture configured")
	var cells := PackedByteArray()
	cells.resize(8 * 8 * 4)
	cells[0] = 81
	cells[2] = 1
	var packet := {"layer_id":"wide","reset_generation":1,"layer_tick":0,"serial":1,
		"channels":4,"full_refresh":true,"rectangles":PackedInt32Array([0,0,8,8,0,32]),"cells":cells}
	check(surface.apply_packet(packet,true) and surface.cell_texture.get_format() == Image.FORMAT_RGBA8
		and surface.cell_image.get_data() == cells and surface.uploaded_bytes == 256,
		"wide input switches the private image and texture together")
	cells[2] = 0
	packet.serial = 2
	check(surface.apply_packet(packet,true) and surface.upload_count == 2 and surface.cell_image.get_data() == cells,
		"high-byte-only ID change cannot use the previous picture")
	var looks := PackedByteArray()
	looks.resize(64)
	looks[12] = 4
	packet.finish = looks
	packet.serial = 3
	check(surface.apply_packet(packet,true) and surface.upload_count == 2 and surface.bake_requests == 3
		and surface.finish_image.get_data() == looks, "finish-only addition rebakes without uploading cells")
	packet.serial = 4
	check(surface.apply_packet(packet,true) and surface.bake_requests == 3, "same finish reuses the baked surface")
	looks[12] = 3
	packet.serial = 5
	check(surface.apply_packet(packet,true) and surface.bake_requests == 4 and surface.finish_image.get_data() == looks,
		"finish-only edit cannot use stale finish texture")
	packet.erase("finish")
	packet.serial = 6
	check(surface.apply_packet(packet,true) and surface.bake_requests == 5 and surface.finish_image == null
		and surface._material.get_shader_parameter("finish_texture") == null, "finish removal rebakes and clears the sampler")
	surface.remove_sections(PackedInt32Array([0,0,1,1]))
	packet.serial = 7
	check(surface.cell_image.get_data()[0] == 0 and surface.apply_packet(packet,true)
		and surface.cell_image.get_data() == cells, "new packet restores a released section")
	var source := Shader.new()
	source.code = "shader_type canvas_item; void fragment() { vec4 colour=vec4(1.0); COLOR = colour; }"
	var wrapper := Selector.strata_opacity_for_shader(source)
	check(wrapper != null and Selector.strata_opacity_base(wrapper) == source
		and Selector.strata_opacity_for_shader(source) == wrapper, "bound shader has a reusable opacity wrapper")
	source.code += "\n// edit"
	check(Selector.strata_opacity_base(wrapper) == null, "source edit invalidates the cached wrapper")
	wrapper = Selector.strata_opacity_for_shader(source)
	wrapper.code += "\n// edit"
	check(Selector.strata_opacity_base(wrapper) == null, "wrapper edit invalidates the cached binding")
	surface.free()


func _check_independent_domain() -> void:
	var a: CyberDepthLayerSurface = Surface.new()
	var b: CyberDepthLayerSurface = Surface.new()
	check(a.configure("a",true,Vector2i(8,8),Vector2i(8,8),"opengl3_angle",true)
		and b.configure("b",true,Vector2i(8,8),Vector2i(8,8),"opengl3_angle",true), "independent Web surfaces configure")
	var bytes := PackedByteArray()
	bytes.resize(128)
	var p := {"layer_id":"a","reset_generation":1,"layer_tick":0,"serial":1,"channels":2,
		"full_refresh":true,"rectangles":PackedInt32Array([0,0,8,8,0,16]),"cells":bytes}
	check(a.apply_packet(p,true) and Selector.material_domain_identity(a._material.shader).get("absent_families",0) == 31,
		"empty native publication independently proves mask31")
	var other := p.duplicate()
	other.layer_id = "b"
	var building := bytes.duplicate()
	building[0] = 81
	other.cells = building
	check(b.apply_packet(other,true) and Selector.material_domain_identity(b._material.shader).get("absent_families",0) == 30,
		"building owner cannot borrow empty owner's mask")
	check(Selector.material_domain_identity(a._material.shader).get("absent_families",0) == 31,
		"other owner publication does not alter first owner")
	p.serial = 2
	p.cells = building
	check(a.apply_packet(p,true) and a._material.shader == b._material.shader,
		"independently certified compatible owners share exact shader resource")
	var exotic := bytes.duplicate()
	exotic[0] = 132
	p.reset_generation = 2
	p.serial = 1
	p.cells = exotic
	check(a.apply_packet(p,true) and Selector.material_domain_identity(a._material.shader).get("absent_families",0) == 29,
		"new generation introduces exotic family and selects safe replacement")
	check(Selector.material_domain_identity(b._material.shader).get("absent_families",0) == 30,
		"generation change does not invalidate unrelated native owner")
	var proof: RefCounted = a._web_domain_proof
	var base := a._material.shader
	var wrapped := Selector.strata_opacity_for_shader(base)
	proof.refuse("test_handoff")
	a._material.shader = wrapped
	check(proof.bind(a._material,a._material_rect,a.cell_texture,a.cell_texture,"opengl3_angle","all",true)
		and Selector.strata_opacity_base(a._material.shader) == base,
		"exact opacity wrapper binds only against own current/previous publication")
	a.cell_texture.update(Image.create_from_data(8,8,false,Image.FORMAT_RG8,building))
	var fallback := Selector.strata_opacity_base(a._material.shader)
	check(fallback != null and Selector.material_domain_identity(fallback).is_empty()
		and not proof.status().active,"foreign texture change synchronously revokes wrapper subset")
	a.free()
	b.free()


func run() -> void:
	_check_exact_static_transport()
	_check_wide_and_finish()
	_check_independent_domain()
	var source_before: String = Palette.code
	var default_surface: SubViewport = Surface.new()
	check(default_surface.configure("default", true, Vector2i(8,8), Vector2i(8,8)),
		"default surface configures through the existing renderer")
	check(default_surface._material.shader == Selector.for_current_renderer(Palette),
		"empty optional contract keeps the exact current-renderer resource")
	check(default_surface._prepared_palette_identity.is_empty(),
		"default desktop preparation adds no source-hashing work")
	check(default_surface.configure("default", true, Vector2i(8,8), Vector2i(8,8)),
		"identical default preparation remains idempotent")
	var default_shader: Shader = default_surface._material.shader
	check(not default_surface.configure("default", true, Vector2i(8,8), Vector2i(8,8), "opengl3_angle")
		and default_surface._material.shader == default_shader,
		"prepared default surface refuses a changed explicit contract without mutation")
	default_surface.free()
	var reference: SubViewport = Surface.new()
	check(reference.configure("reference", true, Vector2i(8,8), Vector2i(8,8), "opengl3"),
		"explicit browser reference surface prepares")
	check(reference._material.shader == Palette and reference._material.shader.code == source_before,
		"explicit reference contract retains the exact original source resource and bytes")
	check(reference.palette_contract_observation().palette.variant == "full_crossfade",
		"reference preparation records its actual selected contract")
	reference.free()
	var candidate: Control = Presentation.new()
	check(candidate.prepare(Vector2i(512,512), "opengl3_angle"),
		"explicit browser ANGLE presentation prepares three decorative surfaces")
	check(candidate._surfaces.size() == 3, "preparation retains exactly three decorative surfaces")
	var expected: Shader = Selector.palette_for_driver(Palette, "opengl3_angle")
	var recorded: Dictionary = candidate.palette_contract_observation()
	check(recorded.requested_driver == "opengl3_angle" and recorded.planes.size() == 3,
		"presentation records its frozen requested contract separately for each plane")
	for id: String in Presentation.REAR_IDS:
		var surface: SubViewport = candidate._surfaces[id]
		var selected: Shader = surface._material.shader
		var info: Dictionary = surface.palette_contract_observation()
		check(selected == expected and selected.code == Selector.code_for_driver(Palette, "opengl3_angle"),
			id + " uses the exact accepted all-family ANGLE shader resource and bytes")
		check(Selector.source_shader(selected) == Palette and Selector.material_domain_identity(selected).is_empty()
			and not selected.has_meta(Selector.MATERIAL_DOMAIN_META),
			id + " retains source identity and borrows no material-domain certificate")
		check(info.requested_driver == "opengl3_angle" and info.effective_driver == "opengl3_angle"
			and info.actual_driver == RenderingServer.get_current_rendering_driver_name(),
			id + " distinguishes requested/effective presentation from the actual renderer")
		check(info.bound_now and info.palette.source_bound and info.palette.program_specialization == "none"
			and info.palette.absent_material_families == 0 and not info.palette.full_history_transport
			and info.palette.source_sha256 == source_before.sha256_text()
			and info.palette.variant_sha256 == selected.code.sha256_text(),
			id + " preparation identity matches the bound complete shader")
		check(surface.static_bake and not surface.render_enabled
			and surface.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			id + " remains a frozen decorative surface awaiting its admitted first bake")
		var identity_before: Dictionary = surface.palette_contract_observation()
		check(not surface.configure(id, true, Vector2i(512,512), Vector2i(512,512), "opengl3")
			and surface._material.shader == selected and surface.palette_contract_observation() == identity_before,
			id + " refuses in-place contract replacement without losing prepared identity")
		info.palette["variant_sha256"] = "caller mutation"
		check(surface.palette_contract_observation().palette.variant_sha256 == selected.code.sha256_text(),
			id + " observation copies cannot alter the retained preparation record")
	check(candidate.prepare(Vector2i(512,512), "opengl3_angle"),
		"same presentation extent and contract remain idempotent")
	check(not candidate.prepare(Vector2i(512,512), "opengl3")
		and candidate.palette_contract_observation() == recorded,
		"prepared presentation refuses a changed contract before changing any plane")
	check(not candidate.prepare(Vector2i(576,512), "opengl3_angle")
		and candidate.extent == Vector2i(512,512),
		"original prepared-extent refusal remains in force")
	check(Palette.code == source_before, "global accepted shader bytes remain unchanged")
	candidate.free()
	print("WEB_STRATA_PRESENTATION_CONTRACT_RESULT ", JSON.stringify({"checks":checks,"failures":failures,
		"scope":"Prepared host surfaces, exact shader resources, immutable contract selection and copied metadata; no rendered-pixel/browser/native-layer execution claim."}))
	quit(0 if failures.is_empty() else 1)
