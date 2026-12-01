extends Node

## No shader is assigned to a draw surface. This measures diagnostic provenance
## API elapsed time, not shader compilation, rendering, or simulation throughput.
var baseline_selector: GDScript
var candidate_selector: GDScript
const PALETTE_PATH: String = "res://shaders/material_palette.gdshader"
const SAMPLE_COUNT: int = 24
const CALLS_PER_YIELD: int = 4
var output_path: String = "user://web-provenance-lab.json"
var report: Dictionary = {"schema":"cybersand-provenance-lab-v1", "terminal":false, "ok":false,
	"scope":"Isolated source-bound GDScript diagnostic provenance elapsed time. No World, Rapier, rendering, GPU completion or whole-application rate. Cloud only.",
	"phase":"initializing", "failures":[], "checks":[], "trials":[]}


func _ready() -> void:
	_run.call_deferred()


func _publish() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.cybersandProvenanceLab="+JSON.stringify(report),true)


func _expect(ok: bool, name: String) -> void:
	report.checks.append({"name":name,"ok":ok})
	if not ok: report.failures.append(name)


func _equivalent(shader: Shader, name: String) -> Dictionary:
	var baseline: Dictionary = baseline_selector.provenance(shader)
	var candidate: Dictionary = candidate_selector.provenance(shader)
	_expect(baseline == candidate,name)
	return candidate


func _write(path: String, code: String) -> bool:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	file.store_string(code)
	file.close()
	return true


func _correctness(palette: Shader) -> void:
	for driver: String in ["opengl3","opengl3_angle","webgl2"]:
		for quality: String in ["detailed","efficient"]:
			var selected: Shader = candidate_selector.palette_for_driver(palette,driver,quality)
			var observed := _equivalent(selected,"unchanged:"+driver+":"+quality)
			_expect(observed.source_file_bound and observed.source_bound,"bound:"+driver+":"+quality)
	# A source file can change without reloading the Shader. Always keep this
	# observable, including user:// in Web. No immutable-file assumption is made.
	var first_path: String = "user://provenance-lab-first.gdshader"
	var other_path: String = "user://provenance-lab-other.gdshader"
	var code: String = "shader_type canvas_item; void fragment(){COLOR=vec4(1.0);}\n"
	_expect(_write(first_path,code) and _write(other_path,code+"// other file\n"),"mutable files created")
	var source := Shader.new()
	source.code = code
	source.take_over_path(first_path)
	var selected: Shader = candidate_selector.palette_for_driver(source,"webgl2","efficient")
	_expect(_equivalent(selected,"mutable source initial").source_file_bound,"mutable source initially bound")
	var original_digest: String = str(candidate_selector.provenance(selected).source_file_sha256)
	_expect(_write(first_path,code+"// file changed without resource reload\n"),"mutable file changed")
	var changed_file := _equivalent(selected,"same object and code, changed backing file")
	_expect(not changed_file.source_file_bound and changed_file.source_file_sha256 != original_digest,"changed file invalidates file custody")
	source.code += "// loaded source changed\n"
	_expect(not _equivalent(selected,"loaded source changed").source_bound,"old variant loses source custody")
	selected = candidate_selector.palette_for_driver(selected,"webgl2","efficient")
	_expect(_equivalent(selected,"variant regenerated").source_bound,"regenerated variant regains source custody")
	selected.code += "// independent variant mutation\n"
	_expect(not _equivalent(selected,"variant changed").source_bound,"variant mutation invalidates custody")
	selected = candidate_selector.palette_for_driver(selected,"webgl2","detailed")
	_expect(_equivalent(selected,"quality changed").quality == "detailed","quality is freshly classified")
	source.take_over_path(other_path)
	var changed_path := _equivalent(selected,"resource path changed")
	_expect(changed_path.source_path == other_path and not changed_path.source_file_bound,"path reads actual current file")
	var independent := Shader.new()
	independent.code = source.code
	var independent_variant: Shader = candidate_selector.palette_for_driver(independent,"webgl2","detailed")
	var independent_result := _equivalent(independent_variant,"equal code in independent resource")
	_expect(independent_result.source_path.is_empty() and not independent_result.source_file_bound,"equal code does not steal source path")
	var returned: Dictionary = candidate_selector.provenance(independent_variant)
	returned.source_sha256 = "caller-mutated"
	_expect(_equivalent(independent_variant,"caller mutates returned dictionary").source_sha256 != "caller-mutated","returned dictionary cannot poison digest")
	# Exercise bounded digest storage without keeping the new Shader resources.
	for index: int in range(32):
		var temporary := Shader.new()
		temporary.code = code+"// revision "+str(index)+"\n"
		_equivalent(temporary,"temporary source revision "+str(index))
	var candidate_script: GDScript = candidate_selector
	var cache: Variant = candidate_script.get("_provenance_digest_cache")
	if cache is Array:
		_expect(cache.size() <= 2,"digest cache stores at most two code snapshots")
		for entry: Variant in cache:
			_expect(entry is Dictionary and entry.get("code") is String and entry.get("sha256") is String,
				"digest cache contains only code and digest values")
	else:
		report["digest_cache_bound_check"] = "not applicable: candidate has no declared digest cache"
	DirAccess.remove_absolute(first_path)
	DirAccess.remove_absolute(other_path)


