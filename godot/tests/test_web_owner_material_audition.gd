extends "res://tests/test_material_audition_ambient_integration.gd"

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/web_force_synchronous_owner",true)
	ProjectSettings.set_setting("cybersand/web_force_inline_jobs",true)
	# Preserve this established control's authored actor/Sand/Oil fixture.
	# Only the owner scheduling changes; this remains native prerequisite evidence.
	super._initialize()
