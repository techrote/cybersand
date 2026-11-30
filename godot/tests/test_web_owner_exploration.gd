extends "res://tests/test_explore001_generated_workbench.gd"

func run() -> void:
	preload("res://tests/support/web_owner_controls.gd").configure(self)
	await super.run()
