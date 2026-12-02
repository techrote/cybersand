extends "res://tests/test_workbench_generator_installed.gd"

func run() -> void:
	preload("res://tests/support/web_owner_controls.gd").configure(self)
	await super.run()
