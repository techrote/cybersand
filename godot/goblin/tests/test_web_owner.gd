extends "res://goblin/tests/test_adapter.gd"

## Invoke through tools/gip014/run_goblin.py --case web_owner. The original
## dedicated-profile verification is retained in addition to Web scheduling.
## Keep this beside the other isolated controls, outside ordinary discovery.
func run() -> void:
	preload("res://tests/support/web_owner_controls.gd").configure(self)
	await super.run()
