extends "res://tests/test_gen007_workbench.gd"

# Exercise the actual compatibility-Web private-job path under native Godot.
# The inherited graph, stage, hierarchy and seed-card controls keep their
# independent content assertions; browser execution is a separate CI gate.
func run() -> void:
	ProjectSettings.set_setting("cybersand/web_force_inline_jobs", true)
	await super.run()


func recipe_file(name: String) -> Dictionary:
	var path := preload("res://scripts/web_execution_policy.gd").worldgen_profile(name + ".json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func finish_inline(app: Variant, valid: bool = true) -> void:
	# The parent suite disables processing while manually draining previews.
	# Inline validation prepares now, but only a subsequent process turn can
	# publish it. Exercise the actual Workbench callback and owner lifetime.
	expect(app._edit_thread == null and app._pending_edit.is_empty(), "Inline edit queued a thread or unserviceable replacement")
	expect(app._inline_edit_prepared is Dictionary and app._inline_edit_prepared.get("ok",false) == valid,
		"Unexpected inline candidate preparation result")
	var owner: Variant = app._active_edit.get("owner")
	expect(owner != null and owner != app.generator, "Inline validator borrowed the active generator")
	var held: WeakRef = weakref(owner)
	owner = null
	await process_frame
	app.set_process(true)
	await process_frame
	app.set_process(false)
	expect(app._edit_thread == null and app._inline_edit_prepared == null and app._pending_edit.is_empty()
		and app._active_edit.is_empty() and held.get_ref() == null, "Inline edit retained its private owner or result")


func check_responsive_transactions(app: Variant) -> void:
	var start: int = assertions
	expect(app.apply_recipe(basic_recipe()), "Inline transaction fixture failed")
	drain(app)
	var original: Dictionary = app.active_recipe.duplicate(true)
	var first: Dictionary = original.duplicate(true)
	first.seed = 200
	var latest: Dictionary = original.duplicate(true)
	latest.seed = 300
	var old_cache: Dictionary = app.cache.duplicate(true)
	var old_history: Array = app._undo.duplicate(true)
	var old_token: Dictionary = app.tools2.capture_token()
	expect(app.request_recipe(first), "Inline candidate was refused")
	expect(app.active_recipe == original and app.cache == old_cache and app._undo == old_history
		and app.tools2.accepts_token(old_token), "Inline preparation prematurely replaced accepted content")
	await finish_inline(app)
	expect(app.active_recipe == first and app.generator.get_configuration() == first
		and not app.tools2.accepts_token(old_token), "Completed inline candidate was not admitted")
	drain(app)
	var stale: Dictionary = first.duplicate(true)
	stale.seed = 250
	expect(app.request_recipe(stale), "Superseded inline candidate was refused")
	var stale_owner: WeakRef = weakref(app._active_edit.owner)
	var first_history: Array = app._undo.duplicate(true)
	expect(app.request_recipe(latest), "Second inline candidate was refused")
	expect(stale_owner.get_ref() == null and app.active_recipe == first and app._undo == first_history,
		"Superseded inline result leaked or entered history")
	latest.seed = 301
	await finish_inline(app)
	latest.seed = 300
	expect(app.active_recipe == latest and app.generator.get_configuration() == latest and app._undo[-1] == first,
		"Latest inline candidate lost its copied identity or predecessor")
	drain(app)
	var invalid: Dictionary = latest.duplicate(true)
	invalid.limits = {"max_operations_per_chunk":1}
	var token: Dictionary = app.tools2.capture_token()
	var history: Array = app._undo.duplicate(true)
	var identity: String = app.active_fingerprint
	var cache: Dictionary = app.cache.duplicate(true)
	expect(app.request_recipe(invalid), "Invalid candidate did not enter inline validation")
	await finish_inline(app,false)
	expect(not app.last_error.is_empty() and app.active_recipe == latest and app.generator.get_configuration() == latest
		and app.active_fingerprint == identity and app.cache == cache, "Refused inline preparation changed native recipe identity or preview")
	expect(app._undo == history and app.tools2.accepts_token(token), "Refused inline preparation changed history or the accepted view token")
	app.cancel_pending_edit()
	expect(app.active_recipe == latest, "Cancel after completion undid an accepted native configuration")
	expect(app.request_recipe(first), "Cancellable inline candidate was refused")
	app.cancel_pending_edit()
	expect(app.status_label.text.contains("cancelled"), "Cancel did not retire the validation status")
	await finish_inline(app)
	expect(app.active_recipe == latest and app.active_fingerprint == identity and app.cache == cache
		and app._undo == history and app.tools2.accepts_token(token), "Cancelled private result altered accepted content or history")
	app._interactive_edit = true
	app.undo_authoring()
	expect(app._undo == history and app._redo.is_empty(), "Inline undo consumed history before admission")
	await finish_inline(app)
	expect(app.active_recipe == first and app._redo[-1] == latest, "Inline undo did not restore the previous accepted recipe")
	app.redo_authoring()
	await finish_inline(app)
	expect(app.active_recipe == latest and app._undo == history and app._redo.is_empty(), "Inline redo did not restore the accepted candidate")
	expect(not app.tools2.accepts_token(token), "Inline history replay reused a retired view token")
	app._interactive_edit = false
	completed.responsive_transactions = assertions - start
