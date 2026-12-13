extends SceneTree

# Pure launch-placement calculation. Real display state is not read here.
const SIZE := Vector2i(1922, 1112)
const Placement = preload("res://scripts/window_placement.gd")

var _failures: int = 0
var _assertions: int = 0


func _init() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
		printerr("WINDOW_PLACEMENT FAILED: ", message)


func _contained(placement: Dictionary, usable_rects: Array[Rect2i]) -> bool:
	var usable: Rect2i = usable_rects[placement.screen]
	return usable.encloses(placement.rect)


func _run() -> void:
	# Reported desktop: portrait primary at the origin, offset landscape secondary.
	var portrait_primary: Array[Rect2i] = [Rect2i(1200, 566, 2560, 1440), Rect2i(0, 0, 1200, 1731)]
	var moved: Dictionary = Placement.plan(SIZE, portrait_primary, 1)
	_expect(moved.screen == 0, "oversized primary must yield to the screen that fits")
	_expect(moved.rect == Rect2i(1519, 730, 1922, 1112), "window must centre on the chosen screen")
	_expect(_contained(moved, portrait_primary), "window must lie entirely on one screen")

	var fits_primary: Array[Rect2i] = [Rect2i(0, 0, 3840, 2160), Rect2i(-1920, 0, 1920, 1080)]
	var stays: Dictionary = Placement.plan(Vector2i(1000, 600), fits_primary, 1)
	_expect(stays.screen == 1, "primary is kept when the window fits there")
	_expect(stays.rect == Rect2i(-1460, 240, 1000, 600), "negative screen origins must be respected")

	var nothing_fits: Array[Rect2i] = [Rect2i(0, 0, 1280, 720), Rect2i(1280, 40, 1366, 728)]
	var shrunk: Dictionary = Placement.plan(SIZE, nothing_fits, 0)
	_expect(shrunk.screen == 1, "largest screen is used when none fits")
	_expect(shrunk.rect == Rect2i(1280, 40, 1366, 728), "window must clamp to the usable area")

	var one_axis: Array[Rect2i] = [Rect2i(0, 0, 2000, 1000), Rect2i(2000, 0, 1930, 1120)]
	_expect(Placement.plan(SIZE, one_axis, 0).screen == 1,
		"a smaller screen that holds the window beats a larger one that does not")

	_expect(Placement.plan(SIZE, [] as Array[Rect2i], 0).is_empty(), "no screens yields no plan")
	_expect(Placement.plan(Vector2i.ZERO, portrait_primary, 1).is_empty(), "an empty window yields no plan")
	var bad_primary: Dictionary = Placement.plan(Vector2i(100, 100), fits_primary, 7)
	_expect(bad_primary.screen == 0, "an invalid primary index must not fail")

	_expect(not Placement.is_on_one_screen(Rect2i(0, 325, 1922, 1112), portrait_primary),
		"the reported spawn spans screens and must be corrected")
	_expect(Placement.is_on_one_screen(Rect2i(1300, 600, 1922, 1112), portrait_primary),
		"a valid position on one screen must be left alone")
	_expect(Placement.is_on_one_screen(Rect2i(-500, 10, 100, 100), fits_primary),
		"a window on a negative-origin screen is valid")
	var invalid_screens: Array[Rect2i] = [Rect2i(0, 0, 0, 1080),
		Rect2i(0, 0, -1920, 1080), Rect2i(-1280, 30, 1280, 690)]
	var valid: Dictionary = Placement.plan(Vector2i(800, 600), invalid_screens, 0)
	_expect(valid.screen == 2 and _contained(valid, invalid_screens),
		"invalid usable rectangles are ignored without changing OS screen indices")
	_expect(Placement.plan(SIZE, [Rect2i()] as Array[Rect2i], 0).is_empty(),
		"no usable positive bounds refuses instead of creating a zero-size window")
	_expect(Placement.plan(Vector2i(-10, 20), fits_primary, 0).is_empty(),
		"negative window dimensions refuse")
	_expect(not Placement.is_on_one_screen(Rect2i(0, 0, 0, 10), fits_primary),
		"an empty window is not accepted as contained")
	var outer := Rect2i(10, 20, 1922, 1112)
	var client := Rect2i(11, 51, 1920, 1080)
	var target := Rect2i(-1280, 30, 1280, 690)
	var decorated: Dictionary = Placement.client_plan(outer, client, target)
	_expect(decorated.rect == Rect2i(-1279, 61, 1278, 658),
		"decoration offset and size are preserved when shrinking onto another monitor")
	_expect(Placement.client_plan(outer, client, Rect2i(0, 0, 2, 32)).is_empty(),
		"a target consumed by decorations refuses instead of resizing to zero")
	_expect(Placement.client_plan(client, outer, target).is_empty(),
		"inconsistent decoration geometry refuses")
	_expect(Placement.client_plan(outer, outer, target).rect == target,
		"borderless geometry retains the complete usable area")
	var configured := Vector2i(1920, 1080)
	_expect(not Placement.preserve_requested_geometry(PackedStringArray(),
		PackedStringArray(["--workbench"]), configured, configured),
		"ordinary Workbench launch remains eligible for bounded placement")
	for arguments: PackedStringArray in [PackedStringArray(["--script", "test.gd"]),
		PackedStringArray(["-s", "test.gd"]), PackedStringArray(["--resolution", "1920x1080"]),
		PackedStringArray(["--position", "-1200,0"]), PackedStringArray(["--screen=1"])]:
		_expect(Placement.preserve_requested_geometry(arguments, PackedStringArray(), configured, configured),
			"explicit engine/evaluation geometry wins: " + str(arguments))
	_expect(Placement.preserve_requested_geometry(PackedStringArray(), PackedStringArray(),
		Vector2i(1280, 720), configured), "a consumed explicit resolution remains unchanged")
	_expect(Placement.preserve_requested_geometry(PackedStringArray(),
		PackedStringArray(["--preserve-window-geometry"]), configured, configured),
		"equal-size evaluation can explicitly retain geometry through user arguments")
	_expect(Placement.preserve_requested_geometry(PackedStringArray(), PackedStringArray(),
		configured, configured, "1"), "evaluation environment guard preserves requested geometry")
	_expect(not Placement.apply_at_launch(null), "absent windows refuse without side effects")

	if _failures == 0:
		print("WINDOW_PLACEMENT: PASS")
	print("WINDOW_PLACEMENT_RESULT ", JSON.stringify({"assertions":_assertions,
		"failures":_failures, "pure_geometry":true, "physical_display_qualified":false,
		"actual_window_size":[root.size.x, root.size.y],
		"actual_viewport_size":[root.get_visible_rect().size.x, root.get_visible_rect().size.y]}))
	quit(1 if _failures > 0 else 0)
