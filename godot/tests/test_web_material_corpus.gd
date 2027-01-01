extends SceneTree

# Run the same private habitat and native ownership checks without a browser.
const Probe = preload("res://scripts/web_material_corpus.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var report := await Probe.run(self,func(_value: Dictionary) -> void: pass,func() -> bool: return false)
	report.probe_sha256 = FileAccess.get_sha256("res://scripts/web_material_corpus.gd")
	report.platform = OS.get_name()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0],FileAccess.WRITE)
		if not file:
			quit(1)
			return
		file.store_line(JSON.stringify(report))
		file.close()
	for item: Dictionary in report.landscapes:
		print("WEB_MATERIAL ",item.extent," ",item.get("completed_ticks",0)," ",item.ok)
	if not report.ok: push_error(JSON.stringify(report.failures))
	quit(0 if report.ok else 1)
