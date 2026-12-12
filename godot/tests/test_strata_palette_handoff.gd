extends SceneTree

# Resource ownership at the ordinary renderer/STRATA boundary. This uses the
# genuine native material-domain classifier and cancels three static decorative
# candidates. It makes no ordinary-Play, rendered-pixel or Windows timing claim.
const Main = preload("res://scripts/main.gd")
const Controller = preload("res://scripts/depth/workbench_strata_controller.gd")
const Presentation = preload("res://scripts/depth/workbench_strata_presentation.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")

class WorkbenchOwner extends Control:
	var host: Control
	var strata: Node

var checks := 0
var failures: Array[String] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)

func _initialize() -> void:
	call_deferred("run")

func bind_domain(host: Control) -> bool:
	var proof: RefCounted = host._palette_domain_certificate
	var plane := Image.create_from_data(4,1,false,Image.FORMAT_R8,PackedByteArray([0,3,58,77]))
	var current: ImageTexture = proof.create_texture(plane)
	var previous: ImageTexture = proof.create_texture(plane)
	host.world_shader.shader = Selector.palette_for_driver(Palette,"opengl3_angle")
	host.world_shader.set_shader_parameter("current_world_texture",current)
	host.world_shader.set_shader_parameter("previous_world_texture",previous)
	host.world_shader.set_shader_parameter("world_size_px",Vector2(4,1))
	host.world_view.texture = current
	return proof.bind(host.world_shader,host.world_view,current,previous,"opengl3_angle","measured")

