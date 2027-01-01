extends SceneTree

# Actual native proposals under both scheduling policies. The browser budget
# may change callback count; it must not change materials, receipts, raster,
# cancellation or source attestation. Browser timing is qualified separately.
const Dialog = preload("res://scripts/workbench_generator_dialog.gd")
var checks := 0
var failures := 0
var dialog: ConfirmationDialog

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error(label + (" / " + dialog._status.text if dialog != null else ""))
	return value

func begin(profile: String, web: bool, side: int = 512) -> bool:
	ProjectSettings.set_setting("cybersand/web_force_inline_jobs", web)
	dialog.open_new()
	var selected := -1
	for index: int in dialog._profile.item_count:
		if dialog._profile.get_item_text(index) == profile: selected = index
	if not check(selected >= 0, "real discovered profile " + profile): return false
	dialog._profile.select(selected)
	for index: int in dialog._extent.item_count:
		if dialog._extent.get_item_id(index) == side: dialog._extent.select(index)
	dialog._seed.set_value_no_signal(19301)
	dialog._start()
	return dialog._phase in ["plane", "chunks", "render"]

func complete() -> Dictionary:
	var turns := 0
	var max_turn_usec := 0
	while dialog._phase in ["plane", "chunks", "render"] and turns < 4096:
		var started := Time.get_ticks_usec()
		dialog._process(0.0)
		max_turn_usec = maxi(max_turn_usec, Time.get_ticks_usec() - started)
		turns += 1
	if not check(dialog._phase == "ready", "actual native preview completes"): return {}
	var packet: Dictionary = dialog._ready_packet.duplicate(true)
	check(dialog.attests(packet), "completed native source is attested")
	check(packet.cells.size() == 512 * 512 and not packet.receipt_hashes.is_empty(), "complete 512 native materials and source receipts")
	return {"packet": packet, "pixels": dialog._pixels.duplicate(),
		"turns": turns, "max_turn_usec": max_turn_usec}

func cancel_and_restore(accepted: Dictionary, label: String) -> void:
	dialog._cancel_preview()
	check(dialog._phase == "idle" and dialog._generator == null and dialog._ready_packet.is_empty()
		and dialog.get_ok_button().disabled, label + " cancellation retires private work and installability")
	check(not dialog.attests(accepted), label + " cancelled attempt cannot attest older bytes")
	dialog._process(0.0)
	check(dialog._phase == "idle" and dialog._ready_packet.is_empty(), label + " no late private completion after cancellation")
	check(dialog.restore_previous_preview() and dialog.attests(accepted), label + " explicit restore recovers exact previous attested proposal")

