extends RefCounted

## Reuses ordinary desktop application controls with the browser scheduling
## policies. This is a native integration regression, not browser acceptance.
static func configure(tree: SceneTree) -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	ProjectSettings.set_setting("cybersand/web_force_synchronous_owner",true)
	ProjectSettings.set_setting("cybersand/web_force_inline_jobs",true)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	assert(bridge != null,"Real native runtime is required for browser-owner controls.")
	var setup := preload("res://scripts/workbench_setup.gd").fresh(bridge.default_liquid_policy(),Vector2i(512,512))
	tree.set_meta("cybersand_playable_recovery",{"workbench":setup})
	print("WEB_OWNER_CONTROL: shared native Main, synchronous owner, inline private preparation, initial512; not browser qualification")
