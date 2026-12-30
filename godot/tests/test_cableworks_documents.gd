extends SceneTree

# Portable evaluator export. A normal standalone run round-trips unique
# scratch documents only. Never overwrite an existing named start.
const Maps = preload("res://scripts/workbench_exemplar_maps.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const LABELS := {"cableworks":"CW-Yard","flooded-foundry":"CW-Foundry",
	"hanging-city":"CW-City","expedition":"CW-Expedition"}

func _initialize() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var export_dir := OS.get_environment("CYBERSAND_STAGE_CABLEWORKS")
	var keep := "--stage-cableworks" in OS.get_cmdline_user_args()
	var target := ProjectSettings.globalize_path(Setup.DIRECTORY).replace("\\","/").simplify_path()
	if keep and (export_dir.is_empty() or target != export_dir.replace("\\","/").simplify_path()):
		push_error("Refusing to stage outside the packaging profile")
		quit(1)
		return
	for id: String in LABELS:
		var label: String = LABELS[id] if keep else "CW-Test-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
		if not round_trip(id,label,bridge,keep):
			quit(1)
			return
	quit(0)

func round_trip(id: String, label: String, bridge: Object, keep: bool) -> bool:
	var row := Maps.read(id)
	if row.has("error") or not row.route.is_empty(): return false
	var start := Maps.make(row,bridge.default_liquid_policy())
	var error := Document.write_named(label,start.setup,start.generated,start.baseline,start.document,false)
	if not error.is_empty():
		push_error(id+" · "+error)
		return false
	var restored := Document.read_named(label)
	if not keep: DirAccess.remove_absolute(ProjectSettings.globalize_path(Setup._path(label)))
	# Match the native file envelope's JSON number conversion, then the
	# same strict, version-aware setup decoder as the editor.
	var expected: Dictionary = JSON.parse_string(JSON.stringify(Setup.for_save(start.setup),"",true,true))
	if not Setup.decode_start(expected).is_empty() or not restored.get("layered",false) \
			or restored.setup != Setup.canonical_start(expected) or restored.document != start.document \
			or restored.baseline.cells != start.baseline.cells:
		push_error(id+" · edited content did not round-trip")
		return false
	print("CW_DOCUMENT ",label," ",start.baseline.extent," ",restored.baseline.sha256)
	return true