func run() -> void:
	check(ClassDB.class_exists("CyberNativeCellWorld"),"actual native classifier available")
	var host: Control = Main.new()
	# Keep this focused owner fixture outside the scene tree: ordinary Main's
	# _ready boot sequence belongs to the unchanged full authoring fixture.
	host.world_view = TextureRect.new()
	host.world_view.size = Vector2(512,512)
	host.world_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.world_shader = ShaderMaterial.new()
	host.world_view.material = host.world_shader
	host.add_child(host.world_view)
	host.glow_overlay = TextureRect.new()
	host.glow_composite_shader = ShaderMaterial.new()
	host.glow_composite_shader.shader = load("res://shaders/glow_composite.gdshader")
	host.glow_overlay.material = host.glow_composite_shader
	host.add_child(host.glow_overlay)
	host.current_view_size = Vector2i(512,512)
	var workbench := WorkbenchOwner.new()
	var controller: Node = Controller.new()
	workbench.host = host
	workbench.strata = controller
	controller.wb = workbench
	host.shared_workbench = workbench
	check(bind_domain(host),"real current/previous native certificate binds exact31")
	var initial: Shader = host.world_shader.shader
	check(Selector.material_domain_identity(initial).get("absent_families") == 31,"bound resource has exact31 identity")
	var stranger: Node = Controller.new()
	stranger.wb = workbench
	check(not host.prepare_strata_palette_owner(stranger) and host.world_shader.shader == initial,
		"foreign controller cannot revoke the ordinary owner")
	var foreign_workbench := WorkbenchOwner.new()
	controller.wb = foreign_workbench
	check(not host.prepare_strata_palette_owner(controller) and host.world_shader.shader == initial,
		"mismatched reciprocal owner cannot revoke the certificate")
	controller.wb = workbench
	var stale: Control = Presentation.new()
	check(stale.prepare(Vector2i(512,512)) and stale.prepare_host(host),"prior sequence pins the live subset")
	host._palette_domain_certificate.retire()
	check(not stale.mount(host) and stale.last_error == "The prepared Workbench presentation owner changed before adoption",
		"unchanged strict mount catches the original retiring-source discrepancy")
	stale.free()
	check(bind_domain(host),"fresh genuine certificate recreates the ordinary input")
	check(host.prepare_strata_palette_owner(controller),"actual owned controller completes canonical handoff")
	var canonical: Shader = Selector.palette_for_driver(Palette,"opengl3_angle")
	check(host.world_shader.shader == canonical and not host._palette_domain_certificate.status().active,
		"handoff restores the complete palette and ends the old binding")
	var candidate: Control = Presentation.new()
	check(candidate.prepare(Vector2i(512,512)) and candidate.prepare_host(host),"canonical source prepares before play replacement")
	controller._pending = {"presenter":candidate}
	check(controller.borrows_play_palette() and host._strata_borrows_play_palette(),"prepared composition reserves the borrowed owner")
	host._palette_domain_certificate.retire()
	check(host.world_shader.shader == canonical and candidate.mount(host),"actual certificate retirement no longer invalidates strict adoption")
	controller._pending.clear()
	controller._layer_ready = true
	check(controller.borrows_play_palette() and host._strata_borrows_play_palette(),"retained document reserves the owner with layered display off")
	var doc: Dictionary = Document.default_document(Vector2i(512,512))
	doc.presentation.enabled = true
	check(candidate.apply_document(doc) and host.world_shader != candidate._original_shader,"layered display borrows its prepared private material")
	var replacement: Control = Presentation.new()
	check(replacement.prepare(Vector2i(512,512)) and host.prepare_strata_palette_owner(controller) \
		and replacement.prepare_host(host),"retained private adapter admits a replacement pinned to its canonical source")
	candidate.detach()
	check(host.world_shader.shader == canonical and replacement.mount(host),"previous detach and strict replacement adoption retain the same canonical resource")
	candidate.free()
	candidate = replacement
	check(candidate.apply_document(doc),"replacement keeps the original layered presentation settings")
	doc.presentation.enabled = false
	check(candidate.apply_document(doc) and host.world_shader == candidate._original_shader \
		and host._strata_borrows_play_palette(),"temporary flat inspection restores the exact owner without releasing its reservation")
	candidate.detach()
	candidate.free()
	controller._layer_ready = false
	check(not host._strata_borrows_play_palette(),"ordinary ownership can resume after composition retirement")
	var cancelled: Dictionary = controller.layer_owner.prepare(doc,controller.layer_owner.generation())
	check(cancelled.get("ok",false),"real decorative owner prepares the bounded cancellation candidate")
	if cancelled.get("ok",false):
		var abandoned: Control = Presentation.new()
		check(abandoned.prepare(Vector2i(512,512)),"cancellation presentation is a real prepared resource")
		controller._pending = {"token":cancelled.token,"presenter":abandoned}
		check(host._strata_borrows_play_palette() and controller.layer_owner.stats().pending_native_world_count == 3,
			"pending cancellation owns exactly three prepared decorative Worlds")
		controller.cancel_candidate()
		check(not is_instance_valid(abandoned) and not host._strata_borrows_play_palette() \
			and controller.layer_owner.stats().pending_native_world_count == 0 \
			and controller.layer_owner.stats().retired_worlds == 3,"ordinary cancellation retires its resources and releases palette custody")
	var changed: Control = Presentation.new()
	check(changed.prepare(Vector2i(512,512)) and changed.prepare_host(host),"adverse candidate pins canonical source")
	var foreign_shader := Shader.new()
	foreign_shader.code = canonical.code
	host.world_shader.shader = foreign_shader
	check(not changed.mount(host),"equal-byte foreign shader still fails strict identity")
	host.world_shader.shader = canonical
	var foreign_material := ShaderMaterial.new()
	foreign_material.shader = canonical
	host.world_view.material = foreign_material
	check(not changed.mount(host),"replaced drawable material still fails reciprocal ownership")
	changed.free()
	host.world_view.material = host.world_shader
	controller.wb = null
	workbench.strata = null
	host.shared_workbench = null
	controller.free()
	stranger.free()
	foreign_workbench.free()
	workbench.free()
	host.free()
	print("STRATA_PALETTE_HANDOFF_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"scope":"native-classified resource ownership and static candidate cancellation; full rendered Workbench acceptance remains separate"}))
	quit(0 if failures.is_empty() else 1)
