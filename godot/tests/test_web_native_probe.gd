extends SceneTree

# Pass -- <absolute-json-path> to keep the desktop baseline for
# tools/web/test_play_native.mjs. The browser uses the same private specimen.
const Probe = preload("res://scripts/web_native_probe.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var result := await Probe.spot(self)
	if not result.ok:
		push_error(JSON.stringify(result))
		quit(1)
		return
	var repeated := await Probe.spot(self)
	if not repeated.ok or repeated.samples != result.samples:
		push_error("Native spot repeat differed: "+JSON.stringify(repeated))
		quit(1)
		return
	var library := "res://addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll"
		if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")
	result.platform = OS.get_name()
	result.engine = Engine.get_version_info().string
	result.library_sha256 = FileAccess.get_sha256(library)
	result.probe_sha256 = FileAccess.get_sha256("res://scripts/web_native_probe.gd")
	result.repeat_equal = true
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0],FileAccess.WRITE)
		if file == null:
			push_error("Could not write native spot result to "+args[0])
			quit(1)
			return
		file.store_line(JSON.stringify(result,"  "))
		file.close()
	print("WEB_NATIVE_SPOT ",JSON.stringify(result))
	quit(0)
