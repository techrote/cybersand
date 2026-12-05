extends SceneTree

# Detached presentation fixture, no solver or material edits.
const Presentation = preload("res://scripts/workbench_salva_presentation.gd")
class FakeHost:
	extends Control
	var camera_origin := Vector2.ZERO
	var texture: Texture2D
	var current_view_size := Vector2i(128,128)
	func view_content_rect() -> Rect2:
		return Rect2(0,0,512,512)

var failures: Array[String] = []
func _initialize() -> void: _run.call_deferred()
func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error("SALVA_PRESENTATION: "+label)

func _run() -> void:
	var host := FakeHost.new()
	root.add_child(host)
	var presentation := Presentation.new()
	host.add_child(presentation)
	presentation.mount(host)
	var snapshot := {"generation":1,"population_revision":1,"steps":1,"radius":8.0,
		"positions":PackedVector2Array([Vector2(64,64),Vector2(130,64),Vector2(500,500)])}
	presentation.present(snapshot)
	_check(presentation.presented_count == 3 and presentation.field_visible_count == 2,"full kernel support culling")
	_check(presentation.inspection_upload_count == 0 and presentation.field_upload_count == 1,"only field submitted")
	presentation.present(snapshot)
	_check(presentation.field_upload_count == 1,"unchanged frontier no upload")
	host.camera_origin = Vector2(450,450)
	presentation.present(snapshot)
	_check(presentation.field_visible_count == 1 and presentation.field_upload_count == 2,"camera frontier refresh")
	presentation.set_inspection(true)
	presentation.present(snapshot)
	_check(presentation.field_visible_count == 0 and presentation.inspection_upload_count == 1,"inspection only")
	_check(presentation._field_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,"inspection field disabled")
	presentation.set_inspection(false)
	presentation.present(snapshot)
	_check(presentation.field_visible_count == 1 and presentation.field_upload_count == 3,"field restored")
	host.camera_origin = Vector2(1000,1000)
	presentation.present(snapshot)
	_check(presentation.field_visible_count == 0 and not presentation._field_rect.visible,"no stale texture when all kernels culled")
	presentation.clear()
	_check(presentation._field_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,"empty field disabled")
	host.queue_free()
	await process_frame
	print("SALVA_PRESENTATION failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
