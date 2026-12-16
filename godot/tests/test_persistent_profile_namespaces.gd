extends SceneTree

const Controller = preload("res://scripts/persistent_areas_controller.gd")
var checks := 0
var failures := 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("PERSISTENT_PROFILE_NAMESPACES: " + label)


func _initialize() -> void:
	var empty := PackedStringArray()
	var legacy := "user://persistent-areas/three-areas-v1"
	var expedition := "user://persistent-areas/seven-area-expedition-v1"
	var defaults := []
	for web: bool in [false,true]:
		for threaded: bool in [false,true]:
			var suffix := ("-web-threaded" if threaded else "-web-compat") if web else ""
			var three: String = Controller.profile_uri_for_platform(web,threaded,empty)
			var seven: String = Controller.profile_uri_for_platform(web,threaded,empty,true)
			check(three == legacy + suffix,"legacy default is preserved for platform/profile")
			check(seven == expedition + suffix,"expedition default is independent for platform/profile")
			check(three != seven,"three-area and expedition defaults cannot collide")
			if three not in defaults: defaults.append(three)
			if seven not in defaults: defaults.append(seven)
			var explicit := PackedStringArray(["--persistent-profile=user://chosen-profile"])
			check(Controller.profile_uri_for_platform(web,threaded,explicit) == "user://chosen-profile",
				"explicit legacy profile remains caller-owned")
			check(Controller.profile_uri_for_platform(web,threaded,explicit,true) == "user://chosen-profile",
				"explicit expedition profile remains caller-owned")
	check(defaults.size() == 6,"desktop and both browser runtime namespaces remain distinct")
	print("PERSISTENT_PROFILE_NAMESPACES ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(1 if failures else 0)
