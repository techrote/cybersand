extends "res://tests/test_architecture_stage_native.gd"

func run() -> void:
	preload("res://tests/support/web_owner_controls.gd").configure(self)
	await super.run()
