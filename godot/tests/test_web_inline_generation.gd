extends "res://tests/test_gen007_workbench.gd"

# Exercise the actual compatibility-Web private-job path under native Godot.
# The inherited graph, stage, hierarchy and seed-card controls keep their
# independent content assertions; browser execution is a separate CI gate.
func run() -> void:
	ProjectSettings.set_setting("cybersand/web_force_inline_jobs", true)
	await super.run()


func check_responsive_transactions(app: Variant) -> void:
	var start: int = assertions
	expect(app.apply_recipe(basic_recipe()), "Inline transaction fixture failed")
	drain(app)
	var original: Dictionary = app.active_recipe.duplicate(true)
	var first: Dictionary = original.duplicate(true)
	first.seed = 200
	var latest: Dictionary = original.duplicate(true)
	latest.seed = 300
	expect(app.request_recipe(first), "Inline candidate was refused")
	expect(int(app.active_recipe.seed) == 200, "Completed inline candidate was not admitted")
	expect(app._edit_thread == null and app._pending_edit.is_empty() and app._active_edit.is_empty(), "Compatibility path retained an unserviceable thread or pending job")
	expect(app.request_recipe(latest), "Second inline candidate was refused")
	expect(int(app.active_recipe.seed) == 300, "Latest inline candidate lost its identity")
	var invalid: Dictionary = latest.duplicate(true)
	invalid.limits = {"max_operations_per_chunk":1}
	var token: Dictionary = app.tools2.capture_token()
	var history: Array = app._undo.duplicate(true)
	var identity: String = app.active_fingerprint
	app.request_recipe(invalid)
	expect(app.active_recipe == latest and app.active_fingerprint == identity, "Refused inline preparation changed native recipe identity")
	expect(app._undo == history and app.tools2.accepts_token(token), "Refused inline preparation changed history or the accepted view token")
	expect(app._edit_thread == null and app._active_edit.is_empty(), "Refused inline preparation leaked its private owner")
	app.cancel_pending_edit()
	expect(app.active_recipe == latest, "Cancel after completion undid an accepted native configuration")
	app._interactive_edit = true
	app.undo_authoring()
	expect(int(app.active_recipe.seed) == 200, "Inline undo did not restore the previous accepted recipe")
	app.redo_authoring()
	expect(int(app.active_recipe.seed) == 300, "Inline redo did not restore the accepted candidate")
	expect(not app.tools2.accepts_token(token), "Inline history replay reused a retired view token")
	app._interactive_edit = false
	completed.responsive_transactions = assertions - start
