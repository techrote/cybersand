extends RefCounted

# Shared application jobs retain their private copied inputs and admission
# fences on every platform. Compatibility Web executes one bounded preparation
# on Main because that export has no GDScript threads. Cellular authority stays
# with CyberSimulationWorker; this helper never creates or exposes a World.
static func inline_jobs() -> bool:
	return (OS.has_feature("web") and not OS.has_feature("threads")) \
		or bool(ProjectSettings.get_setting("cybersand/web_force_inline_jobs", false))


static func worldgen_profile(filename: String) -> String:
	# Portable desktop and Web exports share the same packaged recipes. A
	# source checkout retains its original canonical examples directory.
	var packaged := "res://authoring/worldgen/" + filename
	if FileAccess.file_exists(packaged): return packaged
	return ProjectSettings.globalize_path("res://../examples/worldgen/" + filename)


static func model_service_refusal() -> String:
	return "Model services are unavailable in this browser evaluator. Use Direct JSON or native Architecture tools here; use the desktop Workbench for model requests. No API key or model request is sent."


static func source_authoring_refusal() -> String:
	return "Compiling material definitions requires the desktop Materials Lab. Browser inspection, built-in native tests and Current scene audition remain available."

# These are per-World request choices, not an aggregate concurrency guarantee.
# The template prewarms 32 workers but can grow beyond that count. Overlapping
# resident, replacement and private authoring owners remain browser-unqualified.
# Auto keeps the existing 2/4/6 native policy; desktop admission is unchanged.
static func allowed_worker_requests() -> Array[int]:
	if not OS.has_feature("web"):
		return [0,1,2,4,6,8,12,16,24,32]
	# Keep literal returns typed. A ternary builds an untyped Array, which
	# terminates the caller before it can mount the worker selector in Web.
	if OS.has_feature("threads"): return [0,1,2,4,6]
	return [0,1]


static func worker_request_error(requested: int) -> String:
	if not OS.has_feature("web") or requested in allowed_worker_requests():
		return ""
	if OS.has_feature("threads"):
		return "This threaded browser supports Auto, 1, 2, 4 or 6 native workers. Choose a supported worker count before applying this World."
	return "This compatibility browser uses one native worker. Choose Auto or 1 before applying this World."