func exercise() -> void:
	if not check(ClassDB.class_exists(&"CyberWorldGenerator"), "actual native generator loaded"): return
	var chunk_recipe: Dictionary = {}
	for profile: String in ["gen007-deepworks", "strata-natural"]:
		if not check(begin(profile, false), "desktop source begins"): return
		var desktop := complete()
		if desktop.is_empty(): return
		if not check(begin(profile, true), "browser source begins"): return
		dialog._process(0.0)
		check(dialog._phase != "ready", "one browser callback remains bounded below the whole 512 proposal")
		if profile == "strata-natural":
			var chunk_side: int = int(dialog._recipe.chunk_size)
			check(dialog._next_chunk * chunk_side * chunk_side <= 65536, "one browser callback respects native chunk cell ceiling")
		var browser := complete()
		if browser.is_empty(): return
		check(browser.packet == desktop.packet, profile + " identical native materials, provenance and receipts across policies")
		check(browser.pixels == desktop.pixels, profile + " identical complete colour raster across policies")
		if profile == "strata-natural": chunk_recipe = browser.packet.recipe.duplicate(true)
		print("WEB_PREVIEW_BUDGET profile=", profile, " desktop_turns=", desktop.turns,
			" browser_turns=", browser.turns + 1, " max_native_control_turn_usec=", browser.max_turn_usec,
			" sha256=", browser.packet.sha256,
			" scope=native-correctness-control-not-browser-latency")
		var accepted: Dictionary = browser.packet
		if not check(begin(profile, true), "cancellable browser proposal begins"): return
		dialog._process(0.0)
		cancel_and_restore(accepted, profile + " native generation")
		if not check(begin(profile, true), "cancellable colour preparation begins"): return
		var guard := 0
		while dialog._phase in ["plane", "chunks"] and guard < 4096:
			dialog._process(0.0)
			guard += 1
		if not check(dialog._phase == "render", "native completion yields before browser colour preparation"): return
		dialog._process(0.0)
		check(dialog._phase == "render" and dialog._render_at > 0 and dialog._render_at <= 32768,
			"colour preparation yields within hard per-callback work ceiling")
		cancel_and_restore(accepted, profile + " colour preparation")
	check(not begin("gen007-deepworks", true, 2048), "unsupported semantic bounds still refuse before preview")
	check(dialog._phase == "idle" and dialog.get_ok_button().disabled and dialog._status.text.contains("bounds"),
		"browser batching preserves native semantic admission fence")
	# The native recipe contract and dialog both admit chunks only up to256.
	# Prove the largest real unit progresses; a larger request must terminate
	# explicitly, including if internal state is corrupted after admission.
	dialog.open_new()
	chunk_recipe.chunk_size = 256
	dialog._saved_recipe = chunk_recipe.duplicate(true)
	dialog._extent.select(0)
	dialog._start()
	if not check(dialog._phase == "chunks", "actual maximum256 native chunk is admitted"): return
	dialog._process(0.0)
	check(dialog._phase == "chunks" and dialog._next_chunk == 1,
		"maximum65536-cell atomic unit progresses once and yields instead of starving")
	dialog._cancel_preview()
	check(dialog._phase == "idle", "maximum native unit remains cancellable after its callback")
	dialog.open_new()
	chunk_recipe.chunk_size = 512
	dialog._saved_recipe = chunk_recipe.duplicate(true)
	dialog._extent.select(0)
	dialog._start()
	check(dialog._phase == "idle" and dialog._generator == null and dialog.get_ok_button().disabled
		and dialog._status.text.begins_with("Refused") and dialog._status.text.contains("chunk_size"),
		"actual native admission rejects unsupported512 chunk instead of pending forever")
	dialog.open_new()
	chunk_recipe.chunk_size = 256
	dialog._saved_recipe = chunk_recipe.duplicate(true)
	dialog._extent.select(0)
	dialog._start()
	if not check(dialog._phase == "chunks", "fresh admitted maximum unit prepared for stale-state control"): return
	dialog._recipe.chunk_size = 512
	dialog._process(0.0)
	check(dialog._phase == "idle" and dialog._generator == null and dialog.get_ok_button().disabled
		and dialog._status.text.contains("browser preview work unit"),
		"oversized unit after admission fails closed instead of starving")

func pacing() -> void:
	check(dialog._choose_preview_usec(200_000, 7) == 8000, "initial budget")
	dialog._pace_end_usec = 200_000
	check(dialog._choose_preview_usec(300_000, 7) == 8000, "one slow gap")
	dialog._pace_end_usec = 325_000
	check(dialog._choose_preview_usec(425_000, 7) == 24000, "sustained slow callbacks")
	dialog._pace_end_usec = 450_000
	check(dialog._choose_preview_usec(549_999, 7) == 8000, "prompt recovery excludes own work")
	dialog._pace_end_usec = 600_000
	check(dialog._choose_preview_usec(800_000, 7) == 8000, "recovery cleared streak")
	dialog._pace_end_usec = 810_000
	check(dialog._choose_preview_usec(960_000, 8) == 8000, "new attempt clears streak")
	dialog._pace_end_usec = 970_000
	check(dialog._choose_preview_usec(1_080_000, 8) == 8000, "first gap after restart")
	dialog._pace_end_usec = 1_090_000
	check(dialog._choose_preview_usec(7_000_000, 8) == 8000, "suspension clears streak")

func run() -> void:
	var owner := Control.new()
	root.add_child(owner)
	dialog = Dialog.new()
	owner.add_child(dialog)
	dialog.mount(owner)
	dialog.set_process(false)
	await process_frame
	pacing()
	exercise()
	ProjectSettings.set_setting("cybersand/web_force_inline_jobs", false)
	owner.queue_free()
	await process_frame
	print("WEB_GENERATOR_PREVIEW_BUDGET checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