func _distribution(values: Array) -> Dictionary:
	var sorted: Array = values.duplicate()
	sorted.sort()
	var count: int = sorted.size()
	return {"count":count,"median":(float(sorted[(count-1)/2])+float(sorted[count/2]))*0.5,
		"p95":sorted[ceili(count*0.95)-1],"p99":sorted[ceili(count*0.99)-1],"max":sorted[-1]}


func _trial(shader: Shader, label: String, implementation: String, arm: int) -> void:
	var implementation_script: GDScript = baseline_selector if implementation == "baseline" else candidate_selector
	var first_started: int = Time.get_ticks_usec()
	var first_result: Dictionary = implementation_script.provenance(shader)
	var first_usec: int = Time.get_ticks_usec()-first_started
	var expected: Dictionary = baseline_selector.provenance(shader)
	_expect(first_result == expected,"trial first result "+label+":"+implementation+":"+str(arm))
	var samples: Array = []
	var all_equal: bool = true
	var batch_started: int = Time.get_ticks_usec()
	var maximum_batch_usec: int = 0
	for index: int in range(SAMPLE_COUNT):
		var started: int = Time.get_ticks_usec()
		var result: Dictionary = implementation_script.provenance(shader)
		samples.append((Time.get_ticks_usec()-started)/1000.0)
		all_equal = all_equal and result == expected
		if (index+1)%CALLS_PER_YIELD == 0:
			maximum_batch_usec = maxi(maximum_batch_usec,Time.get_ticks_usec()-batch_started)
			await get_tree().process_frame
			batch_started = Time.get_ticks_usec()
	_expect(all_equal,"all measured results exact "+label+":"+implementation+":"+str(arm))
	report.trials.append({"case":label,"implementation":implementation,"arm":arm,
		"warmup_first_call_ms":first_usec/1000.0,"sample_ms":samples,"elapsed_ms":_distribution(samples),
		"maximum_four_call_batch_ms":maximum_batch_usec/1000.0,"all_dictionaries_exact":all_equal,
		"provenance":expected})
	_publish()


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--provenance-lab-output="):
			output_path = argument.trim_prefix("--provenance-lab-output=")
	baseline_selector = load("res://baseline_selector.gd") as GDScript
	candidate_selector = load("res://candidate_selector.gd") as GDScript
	report["source_manifest"] = JSON.parse_string(FileAccess.get_file_as_string("res://source-manifest.json"))
	report["engine"] = Engine.get_version_info()
	report["platform"] = {"name":OS.get_name(),"web":OS.has_feature("web"),"debug":OS.is_debug_build(),
		"display_server":DisplayServer.get_name(),"rendering_driver":RenderingServer.get_current_rendering_driver_name()}
	report["measurement"] = {"samples_per_arm":SAMPLE_COUNT,"order":["baseline","candidate","candidate","baseline"],
		"yield_after_calls":CALLS_PER_YIELD,"clock":"Time.get_ticks_usec elapsed wall time; includes preemption",
		"cold_scope":"first call per arm is separate, but is not application cold startup or guaranteed empty OS cache"}
	var palette: Shader = load(PALETTE_PATH) as Shader
	if palette == null:
		report.failures.append("Actual palette could not be loaded")
	else:
		report.phase = "correctness"
		_correctness(palette)
		_publish()
		if report.failures.is_empty():
			report.phase = "timing"
			for case: Dictionary in [{"name":"native_detailed","driver":"opengl3","quality":"detailed"},
				{"name":"web_detailed","driver":"webgl2","quality":"detailed"},
				{"name":"web_efficient","driver":"webgl2","quality":"efficient"}]:
				var selected: Shader = candidate_selector.palette_for_driver(palette,case.driver,case.quality)
				var arm: int = 0
				for implementation: String in ["baseline","candidate","candidate","baseline"]:
					arm += 1
					await _trial(selected,case.name,implementation,arm)
	report.phase = "complete"
	report.terminal = true
	report.ok = report.failures.is_empty()
	_publish()
	if not OS.has_feature("web"):
		var file := FileAccess.open(output_path,FileAccess.WRITE)
		if file == null:
			push_error("Could not preserve provenance receipt")
			get_tree().quit(1)
			return
		file.store_string(JSON.stringify(report,"\t")+"\n")
		file.close()
		print("WEB_PROVENANCE_RESULT "+JSON.stringify({"ok":report.ok,"checks":report.checks.size(),
			"trials":report.trials.size(),"failures":report.failures,"output":output_path}))
		get_tree().quit(0 if report.ok else 1)
