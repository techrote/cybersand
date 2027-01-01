extends RefCounted

# Experimental Water controls for the real development Workbench. Wave Flow is
# a construction-time overlay on the FreeMass carrier: controls below stage a
# new World and Apply rebuilds it while retaining cells. Retained Wave face
# momentum is intentionally reset on every rebuild.

signal water_chosen

var host: Control
var _requested: Dictionary = {}
var _had_ballistic := false
var _ballistic := CheckButton.new()
var _signed := CheckButton.new()
var _spray := CheckButton.new()
var _jet := CheckButton.new()
var _pf_gas := CheckButton.new()
var _pf_c2048 := CheckButton.new()
var _pf_capacity_applied := Label.new()
var _pf_fast_gas := CheckButton.new()
var _pf_bulk := CheckButton.new()
var _pf_pour := CheckButton.new()
var _pf_pour_rate: SpinBox
var _pf_transport_applied := Label.new()
var _pf_inertia := CheckButton.new()
var _face := CheckButton.new()
var _fine := CheckButton.new()
var _wave := CheckButton.new()
var _studio_solver := OptionButton.new()
var _wave_preset := OptionButton.new()
var _worker_threads := SpinBox.new()
var _wave_status := Label.new()
var _wave_dialog_status := Label.new()
var _wave_notice := Label.new()
var _wave_applied_fields: Dictionary = {}
var _wave_scroll := ScrollContainer.new()
var _spray_scroll := ScrollContainer.new()
var _wave_window := Window.new()
var _spray_window := Window.new()
var _scene_picker := OptionButton.new()
var _profile_picker: OptionButton
var _comparison_confirmation: ConfirmationDialog
var _pending_comparison: Dictionary = {}
var _non_wave_options: Dictionary = {}
var _non_wave_policy := PackedInt32Array()
var _inertial_signed_preference := false
var _wave_request_serial := 0
var _status := Label.new()
var _fields: Dictionary = {}
var _wave_fields: Dictionary = {}
var _spill_toggles: Dictionary = {}
var _spill_fields: Dictionary = {}
var _spill_applied: Dictionary = {}
# DISCHARGE-005 drain slot: staged only while the hybrid is requested.
var _hybrid_slot: SpinBox
var _hybrid_slot_applied: Label
var _spill_status := Label.new()
var _max_over_ledge: Button
var _jet_point: Callable
var _workbench: Control
var _water_pages: Dictionary = {}
var _fallback_message := ""
const WaterLaws := preload("res://scripts/workbench_water_laws.gd")
const ComparisonScenes = preload("res://scripts/workbench_water_comparison_scenes.gd")

const SPINS := [
	["launch_scale", "Launch ×", 0.0, 8.0, 0.1, 1.6],
	["threshold", "Threshold", 0.0, 3.0, 0.05, 0.3],
	["upward_bias", "Up bias", 0.0, 1.0, 0.05, 0.72],
	["budget", "Budget", 0, 512, 1, 64],
	["reaction_gain", "Reaction", 0.0, 4.0, 0.1, 0.0],
	["jet_angle", "Jet°", -180.0, 180.0, 1.0, -75.0],
	["jet_speed", "Jet speed", 0.0, 6.0, 0.1, 3.2],
	["jet_rate", "Jet rate", 0, 16, 1, 3],
]
const FACE_SPINS := [
	["workbench_face_budget", "Face rate", 1, 1024, 1, 320],
	["workbench_face_speed", "Face speed", 0, 512, 8, 288],
	["workbench_face_period", "Face period", 1, 64, 1, 1],
	["workbench_face_min_height", "Face min h", 2, 64, 1, 4],
]
const CONSTRUCTION_SWITCHES := [
	["workbench_ballistic", "Ballistic Water"],
	["workbench_inertial_signed", "IN signed"],
	["workbench_face_release", "Face release"],
	["workbench_fine_cores", "Fine cores"],
]
# Every kinetic Wave constant that is safe to vary without changing the fixed
# point representation or violating the two-face conservation bound.
const WAVE_SPINS := [
	["workbench_wave_substeps", "Rounds", 1, 8, 1, 1, "Solver rounds per native tick; fastest overall speed control."],
	["workbench_wave_active_rows", "Active rows", 1, 32, 1, 32, "Maximum stack depth participating in head response."],
	["workbench_wave_gain", "Gain", 0, 512, 1, 32, "Open-surface head-to-horizontal-flux acceleration."],
	["workbench_wave_gain_confined", "Confined gain", 0, 512, 1, 4, "Head acceleration for confined stacks. This is not PressureFlow's pressure field or gas model."],
	["workbench_wave_stiffness", "Stiffness", 1, 4096, 1, 256, "Sealed overfill stiffness. Native admission requires at least Active rows."],
	["workbench_wave_damp_shift", "Damp shift", 0, 16, 1, 7, "Momentum loss is roughly 1 / 2^N; larger = livelier/less damping."],
	["workbench_wave_coast", "Coast", 0, 65535, 1, 16, "Minimum inertia allowed to coast against a small head difference."],
	["workbench_wave_level_shift", "Level shift", 0, 16, 1, 3, "Depth levelling divisor 2^N; smaller = more aggressive lateral levelling."],
	["workbench_wave_sleep_after", "Sleep after", 1, 3600, 1, 30, "Quiet native ticks before a chunk sleeps."],
	["workbench_wave_wake_peak", "Wake move", 0, 65535, 1, 1, "Whole-unit movement required to hold activity. Zero effectively prevents sleep."],
	["workbench_wave_rest_head", "Rest head", 0, 65535, 1, 1, "Head difference eligible for the small-step rest rule."],
	["workbench_wave_stick", "Stick flux", 0, 65535, 1, 512, "Flux below this threshold is discarded inside Rest head."],
	["workbench_wave_calm", "Calm flux", 0, 65535, 1, 512, "Below this flux, the stronger calm damping path is used."],
	["workbench_wave_calm_damp_shift", "Calm damp", 0, 16, 1, 3, "Low-flux damping shift; larger = less damping."],
	["workbench_wave_maximum_mass", "Sealed mass cap", 255, 65535, 1, 32000, "Mass at which a sealed stack refuses further lateral inflow."],
	["workbench_wave_empty_pour_shift", "Empty pour", 1, 8, 1, 2, "Donor share into Empty is 1 / 2^N. One is the fastest conservative setting."],
	["workbench_wave_flow_share_shift", "Wet share", 1, 8, 1, 1, "Donor share between wet neighbours is 1 / 2^N. One is the conservative maximum."],
	["workbench_wave_adhesion_shift", "Adhesion shift", 0, 8, 1, 1, "Surface adhesion film is Water film / 2^N. Larger = less sticky."],
	["workbench_wave_body_push", "Body push", 0, 1024, 16, 256, "How hard Wave Water pushes actors and bodies, n/256 of the original push. 0 = no push. Affects only the force offered to Rapier, never the Water itself."],
	["workbench_wave_body_push_by_mass", "Push by amount", 0, 1, 1, 1, "1: each wet cell pushes in proportion to the Water it holds, so a faint trickle barely touches a flyer. 0: every wet cell pushes like a full one (original Wave)."],
	["workbench_wave_deep_gain", "Deep gain", 0, 512, 1, 0, "Response of deep open Water. Lower values slow broad waves. Shallow Water keeps Gain. Zero inherits Gain."],
	["workbench_wave_floor_gain", "Floor gain", 0, 4096, 1, 0, "Horizontal response of shallow Water spreading on a continuous level floor. Zero inherits the ordinary response."],
	["workbench_wave_flux_smoothing", "Flux smoothing", 0, 64, 1, 0, "Smooth changes in horizontal flow between nearby faces. Higher values soften short peaks. Zero turns smoothing off."],
]
# WAVE-WATERWALL-001: Wave-only exposed-face spill. Off = original Wave Flow.
const SPILL_SWITCHES := [
	["workbench_wave_spill", "Waterwall spill", "enabled",
		"Exposed Water faces beside open air discharge quickly, unsupported Water falls faster and a pool can feed its draining edge. Off disables exposed-face discharge and keeps the selected Wave tuning."],
	["workbench_wave_spill_parcels", "Ballistic release", "parcels",
		"Exposed faces throw their Water outward as ballistic parcels that arc, land and rejoin the grid. Needs Waterwall spill and uses the Ballistic Water parcels, so it turns Ballistic Water on. Off = faces drain through the grid only and drop straight."],
	["workbench_wave_spill_full_face", "Full face", "full_face",
		"With Ballistic release, exposed rows below the crest can also throw Water outward through the falling sheet."],
	["workbench_wave_hybrid", "Hybrid transport", "hybrid",
		"#1015 experiment: bulk Water can move a whole cell per round toward an outlet, falling Water keeps its sideways speed and accelerates, and poured Water leaves the lip with the pool's speed. Drains ledges natively without parcels. Needs Waterwall spill."],
]
const SPILL_SPINS := [
	["workbench_wave_spill_fall", "Fall speed", 1, 8, 1, 3, "fall", "Cells that unsupported Water falls per solver round."],
	["workbench_wave_spill_draw", "Pool feed", 0, 127, 1, 64, "draw", "Mass units per round a pool may move toward a draining edge. Zero keeps the Wave Coast limit."],
	["workbench_wave_spill_deep_draw", "Deep pool feed", 0, 127, 1, 0, "deep_draw", "Limits Pool feed between wet neighbours when either stack has at least five responding rows. Coast still applies. Zero uses ordinary Pool feed at every depth."],
	["workbench_wave_spill_draw_head", "Feed head limit", 0, 65535, 1, 255, "draw_head", "Maximum opposing head (Water units) against which Pool feed stays active. Larger values sustain flow toward the edge as the surface changes."],
	["workbench_wave_spill_launch_speed", "Throw speed", 0, 512, 8, 256, "launch_speed", "Outward parcel speed as n/256 of the head speed sqrt(2 g h). Ballistic release only."],
	["workbench_wave_spill_launch_budget", "Parcels / tick", 0, 4096, 16, 256, "launch_budget", "Most parcels launched per native tick. Faces beyond it spill through the grid on the next tick. Zero never launches."],
	["workbench_wave_spill_blobs", "Blobs", 0, 1, 1, 1, "blobs", "1: thrown water that meets falling water merges into it and clumps into blobs. 0: it flies through. Ballistic release only."],
	["workbench_wave_spill_stream_share", "Stream share", 0, 255, 8, 0, "stream_share", "n/256 of each thrown share keeps pouring straight down as a vertical stream. Higher values thin the throw and slow draining. Ballistic release only."],
	["workbench_wave_spill_stream_draw", "Stream draw", 0, 255, 8, 0, "stream_draw", "n/256 of each thrown share additionally pours straight down from the face as a vertical stream, without thinning the throw. The pool behind the face refills it. Ballistic release only."],
	["workbench_wave_spill_sheet_rate", "Sheet rate", 0, 127, 1, 0, "sheet_rate", "Grid discharge per full cell of head per round. Deeper rows pour a sheet. With Full face off, only the crest of that sheet throws spray. Zero keeps ordinary spill."],
	["workbench_wave_spill_coyote_ticks", "Coyote ticks", 0, 8, 1, 0, "coyote_ticks", "Ticks a released crest travels outward before gravity pulls it down. Zero starts gravity immediately. Ballistic release only."],
]
# Settings that only matter while Ballistic release is on.
const SPILL_PARCEL_KEYS := ["workbench_wave_spill_launch_speed","workbench_wave_spill_launch_budget",
	"workbench_wave_spill_blobs","workbench_wave_spill_stream_share","workbench_wave_spill_stream_draw","workbench_wave_spill_coyote_ticks"]
const WAVE_PRESETS := [
	{"label":"v2 defaults","values":{}},
	{"label":"Lively","values":{
		"workbench_wave_substeps":2,"workbench_wave_gain":48,"workbench_wave_gain_confined":8,
		"workbench_wave_stiffness":384,"workbench_wave_damp_shift":8,"workbench_wave_coast":24,
		"workbench_wave_level_shift":2,"workbench_wave_sleep_after":45,"workbench_wave_rest_head":1,
		"workbench_wave_stick":256,"workbench_wave_calm":256,"workbench_wave_calm_damp_shift":4,
		"workbench_wave_empty_pour_shift":1,"workbench_wave_adhesion_shift":2}},
	{"label":"Strong response","values":{
		"workbench_wave_substeps":3,"workbench_wave_gain":64,"workbench_wave_gain_confined":16,
		"workbench_wave_stiffness":512,"workbench_wave_damp_shift":8,"workbench_wave_coast":32,
		"workbench_wave_level_shift":1,"workbench_wave_sleep_after":60,"workbench_wave_rest_head":0,
		"workbench_wave_stick":128,"workbench_wave_calm":128,"workbench_wave_calm_damp_shift":4,
		"workbench_wave_maximum_mass":48000,"workbench_wave_empty_pour_shift":1,
		"workbench_wave_adhesion_shift":2}},
	{"label":"Heavy","values":{
		"workbench_wave_substeps":1,"workbench_wave_gain":20,"workbench_wave_gain_confined":4,
		"workbench_wave_stiffness":256,"workbench_wave_damp_shift":5,"workbench_wave_coast":8,
		"workbench_wave_level_shift":4,"workbench_wave_sleep_after":20,"workbench_wave_rest_head":1,
		"workbench_wave_stick":1024,"workbench_wave_calm":1024,"workbench_wave_calm_damp_shift":2,
		"workbench_wave_empty_pour_shift":3,"workbench_wave_adhesion_shift":0}},
	{"label":"Sloshy","values":{
		"workbench_wave_deep_gain":16,"workbench_wave_flux_smoothing":16,
		"workbench_wave_coast":64,"workbench_wave_sleep_after":90,
		"workbench_wave_damp_shift":16,"workbench_wave_calm_damp_shift":8,
		"workbench_wave_calm":128,"workbench_wave_stick":128}},
	{"label":"Gameplay default","values":{},"gameplay":true},
	# Stage only the measured Water tuning. Retain separate spill controls.
	{"label":"Harbour calm · whole World","harbour":true,"values":{
		"workbench_wave_body_push_by_mass":0,"workbench_wave_calm":512,
		"workbench_wave_calm_damp_shift":3,"workbench_wave_stick":512,
		"workbench_wave_coast":16,"workbench_wave_damp_shift":7,
		"workbench_wave_deep_gain":0,"workbench_wave_floor_gain":0,
		"workbench_wave_flux_smoothing":0,"workbench_wave_sleep_after":30}},
]
# Claude #922 / #929: shared exact reference for the profile and direct button.
const FAST_LIP_DRAIN := {
	"workbench_wave_coast":256,"workbench_wave_substeps":3,
	"workbench_wave_spill_launch_speed":512,"workbench_wave_spill_launch_budget":1024,
}
# Explicit staging only; original indices 0–10 retain their donor meaning.
const WATER_PROFILES := [
	["FreeMass · original",false,false,0,false],
	["PF standard · calm reservoirs",false,false,0,false],
	["PF bulk · responsive rivers",false,true,0,false],
	["PF bulk + pour · waterfall reference",false,true,8,false],
	["PF bulk + inertia · owner reference",false,true,8,true],
	["Gameplay Wave",true,false,0,false],
	["Wave Fast Lip · reference",true,false,0,false],
	["PF heavy flow · inertia only",false,true,0,true],
	["PF industrial drainage · pour 24",false,true,24,false],
	["PF high-inertia waterfalls · pour 16",false,true,16,true],
	["Wave balanced lip · exploratory",true,false,0,false],
	["Raw Wave · reference (spill off)",true,false,0,false],
	["Wave Hybrid · native discharge (#1015)",true,false,0,false],
	["Wave Hybrid · smooth drains (DISCHARGE-005)",true,false,0,false],
]
# DISCHARGE-005: the drain slot. 0 keeps the #1015 law exactly; profile 13
# stages it at HYBRID_SMOOTH_SLOT so plugholes pour straight and calm.
const HYBRID_SLOT_KEY := "workbench_wave_hybrid_slot"
const HYBRID_SMOOTH_SLOT := 8
const HYBRID_DEEP_CAP_KEY := "workbench_wave_hybrid_compress_deep"
const HYBRID_DEEP_CAP_STOCK := 65535
const HYBRID_DEEP_CAP_ANTI_SPIKE := 4
# WAVEFLOW-HYBRID-HYDRODYNAMICS-004 (#1015): gameplay Wave with the hybrid
# transport and every supplementary release off (no throws, sheet shedding,
# full-face or parcel conversion). Ballistic Water is off so all discharge is native.
const WAVE_HYBRID := {
	"workbench_wave_flow":true,"workbench_wave_spill":true,"workbench_wave_hybrid":true,
	"workbench_wave_spill_parcels":false,"workbench_wave_spill_full_face":false,
	"workbench_wave_spill_sheet_rate":0,"workbench_wave_spill_coyote_ticks":0,"workbench_wave_spill_launch_budget":0,
	"workbench_wave_flux_smoothing":64,"workbench_ballistic":false,
}
const MAX_OVER_LEDGE := {
	"workbench_wave_spill_sheet_rate":64,"workbench_wave_spill_coyote_ticks":4,
	"workbench_wave_spill_draw":127,"workbench_wave_spill_draw_head":65535,
	"workbench_wave_spill_fall":8,"workbench_wave_spill_launch_budget":128,
}

func build(owner: Control, parent: Control, row_factory: Callable, jet_point: Callable, water_pages: Dictionary = {}) -> void:
	host = owner
	_workbench = parent
	_water_pages = water_pages
	_jet_point = jet_point
	_inertial_signed_preference = _option_on("workbench_inertial_signed")
	var embedded := not water_pages.is_empty()
	# Embedded in the Water Lab, the legacy Wave/spray windows, their scroll
	# bodies and the standalone Wave toggle are never added to the tree. Free
	# them with the Workbench so no Window viewport or node outlives it.
	if embedded: parent.tree_exiting.connect(_free_unparented_controls,CONNECT_ONE_SHOT)
	var solver_surface: Control = water_pages.get("solvers",parent)
	var status_surface: Control = water_pages.get("status",parent)

	var row: Control = row_factory.call(solver_surface)
	var title := Label.new()
	title.text = "Water solver"
	row.add_child(title)
	_wave.text = "Wave Flow"
	_wave.tooltip_text = "Stage experimental Wave Flow on the FreeMass carrier. Apply retains cells and actors but resets Wave momentum. Ballistic Water keeps working under Wave; Face release is unavailable while Waterwall spill is on."
	_wave.button_pressed = _option_on("workbench_wave_flow")
	_wave.toggled.connect(_set_wave)
	_wave.focus_mode = Control.FOCUS_NONE
	if embedded:
		# One discoverable law selector replaces the historical button cluster.
		for name: String in ["FreeMass · original","Wave Flow · default",
			"PressureFlow · reference","PressureFlow · cached",
			"PressureFlow · dormant","Inertial cellular","Other · advanced policy"]:
			_studio_solver.add_item(name)
		_studio_solver.set_item_disabled(6,true)
		_studio_solver.custom_minimum_size.x = 260
		_studio_solver.tooltip_text = "Stage the Water law; the native Applied status below is authoritative. Wave Flow retains the FreeMass carrier."
		_studio_solver.item_selected.connect(_choose_studio_solver)
		row.add_child(_studio_solver)
	else:
		row.add_child(_wave)
		_button(row,"PF cached",func() -> void: _stage_solver("pressure_flow_v1","cached"))
		_button(row,"PF dormant",func() -> void: _stage_solver("pressure_flow_v1","cached_dormant"))
		_button(row,"Inertial",func() -> void: _stage_solver("inertial_cellular_v1","reference"))
		_button(row,"FreeMass",_stage_plain_freemass)
	if not embedded:
		_button(row,"Apply solver / tuning",_apply_wave)
		_button(row,"Wave tuning…",func() -> void: _show_controls(_wave_window))
		_button(row,"Spray / other controls…",func() -> void: _show_controls(_spray_window))

	if embedded:
		row = row_factory.call(solver_surface)
		_profile_picker = OptionButton.new()
		for entry: Array in WATER_PROFILES: _profile_picker.add_item(str(entry[0]))
		_profile_picker.select(0)
		_profile_picker.tooltip_text = "Explicit comparison profiles; select then Stage. Native Apply or Load is still required. PF gas policy is retained."
		row.add_child(_profile_picker)
		_button(row,"Stage Water profile",func() -> void: stage_water_profile(_profile_picker.selected))
	row = row_factory.call(solver_surface)
	var scene_label := Label.new()
	scene_label.text = "Water comparison"
	row.add_child(scene_label)
	for scene: Dictionary in ComparisonScenes.SCENES:
		_scene_picker.add_item(str(scene.label))
	_scene_picker.tooltip_text = "Ordinary editable starts. Load / reset replaces the canvas and applies the requested solver/tuning. Save your authored start first if needed."
	row.add_child(_scene_picker)
	_button(row,"Load / reset scene",_request_comparison)
	_comparison_confirmation = ConfirmationDialog.new()
	_comparison_confirmation.title = "Replace canvas with Water scene?"
	_comparison_confirmation.ok_button_text = "Load / reset scene"
	_comparison_confirmation.transient = true
	_comparison_confirmation.exclusive = true
	_comparison_confirmation.force_native = false
	parent.add_child(_comparison_confirmation)
	_comparison_confirmation.confirmed.connect(_confirm_comparison)
	_comparison_confirmation.canceled.connect(func() -> void: _pending_comparison.clear())
	var workers_label := Label.new()
	workers_label.text = "Pool workers"
	row.add_child(workers_label)
	_worker_threads.min_value = 1
	_worker_threads.max_value = 32
	_worker_threads.step = 1
	_worker_threads.custom_minimum_size.x = 66
	_worker_threads.value = int(host.workbench_water_options.get("workbench_worker_threads",1))
	_worker_threads.tooltip_text = "Requested native pool size for Apply solver / tuning or an explicit Load (1–32). Native status reports useful participants separately. This setting applies to every solver."
	_worker_threads.value_changed.connect(func(value: float) -> void:
		host.workbench_water_options["workbench_worker_threads"] = int(value))
	row.add_child(_worker_threads)
	_wave_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wave_status.max_lines_visible = 3
	status_surface.add_child(_wave_status)

	var tuning: Control = water_pages["wave"] if embedded else _controls_body(parent,_wave_window,_wave_scroll,"Wave Flow tuning")
	row = row_factory.call(tuning)
	_wave_preset.tooltip_text = "v2 defaults is the original parameter point. Other presets are exploratory starting points. Selection stages values; Apply changes the native World."
	for preset: Dictionary in WAVE_PRESETS: _wave_preset.add_item(str(preset.label))
	if _option_on("workbench_wave_flow"):
		_wave_preset.select(-1)
		_wave_preset.text = "Stage preset…"
	_wave_preset.item_selected.connect(_select_wave_preset)
	row.add_child(_wave_preset)
	_button(row,"Reset Wave defaults",_reset_wave_defaults)
	_button(row,"Revert to native",_revert_wave)
	if not embedded:
		_button(row,"Apply solver / tuning",_apply_wave)
		_button(row,"Close",_wave_window.hide)
	var hint := Label.new()
	hint.text = "Inputs = requested · native values appear beside each input · Apply restarts Wave momentum"
	row.add_child(hint)
	_wave_dialog_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tuning.add_child(_wave_dialog_status)
	var limitations := Label.new()
	limitations.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	limitations.text = "Wave omits pressure, gas and buoyancy. Grid Water falls vertically. Ballistic releases carry horizontal momentum. Save records the starting canvas."
	tuning.add_child(limitations)
	_wave_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wave_notice.text = "Reset stages v2 defaults. Apply solver / tuning or Load / reset scene installs requested values."
	# Profile/solver actions originate on other tabs. Their refusal or staging
	# reason must remain visible there, beside the authoritative native status.
	(status_surface if embedded else tuning).add_child(_wave_notice)
	for group: Array in [["Motion / response",0,8],["Sleep / rest",8,14],["Transfer / capacity",14,18],["Bodies (Rapier actors)",18,20],["Wave shape",20,WAVE_SPINS.size()]]:
		var heading := Label.new()
		heading.text = group[0]
		tuning.add_child(heading)
		row = row_factory.call(tuning)
		for index: int in range(int(group[1]),int(group[2])):
			_add_wave_field(row,WAVE_SPINS[index])
	_build_spill(tuning,row_factory)
	_update_wave_controls()

	var spray_controls: Control = water_pages["transport"] if embedded else _controls_body(parent,_spray_window,_spray_scroll,"Water spray / other controls")
	row = row_factory.call(spray_controls)
	title = Label.new()
	title.text = "Water spray / transport"
	row.add_child(title)
	_ballistic.text = "Ballistic Water"
	_ballistic.tooltip_text = "Native ballistic_water_v1 parcels: splashes, sprays, nozzles and Water thrown by bodies. Works with every Water solver, including Wave Flow. Staged until Apply solver / tuning or an explicit Load; Restore start keeps the accepted configuration."
	_ballistic.button_pressed = _option_on("workbench_ballistic")
	_ballistic.toggled.connect(func(on: bool) -> void:
		_construction("workbench_ballistic", on)
		# Spill's Ballistic release throws through these parcels.
		if not on and _option_on("workbench_wave_spill_parcels"):
			host.workbench_water_options["workbench_wave_spill_parcels"] = false
			_spill_toggles["workbench_wave_spill_parcels"].set_pressed_no_signal(false)
		_update_wave_controls())
	_signed.text = "IN signed"
	_signed.button_pressed = _option_on("workbench_inertial_signed")
	_signed.tooltip_text = "IN-B1 signed-vertical law (requires Inertial Water). Its preference is retained when choosing another Water solver. Staged until Apply solver / tuning or an explicit Load."
	_signed.toggled.connect(func(on: bool) -> void: _construction("workbench_inertial_signed", on))
	_spray.text = "Impact spray"
	_spray.toggled.connect(func(on: bool) -> void: request({"enabled": on}))
	_jet.text = "Jet"
	_jet.toggled.connect(func(on: bool) -> void:
		var point: Vector2 = _jet_point.call()
		request({"jet_enabled": on, "jet_origin": Vector2i(point)}))
	_face.text = "Face release"
	_face.tooltip_text = "Requires Ballistic Water: tall vertical Water faces shed cells as parcels. Not available beside Waterwall spill, which owns exposed faces under Wave. Staged until Apply solver / tuning or an explicit Load."
	_face.toggled.connect(func(on: bool) -> void:
		_construction("workbench_face_release", on)
		_update_wave_controls())
	_pf_gas.text = "PF gas"
	_pf_gas.button_pressed = true
	_pf_gas.tooltip_text = "PressureFlow gas topology. Off = gas-free PressureFlow: same surging in open/vented scenes at lower cost. Staged in the liquid selection."
	_pf_gas.toggled.connect(_set_pressure_gas)
	_pf_c2048.text = "PF gas capacity 2048"
	_pf_c2048.tooltip_text = "Off: ordinary 1024-compartment profile. On: explicit 2048-compartment profile for gas-enabled PressureFlow. Changing capacity requires a fresh World: use Load / reset scene (replaces the canvas). Apply preserves live state and refuses a mismatched capacity. Native capacity appears beside this control. Gas cadence and Water law are unchanged."
	_pf_capacity_applied.text = "native unavailable"
	_pf_capacity_applied.tooltip_text = "Actual native construction capacity. The checkbox stages a request; it does not change this readback until a fresh World is accepted."
	_pf_c2048.button_pressed = int(host.workbench_water_options.get("pressure_gas_compartment_capacity",1024)) == 2048
	_pf_c2048.toggled.connect(func(on: bool) -> void:
		host.workbench_water_options["pressure_gas_compartment_capacity"] = 2048 if on else 1024)
	_pf_fast_gas.text = "Fast PF gas"
	_pf_fast_gas.tooltip_text = "Experimental (PF renaissance): approximate PressureFlow gas. The gas pass runs every 4th tick, and air already known to be open is not re-flooded except on every 8th pass. Much cheaper with gas on; trapped pockets are kept, pocket pressure can lag a few ticks and short splash bubbles may vent. Off = exact default. Staged until Apply solver / tuning."
	_pf_fast_gas.button_pressed = int(host.workbench_water_options.get("pressure_gas_cadence",1)) > 1
	_pf_fast_gas.toggled.connect(func(on: bool) -> void:
		host.workbench_water_options["pressure_gas_cadence"] = 4 if on else 1
		host.workbench_water_options["pressure_gas_atmosphere_recheck"] = 8 if on else 0)
	_pf_bulk.text = "PF bulk"
	_pf_bulk.tooltip_text = "Experimental (PF renaissance B2): keep PressureFlow's pressure field and air pockets but move Water with bulk transport instead of the per-cell PressureFlow kernel. This is an approximate alternate transport law; Water no longer reacts or mixes through its own kernel. Needs PressureFlow Water. Staged until Apply solver / tuning."
	_pf_bulk.button_pressed = bool(host.workbench_water_options.get("pressure_bulk_transport",false))
	_pf_bulk.toggled.connect(_set_pf_bulk)
	_pf_pour.text = "Bulk ballistic pour"
	_pf_pour.tooltip_text = "Experimental, with PF bulk and Ballistic Water: Water falling off an edge while moving sideways turns into Ballistic Water (up to the selected pour rate (default 8) per 16-row band per tick). It then accelerates under gravity and lands, instead of falling one cell per tick; Ballistic Water also passes through falling streams. Staged until Apply solver / tuning."
	_pf_pour.button_pressed = int(host.workbench_water_options.get("pressure_bulk_ballistic_pour",0)) > 0
	_pf_pour.toggled.connect(func(on: bool) -> void: _set_pf_pour_rate(8 if on else 0))
	_pf_inertia.text = "PF bulk inertia"
	_pf_inertia.tooltip_text = "Experimental, with PF bulk: Water keeps sideways momentum up to 6 cells per tick and is pushed by its smoothed body pressure, so heaps level and sloshes carry Water over edges; with Bulk ballistic pour, open faces throw Water out at their pressure speed. Off = the previous PF bulk. Staged until Apply solver / tuning."
	_pf_inertia.button_pressed = bool(host.workbench_water_options.get("pressure_bulk_inertia",false))
	_pf_inertia.toggled.connect(func(on: bool) -> void: host.workbench_water_options["pressure_bulk_inertia"] = on)
	_fine.text = "Fine cores"
	_fine.tooltip_text = "32-cell scheduling cores (default 64). Changes deterministic update geometry. Staged until Apply solver / tuning or an explicit Load."
	_fine.toggled.connect(func(on: bool) -> void: _construction("workbench_fine_cores", on))
	for toggle: CheckButton in [_ballistic, _signed, _face, _spray, _jet, _pf_gas, _pf_c2048, _pf_fast_gas, _pf_bulk, _pf_pour, _pf_inertia, _fine]:
		toggle.focus_mode = Control.FOCUS_NONE
		row.add_child(toggle)
		if toggle == _pf_c2048: row.add_child(_pf_capacity_applied)
	_pf_pour_rate = SpinBox.new()
	_pf_pour_rate.min_value = 0
	_pf_pour_rate.max_value = 32
	_pf_pour_rate.step = 1
	_pf_pour_rate.prefix = "Pour rate"
	_pf_pour_rate.value = int(host.workbench_water_options.get("pressure_bulk_ballistic_pour",0))
	_pf_pour_rate.tooltip_text = "PF bulk ballistic pour budget per band, 0–32. Zero disables. Staged only; 8 is the accepted reference."
	_pf_pour_rate.value_changed.connect(func(value: float) -> void: _set_pf_pour_rate(int(value)))
	row.add_child(_pf_pour_rate)
	_pf_transport_applied.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pf_transport_applied.text = "Applied PF transport: awaiting native readback"
	spray_controls.add_child(_pf_transport_applied)
	row = row_factory.call(spray_controls)
	for spec: Array in SPINS:
		var label := Label.new()
		label.text = spec[1]
		row.add_child(label)
		var field := SpinBox.new()
		field.min_value = spec[2]
		field.max_value = spec[3]
		field.step = spec[4]
		field.value = spec[5]
		field.custom_minimum_size.x = 70
		var key: String = spec[0]
		var integer: bool = spec[4] is int
		field.value_changed.connect(func(value: float) -> void:
			request({key: int(value) if integer else value}))
		row.add_child(field)
		_fields[key] = field
	row = row_factory.call(spray_controls)
	for spec: Array in FACE_SPINS:
		var label := Label.new()
		label.text = spec[1]
		row.add_child(label)
		var field := SpinBox.new()
		field.min_value = spec[2]
		field.max_value = spec[3]
		field.step = spec[4]
		var key: String = spec[0]
		if not host.workbench_water_options.has(key):
			host.workbench_water_options[key] = int(spec[5])
		field.value = int(host.workbench_water_options[key])
		field.custom_minimum_size.x = 70
		field.tooltip_text = "Face release tuning; staged until Apply solver / tuning or an explicit Load."
		field.value_changed.connect(func(value: float) -> void: host.workbench_water_options[key] = int(value))
		row.add_child(field)
		_fields[key] = field
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spray_controls.add_child(_status)
	if not embedded:
		_button(row_factory.call(spray_controls),"Apply solver / tuning",_apply_wave)
		_button(row_factory.call(spray_controls),"Close",_spray_window.hide)
	_update_wave_controls()

func _controls_body(parent: Control, window: Window, scroll: ScrollContainer, title: String) -> VBoxContainer:
	# A non-modal Workbench child avoids growing the main toolbar above the
	# desktop on 720p displays. It owns UI only; the same native World runs.
	window.title = title
	window.size = Vector2i(1000,410)
	window.min_size = Vector2i(640,280)
	window.transient = true
	window.exclusive = false
	window.force_native = false
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	window.theme = parent.theme
	window.hide()
	parent.add_child(window)
	window.close_requested.connect(window.hide)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,10)
	window.add_child(margin)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	return body

func _show_controls(window: Window) -> void:
	# The consolidated Workbench keeps Wave and spray on tabs of one window.
	# The legacy standalone layout remains available to older callers.
	if not _water_pages.is_empty():
		var tabs: TabContainer = _water_pages["tabs"]
		tabs.current_tab = 1 if window == _wave_window else 2
		return
	window.popup_centered_clamped(Vector2i(1000,410),0.95)

func _free_unparented_controls() -> void:
	for node: Node in [_wave,_wave_window,_spray_window,_wave_scroll,_spray_scroll]:
		if is_instance_valid(node) and node.get_parent() == null: node.free()

func _build_spill(tuning: Control, row_factory: Callable) -> void:
	var row: Control = row_factory.call(tuning)
	var heading := Label.new()
	heading.text = "Waterwall spill · exposed faces (experimental)"
	row.add_child(heading)
	_max_over_ledge = _button(row,"Max over-ledge",_stage_max_over_ledge)
	_max_over_ledge.tooltip_text = "Stage a falling sheet with outward spray and a brief crest overhang. Apply installs the bundle."
	var fast := _button(row,"Fast lip drain",stage_fast_lip_drain)
	fast.tooltip_text = "Stage Claude’s Fast Lip reference: gameplay Wave, coast 256, 3 rounds, throw speed 512 and 1024 throws per tick. Apply installs a native 32768-slot pool."
	var anti_spike := _button(row,"Stage Hybrid anti-spike trial",stage_hybrid_anti_spike)
	anti_spike.tooltip_text = "Opt-in Smooth Drains with a deep-Water inflow cap. Suppresses long spikes in flooded scenes, but connected pools may level more slowly. Apply or Load to use it. Stage an ordinary Water profile to turn it off."
	var explanation := Label.new()
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.text = "Max over-ledge stages the spill controls below. Gameplay default stages both Wave and spill. Other Wave presets affect only Wave tuning."
	tuning.add_child(explanation)
	row = row_factory.call(tuning)
	for spec: Array in SPILL_SWITCHES:
		var toggle := CheckButton.new()
		var key: String = spec[0]
		toggle.text = spec[1]
		toggle.tooltip_text = "%s\nStaged until Apply solver / tuning or an explicit Load." % spec[3]
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.button_pressed = _option_on(key)
		toggle.toggled.connect(func(on: bool) -> void: _set_spill(key,on))
		row.add_child(toggle)
		_spill_toggles[key] = toggle
		var actual := Label.new()
		actual.text = "native —"
		row.add_child(actual)
		_spill_applied[key] = actual
	row = row_factory.call(tuning)
	for spec: Array in SPILL_SPINS:
		var pair := HBoxContainer.new()
		row.add_child(pair)
		var label := Label.new()
		label.text = spec[1]
		label.tooltip_text = spec[7]
		pair.add_child(label)
		var field := SpinBox.new()
		field.min_value = spec[2]
		field.max_value = spec[3]
		field.step = spec[4]
		var key: String = spec[0]
		if not host.workbench_water_options.has(key): host.workbench_water_options[key] = int(spec[5])
		field.value = int(host.workbench_water_options[key])
		field.custom_minimum_size.x = 76
		field.tooltip_text = "%s\nAllowed %d–%d; default %d. Staged until Apply solver / tuning or an explicit Load." % [spec[7],spec[2],spec[3],spec[5]]
		field.value_changed.connect(func(value: float) -> void:
			host.workbench_water_options[key] = int(value))
		pair.add_child(field)
		_spill_fields[key] = field
		var actual := Label.new()
		actual.text = "native —"
		pair.add_child(actual)
		_spill_applied[key] = actual
	row = row_factory.call(tuning)
	var slot_pair := HBoxContainer.new()
	row.add_child(slot_pair)
	var slot_label := Label.new()
	slot_label.text = "Drain slot"
	slot_label.tooltip_text = _hybrid_slot_help()
	slot_pair.add_child(slot_label)
	_hybrid_slot = SpinBox.new()
	_hybrid_slot.min_value = 0
	_hybrid_slot.max_value = 32
	_hybrid_slot.step = 1
	_hybrid_slot.custom_minimum_size.x = 76
	_hybrid_slot.value = int(host.workbench_water_options.get(HYBRID_SLOT_KEY,0))
	_hybrid_slot.tooltip_text = "%s\nAllowed 0–32; default 0 (off). Hybrid transport only. Staged until Apply solver / tuning or an explicit Load." % _hybrid_slot_help()
	_hybrid_slot.value_changed.connect(func(value: float) -> void: _stage_hybrid_slot(int(value)))
	slot_pair.add_child(_hybrid_slot)
	_hybrid_slot_applied = Label.new()
	_hybrid_slot_applied.text = "native —"
	slot_pair.add_child(_hybrid_slot_applied)
	_spill_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_spill_status.text = "Waterwall spill · awaiting native readback"
	tuning.add_child(_spill_status)

# Claude #922's original order: stage gameplay, then all four overrides,
# then enable Wave/FreeMass. The gallery delegates to this same path.
func stage_fast_lip_drain() -> void:
	_chose()
	if not host.pending_microscenario_apply.is_empty():
		_comparison_refused("Wait for the current solver application before staging Fast Lip.")
		return
	# A complete non-Hybrid profile must not inherit a previous Hybrid/slot.
	_set_spill("workbench_wave_hybrid",false)
	for index: int in WAVE_PRESETS.size():
		if WAVE_PRESETS[index].get("gameplay",false): _select_wave_preset(index)
	for key: String in FAST_LIP_DRAIN:
		host.workbench_water_options[key] = int(FAST_LIP_DRAIN[key])
		if _wave_fields.has(key): _wave_fields[key].set_value_no_signal(int(FAST_LIP_DRAIN[key]))
		if _spill_fields.has(key): _spill_fields[key].set_value_no_signal(int(FAST_LIP_DRAIN[key]))
	if not _option_on("workbench_wave_flow"): _wave.button_pressed = true
	_fallback_message = "Fast lip drain staged (gameplay Wave). Apply solver / tuning to use it."
	_wave_notice.text = _fallback_message
	_sync_studio_solver()

func _hybrid_slot_help() -> String:
	return "Hybrid only. Water pouring into an opening narrower than this many cells (a plughole or slot) drops straight instead of keeping the pool's sideways speed, so the drain stays smooth without fans or upward jets. Wide brinks still throw their pour outward. 0 = original Hybrid (energetic drains)."

# DISCHARGE-005: the slot travels only with the hybrid; 0 removes the request.
func _stage_hybrid_slot(value: int) -> void:
	if value > 0 and _option_on("workbench_wave_hybrid"):
		host.workbench_water_options[HYBRID_SLOT_KEY] = value
	else:
		host.workbench_water_options.erase(HYBRID_SLOT_KEY)
	if _hybrid_slot != null: _hybrid_slot.set_value_no_signal(int(host.workbench_water_options.get(HYBRID_SLOT_KEY,0)))
	_fallback_message = "Drain slot staged; Apply solver / tuning to rebuild. Native World unchanged."
	_wave_notice.text = _fallback_message

# Stage the #1015 hybrid on top of the gameplay Wave preset.
func stage_wave_hybrid(slot: int = 0) -> void:
	_chose()
	host.workbench_water_options.erase(HYBRID_DEEP_CAP_KEY)
	for i: int in WAVE_PRESETS.size():
		if WAVE_PRESETS[i].get("gameplay",false): _select_wave_preset(i)
	for key: String in WAVE_HYBRID:
		var value: Variant = WAVE_HYBRID[key]
		host.workbench_water_options[key] = value
		if _spill_toggles.has(key): _spill_toggles[key].set_pressed_no_signal(bool(value))
		if _wave_fields.has(key): _wave_fields[key].set_value_no_signal(int(value))
		if _spill_fields.has(key): _spill_fields[key].set_value_no_signal(int(value))
	_wave.set_pressed_no_signal(true)
	_ballistic.set_pressed_no_signal(false)
	_stage_hybrid_slot(slot)
	_update_wave_controls()
	_sync_studio_solver()
	_fallback_message = "Wave Hybrid staged (native discharge, no parcels%s). Apply solver / tuning to use it." % (", drain slot %d" % slot if slot > 0 else "")
	_wave_notice.text = _fallback_message

func stage_hybrid_anti_spike() -> bool:
	if not stage_water_profile(13): return false
	host.workbench_water_options[HYBRID_DEEP_CAP_KEY] = HYBRID_DEEP_CAP_ANTI_SPIKE
	_fallback_message = "Hybrid anti-spike trial staged (Smooth Drains, deep cap 4). Apply or Load / reset. Native World unchanged."
	_wave_notice.text = _fallback_message
	return true

func _stage_max_over_ledge() -> void:
	_stage_spill_bundle(MAX_OVER_LEDGE)
	_wave_notice.text = "Max over-ledge staged. Apply to use these spill settings."

func _stage_spill_bundle(settings: Dictionary) -> void:
	_set_spill("workbench_wave_spill_parcels",true)
	_set_spill("workbench_wave_spill_full_face",bool(settings.get("workbench_wave_spill_full_face",false)))
	for spec: Array in SPILL_SPINS:
		var key: String = spec[0]
		var value := int(settings.get(key,spec[5]))
		host.workbench_water_options[key] = value
		_spill_fields[key].set_value_no_signal(value)

func _set_spill(key: String, on: bool) -> void:
	host.workbench_water_options[key] = on
	_spill_toggles[key].set_pressed_no_signal(on)
	# Ballistic release is a mode of spill: it cannot be requested without it.
	if key == "workbench_wave_spill" and not on:
		for dependent: String in ["workbench_wave_spill_parcels","workbench_wave_spill_full_face","workbench_wave_hybrid"]:
			host.workbench_water_options[dependent] = false
			_spill_toggles[dependent].set_pressed_no_signal(false)
	# Native refuses Hybrid tuning without the Hybrid.
	if not _option_on("workbench_wave_hybrid"):
		host.workbench_water_options.erase(HYBRID_DEEP_CAP_KEY)
		host.workbench_water_options.erase(HYBRID_SLOT_KEY)
		if _hybrid_slot != null: _hybrid_slot.set_value_no_signal(0)
	if key == "workbench_wave_hybrid" and on:
		host.workbench_water_options["workbench_wave_spill"] = true
		_spill_toggles["workbench_wave_spill"].set_pressed_no_signal(true)
	if key == "workbench_wave_spill_parcels" and on:
		host.workbench_water_options["workbench_wave_spill"] = true
		_spill_toggles["workbench_wave_spill"].set_pressed_no_signal(true)
		# The release throws through the Ballistic Water parcel pool.
		host.workbench_water_options["workbench_ballistic"] = true
		_ballistic.set_pressed_no_signal(true)
	_fallback_message = "Waterwall spill request staged; Apply solver / tuning to rebuild. Native World unchanged."
	_wave_notice.text = _fallback_message
	_update_wave_controls()

func _add_wave_field(row: Control, spec: Array) -> void:
	# Keep each label/input/readback together when the Workbench is narrow.
	var pair := HBoxContainer.new()
	row.add_child(pair)
	var label := Label.new()
	label.text = spec[1]
	label.tooltip_text = spec[6]
	pair.add_child(label)
	var field := SpinBox.new()
	field.min_value = spec[2]
	field.max_value = spec[3]
	field.step = spec[4]
	var key: String = spec[0]
	if not host.workbench_water_options.has(key): host.workbench_water_options[key] = int(spec[5])
	field.value = int(host.workbench_water_options[key])
	field.custom_minimum_size.x = 76
	field.tooltip_text = "%s\nAllowed %d–%d; default %d. Staged until Apply solver / tuning or an explicit Load." % [spec[6],spec[2],spec[3],spec[5]]
	field.value_changed.connect(func(value: float) -> void:
		host.workbench_water_options[key] = int(value))
	pair.add_child(field)
	_wave_fields[key] = field
	var actual := Label.new()
	actual.text = "native —"
	actual.tooltip_text = "Actual configuration copied from the authoritative native World."
	pair.add_child(actual)
	_wave_applied_fields[key] = actual

func _button(row: Control, label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		if _workbench != null: _workbench._commit_field(button.get_viewport())
		action.call())
	row.add_child(button)
	return button

func _option_on(key: String) -> bool:
	var value: Variant = host.workbench_water_options.get(key,false)
	return value is bool and value

func _native_wave_value(wave: Dictionary, key: String) -> Variant:
	var native_key := key.trim_prefix("workbench_wave_")
	var value: Variant = wave.get("substeps") if native_key == "substeps" else wave.get("parameters",{}).get(native_key)
	return value if value is int else null

func _qualified_wave_values() -> Dictionary:
	var values := {}
	for spec: Array in WAVE_SPINS: values[spec[0]] = int(spec[5])
	return values

func _select_wave_preset(index: int) -> void:
	if index < 0 or index >= WAVE_PRESETS.size(): return
	var values := _qualified_wave_values()
	if WAVE_PRESETS[index].get("harbour",false):
		values = WAVE_PRESETS[index].values.duplicate()
	elif WAVE_PRESETS[index].get("gameplay",false):
		var defaults: Dictionary = ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options")
		_stage_spill_bundle(defaults)
		for key: String in values: values[key] = defaults.get(key,values[key])
	else:
		values.merge(WAVE_PRESETS[index].values,true)
	if not WAVE_PRESETS[index].get("harbour",false): _unsay()
	for key: String in values:
		host.workbench_water_options[key] = int(values[key])
		if _wave_fields.has(key): _wave_fields[key].set_value_no_signal(int(values[key]))
	_fallback_message = "Wave preset '%s' staged; Apply solver / tuning to use it. Native World unchanged." % WAVE_PRESETS[index].label
	if WAVE_PRESETS[index].get("harbour",false):
		_fallback_message = "Harbour calm staged for all Wave bodies. Even thin Water pushes at full strength. Apply solver / tuning to install. Gameplay default also resets spill."
	_wave_notice.text = _fallback_message

# The presets and profiles here describe whole laws from before quiet rest, distance
# detail and the finer spill values. Staging one returns those to their defaults.
func _unsay() -> void:
	for key: String in host.WAVE_SPOKEN+host.WAVE_SPILL_SPOKEN: host.workbench_water_options.erase(key)

# Show staged options that were set elsewhere.
func show_staged() -> void:
	var options: Dictionary = host.workbench_water_options
	_wave.set_pressed_no_signal(_option_on("workbench_wave_flow"))
	_ballistic.set_pressed_no_signal(_option_on("workbench_ballistic"))
	for controls: Dictionary in [_wave_fields,_spill_fields]:
		for key: String in controls: if options.get(key) is int: controls[key].set_value_no_signal(options[key])
	for key: String in _spill_toggles: _spill_toggles[key].set_pressed_no_signal(_option_on(key))
	if _hybrid_slot != null: _hybrid_slot.set_value_no_signal(int(options.get(HYBRID_SLOT_KEY,0)))
	_update_wave_controls()
	_sync_studio_solver()

func _reset_wave_defaults() -> void:
	_wave_preset.select(0)
	_select_wave_preset(0)

func _revert_wave() -> void:
	if not host.pending_microscenario_apply.is_empty():
		_wave_notice.text = "Wait for the current solver application before reverting requested settings."
		return
	var context: Dictionary = host.tower_context
	var wave: Dictionary = context.get("wave_flow",{})
	if wave.is_empty():
		_wave_notice.text = "No native configuration has been published yet."
		return
	# Validate the new readback BEFORE changing any requested setting. An older
	# enabled-Hybrid runtime cannot truthfully report a missing slot as zero.
	var hybrid: Variant = wave.get("hybrid",{})
	if not hybrid is Dictionary or not hybrid.get("enabled") is int or int(hybrid.enabled) not in [0,1] \
			or (hybrid.has("slot") and (not hybrid.slot is int or int(hybrid.slot)<0 or int(hybrid.slot)>32)) \
			or (int(hybrid.enabled)==1 and (not hybrid.has("slot") \
			or not hybrid.get("compress_deep") is int or int(hybrid.compress_deep)<1 \
			or int(hybrid.compress_deep)>HYBRID_DEEP_CAP_STOCK)):
		_wave_notice.text = "Native Hybrid readback is incomplete; requested values were not changed. Rebuild the source-matched runtime."
		return
	var values := {}
	for spec: Array in WAVE_SPINS:
		var value: Variant = _native_wave_value(wave,str(spec[0]))
		if value == null:
			_wave_notice.text = "Native readback is incomplete; requested values were not changed. Rebuild the source-matched runtime."
			return
		values[spec[0]] = value
	if not wave.get("enabled") is bool or not wave.get("workers_requested") is int:
		_wave_notice.text = "Native solver/worker readback is incomplete; requested values were not changed."
		return
	var on := bool(wave.get("enabled",false))
	if not on: _restore_non_wave_options()
	else:
		# Ballistic Water and Face release are read back from the running World.
		var construction: Dictionary = wave.get("construction_options",{})
		for item: Array in [["workbench_ballistic",_ballistic],["workbench_face_release",_face]]:
			var applied := bool(construction.get(item[0],false))
			host.workbench_water_options[item[0]] = applied
			var toggle: CheckButton = item[1]
			toggle.set_pressed_no_signal(applied)
		host.workbench_water_options["workbench_inertial_signed"] = false
		_signed.set_pressed_no_signal(false)
		_workbench._liquids.normalize_water.set_pressed_no_signal(false)
	host.workbench_water_options["workbench_wave_flow"] = on
	_wave.set_pressed_no_signal(on)
	for spec: Array in WAVE_SPINS:
		var key: String = spec[0]
		var value := int(values[key])
		host.workbench_water_options[key] = value
		_wave_fields[key].set_value_no_signal(value)
	var spill: Dictionary = wave.get("spill",{})
	for spec: Array in SPILL_SWITCHES:
		if spill.get(spec[2]) is bool:
			host.workbench_water_options[spec[0]] = bool(spill[spec[2]])
			_spill_toggles[spec[0]].set_pressed_no_signal(bool(spill[spec[2]]))
	for spec: Array in SPILL_SPINS:
		if spill.get(spec[6]) is int:
			host.workbench_water_options[spec[0]] = int(spill[spec[6]])
			_spill_fields[spec[0]].set_value_no_signal(int(spill[spec[6]]))
	host.workbench_water_options.erase(HYBRID_SLOT_KEY)
	if int(hybrid.get("enabled",0)) == 1 and int(hybrid.get("slot",0)) > 0:
		host.workbench_water_options[HYBRID_SLOT_KEY] = int(hybrid.slot)
	host.workbench_water_options.erase(HYBRID_DEEP_CAP_KEY)
	if int(hybrid.enabled) == 1 and int(hybrid.compress_deep) != HYBRID_DEEP_CAP_STOCK:
		host.workbench_water_options[HYBRID_DEEP_CAP_KEY] = int(hybrid.compress_deep)
	if _hybrid_slot != null: _hybrid_slot.set_value_no_signal(int(host.workbench_water_options.get(HYBRID_SLOT_KEY,0)))
	_unsay()
	for key: String in host.WAVE_SPOKEN+host.WAVE_SPILL_SPOKEN:
		if on and wave.get("law",{}).has(key): host.workbench_water_options[key] = int(wave.law[key])
	if context.get("liquid_solver_policy",{}).has("envelope"):
		_workbench._liquids.requested_policy = PackedInt32Array(context.liquid_solver_policy.envelope)
		_workbench._liquids._dirty = false
		var family := _requested_water_family()
		if family == "inertial_cellular_v1" and context.get("water_spray",{}).get("inertial_signed") is bool:
			_inertial_signed_preference = context.water_spray.inertial_signed
		_stage_inertial_signed(family if not on else "")
	var workers := int(wave.get("workers_requested",1))
	_worker_threads.set_value_no_signal(workers)
	host.workbench_water_options["workbench_worker_threads"] = workers
	_update_wave_controls()
	_fallback_message = "Requested solver, workers and Wave values restored from native readback. Native World unchanged."
	_wave_notice.text = _fallback_message

func _comparison_refused(reason: String) -> bool:
	_fallback_message = reason
	_wave_notice.text = reason
	return false

func _request_comparison() -> bool:
	var index := _scene_picker.selected
	if index < 0 or index >= ComparisonScenes.SCENES.size():
		return _comparison_refused("Choose a Water comparison scene before Load / reset.")
	if _workbench == null or _workbench.applied.is_empty() or _workbench.busy() \
			or not host.pending_microscenario_apply.is_empty():
		return _comparison_refused("Wait for the current owner transaction before replacing the canvas.")
	var scene: Dictionary = ComparisonScenes.SCENES[index]
	var state: Dictionary = host.simulation_worker.paint_state()
	if int(state.get("generation",-1)) < 0:
		return _comparison_refused("An acknowledged native World is required before replacing the canvas.")
	_pending_comparison = {"id":str(scene.id),"generation":int(state.get("generation",-1))}
	_comparison_confirmation.dialog_text = "Load %s?\nThe current authored canvas, its editing history and any Strata layers will be replaced.\nThe selected Water solver and staged tuning will be applied. Save your start first if needed." % str(scene.label)
	_comparison_confirmation.popup_centered_clamped(Vector2i(640,230),0.9)
	return true

func _confirm_comparison() -> void:
	var request := _pending_comparison.duplicate()
	_pending_comparison.clear()
	if request.is_empty(): return
	var state: Dictionary = host.simulation_worker.paint_state()
	if int(state.get("generation",-1)) != int(request.generation):
		_comparison_refused("The native World changed while confirmation was open. Review the current canvas and choose Load / reset again.")
		return
	_install_comparison(str(request.id))

# The programme-level load remains available to source-bound qualification;
# ordinary UI replacement must use the explicit confirmation route above.
func _load_comparison() -> bool:
	var index := _scene_picker.selected
	if index < 0 or index >= ComparisonScenes.SCENES.size():
		return _comparison_refused("Choose a Water comparison scene before Load / reset.")
	return _install_comparison(str(ComparisonScenes.SCENES[index].id))

func _install_comparison(scene_id: String) -> bool:
	var scene := ComparisonScenes.description(scene_id)
	if scene.is_empty(): return _comparison_refused("The selected Water comparison scene is unavailable.")
	if not _workbench.load_water_comparison(scene_id):
		_fallback_message = str(_workbench.message)
		_wave_notice.text = _fallback_message
		return false
	_wave_request_serial = int(host.pending_microscenario_apply.get("serial",0))
	_fallback_message = "Preparing %s with requested solver / tuning. %s" % [scene.label,scene.help]
	_wave_notice.text = _fallback_message
	return true

# Somebody picks a water here. A map that only borrowed one then has nothing to give back.
func _chose() -> void:
	if host.pending_microscenario_apply.is_empty(): water_chosen.emit()

func _set_wave(on: bool) -> void:
	_chose()
	if not host.pending_microscenario_apply.is_empty():
		_wave.set_pressed_no_signal(_option_on("workbench_wave_flow"))
		_wave_notice.text = "Wait for the current solver application before changing the requested solver."
		return
	var restored := PackedInt32Array()
	if not on and not _non_wave_policy.is_empty():
		var selection := _restore_water_selection()
		if not selection.get("accepted",false):
			_wave.set_pressed_no_signal(_option_on("workbench_wave_flow"))
			_wave_notice.text = str(selection.get("refusal",{}).get("detail","Previous Water selection could not be restored."))
			return
		restored = PackedInt32Array(selection.request)
	if on and not _option_on("workbench_wave_flow"):
		_remember_inertial_signed()
		# Ballistic Water and Face release are shared by every law and stay as
		# chosen; only the non-Wave liquid policy and normalization are kept aside.
		_non_wave_options = {"normalize_water":false}
		if _workbench._liquids != null:
			_non_wave_policy = _workbench._liquids.requested_policy.duplicate()
			_non_wave_options.normalize_water = _workbench._liquids.normalize_water.button_pressed
	host.workbench_water_options["workbench_wave_flow"] = on
	if on:
		if not _stage_solver("freemass_v1","reference",false):
			_wave.set_pressed_no_signal(false)
			host.workbench_water_options["workbench_wave_flow"] = false
			_update_wave_controls()
			return
		_signed.set_pressed_no_signal(false)
		host.workbench_water_options["workbench_inertial_signed"] = false
		_workbench._liquids.normalize_water.set_pressed_no_signal(false)
		_fallback_message = "Wave Flow staged on the FreeMass carrier; Apply solver / tuning to rebuild."
		_show_controls(_wave_window)
	else:
		_restore_non_wave_options()
		if not restored.is_empty() and _workbench._liquids != null:
			_workbench._liquids.requested_policy = restored
			_workbench._liquids._dirty = true
		_stage_inertial_signed(_requested_water_family())
		_fallback_message = "Wave Flow staged off; previous Water selection restored. Other liquid settings retained. Apply solver / tuning to rebuild."
	_wave_notice.text = _fallback_message
	_update_wave_controls()

func _restore_water_selection() -> Dictionary:
	# The saved policy remembers Water's dormant law/parameters only. Other
	# liquids and shared families may have been edited and applied during Wave.
	var liquids: Control = _workbench._liquids
	if liquids.bridge == null or not liquids.bridge.has_method(&"liquid_policy_restore_assignment"):
		return {"accepted":false,"refusal":{"detail":"Restoring the Water selection requires the source-matched native runtime."}}
	return liquids.bridge.liquid_policy_restore_assignment(
		liquids.requested_policy,_non_wave_policy,CyberCellWorld.WATER)

func _restore_non_wave_options() -> void:
	if _non_wave_options.is_empty(): return
	if _workbench._liquids != null:
		_workbench._liquids.normalize_water.set_pressed_no_signal(bool(_non_wave_options.normalize_water))
	_non_wave_options.clear()

func _requested_water_family() -> String:
	if _workbench == null or _workbench._liquids == null or _workbench._liquids.bridge == null: return ""
	var validation: Dictionary = _workbench._liquids.bridge.validate_liquid_policy(_workbench._liquids.requested_policy)
	for assignment: Dictionary in validation.get("receipt",{}).get("assignments",[]):
		if int(assignment.get("material",-1)) == CyberCellWorld.WATER:
			return str(assignment.get("applied_family",""))
	return ""

# An explicit family in Advanced is also a staged Water law selection.
func stage_advanced_water_family() -> void:
	_chose()
	if not _option_on("workbench_wave_flow"): return
	host.workbench_water_options.workbench_wave_flow = false
	_wave.set_pressed_no_signal(false)
	_restore_non_wave_options()
	_stage_inertial_signed(_requested_water_family())
	_update_wave_controls()
	_sync_studio_solver()

func _choose_studio_solver(index: int) -> void:
	_chose()
	var admitted := false
	match index:
		0: admitted = _stage_solver("freemass_v1","reference")
		1:
			_wave.button_pressed = true
			admitted = _option_on("workbench_wave_flow")
		2: admitted = _stage_solver("pressure_flow_v1","reference")
		3: admitted = _stage_solver("pressure_flow_v1","cached")
		4: admitted = _stage_solver("pressure_flow_v1","cached_dormant")
		5: admitted = _stage_solver("inertial_cellular_v1","reference")
	if not admitted:
		_fallback_message = "Requested Water law was not staged. Check the refusal/status before applying."
		_wave_notice.text = _fallback_message
	_sync_studio_solver()

func _sync_studio_solver() -> void:
	if _studio_solver.item_count == 0: return
	var option := 6 # other/whole-cell policy is available in Advanced.
	if _option_on("workbench_wave_flow"):
		option = 1
	else:
		var family := _requested_water_family()
		var variant := "reference"
		if _workbench != null and _workbench._liquids != null and _workbench._liquids.bridge != null:
			var checked: Dictionary = _workbench._liquids.bridge.validate_liquid_policy(_workbench._liquids.requested_policy)
			for assignment: Dictionary in checked.get("receipt",{}).get("assignments",[]):
				if int(assignment.get("material",-1)) == CyberCellWorld.WATER:
					variant = str(assignment.get("applied_variant","reference"))
					break
		match family:
			"freemass_v1": option = 0
			"inertial_cellular_v1": option = 5
			"pressure_flow_v1":
				option = 2 if variant == "reference" else (3 if variant == "cached" else 4)
	_studio_solver.select(option)

func _remember_inertial_signed() -> void:
	if not _option_on("workbench_wave_flow") and _requested_water_family() == "inertial_cellular_v1":
		_inertial_signed_preference = _option_on("workbench_inertial_signed")

func _stage_inertial_signed(family: String) -> void:
	# Keep the Inertial preference separate from the construction request: a
	# different selected law must never inherit this Inertial-only option.
	var on := family == "inertial_cellular_v1" and _inertial_signed_preference
	host.workbench_water_options["workbench_inertial_signed"] = on
	_signed.set_pressed_no_signal(on)

func _update_wave_controls() -> void:
	var enabled := _option_on("workbench_wave_flow")
	for value: Variant in _wave_fields.values():
		var field: SpinBox = value
		field.editable = enabled
	_wave_preset.disabled = not enabled
	if _max_over_ledge != null: _max_over_ledge.disabled = not enabled
	var spill_on := enabled and _option_on("workbench_wave_spill")
	if not (spill_on and _option_on("workbench_wave_hybrid")):
		host.workbench_water_options.erase(HYBRID_DEEP_CAP_KEY)
	for toggle: CheckButton in _spill_toggles.values(): toggle.disabled = not enabled
	_spill_toggles.workbench_wave_spill_full_face.disabled = not (spill_on and _option_on("workbench_wave_spill_parcels"))
	if _hybrid_slot != null: _hybrid_slot.editable = spill_on and _option_on("workbench_wave_hybrid")
	for key: String in _spill_fields:
		var spill_field: SpinBox = _spill_fields[key]
		# Blobs also shapes generic Ballistic Water meeting falling spill Water.
		var parcels := _option_on("workbench_wave_spill_parcels") or (key == "workbench_wave_spill_blobs" and _option_on("workbench_ballistic"))
		spill_field.editable = spill_on and (parcels or key not in SPILL_PARCEL_KEYS)
	# Spill owns exposed faces under Wave: Face release cannot run beside it.
	if spill_on and _option_on("workbench_face_release"):
		host.workbench_water_options["workbench_face_release"] = false
		_face.set_pressed_no_signal(false)
	_face.disabled = spill_on
	# These settings belong to the non-Wave laws and stay staged for returning
	# to them. Wave tuning never rewrites their stored numeric values.
	for toggle: CheckButton in [_signed,_pf_gas,_pf_c2048,_pf_fast_gas,_pf_bulk,_pf_pour,_pf_inertia]:
		toggle.disabled = enabled
	if is_instance_valid(_pf_pour_rate): _pf_pour_rate.editable = not enabled
	if _workbench != null and _workbench._liquids != null:
		_workbench._liquids.normalize_water.disabled = enabled

func adopt_marine_construction(accepted: Dictionary) -> void:
	# Only an acknowledged fresh marine start or voyage calls this. A retained
	# Apply keeps the owner's staging. Do not make the next worker/tuning Apply
	# accidentally select the Water law that preceded this scenario.
	for key: String in accepted:
		if key.begins_with("workbench_wave_") or key.begins_with("workbench_face_") \
				or key.begins_with("workbench_pressure_") or key.begins_with("pressure_") \
				or key in ["workbench_ballistic","workbench_inertial_signed","workbench_fine_cores","workbench_worker_threads"]:
			host.workbench_water_options[key] = accepted[key]
	for item: Array in [["workbench_wave_flow",_wave],["workbench_ballistic",_ballistic],
			["workbench_face_release",_face],["workbench_inertial_signed",_signed],["workbench_fine_cores",_fine],
			["pressure_bulk_transport",_pf_bulk],["pressure_bulk_inertia",_pf_inertia]]:
		var toggle: CheckButton = item[1]
		toggle.set_pressed_no_signal(_option_on(item[0]))
	for controls: Dictionary in [_wave_fields,_spill_fields]:
		for key: String in controls:
			if accepted.has(key): controls[key].set_value_no_signal(accepted[key])
	if not accepted.has(HYBRID_SLOT_KEY): host.workbench_water_options.erase(HYBRID_SLOT_KEY)
	if not accepted.has(HYBRID_DEEP_CAP_KEY): host.workbench_water_options.erase(HYBRID_DEEP_CAP_KEY)
	if _hybrid_slot != null: _hybrid_slot.set_value_no_signal(int(host.workbench_water_options.get(HYBRID_SLOT_KEY,0)))
	for key: String in _spill_toggles:
		if accepted.has(key): _spill_toggles[key].set_pressed_no_signal(accepted[key])
	if accepted.has("workbench_worker_threads"): _worker_threads.set_value_no_signal(accepted.workbench_worker_threads)
	_pf_c2048.set_pressed_no_signal(int(host.workbench_water_options.get("pressure_gas_compartment_capacity",1024)) == 2048)
	_pf_fast_gas.set_pressed_no_signal(int(host.workbench_water_options.get("pressure_gas_cadence",1)) > 1)
	_set_pf_pour_rate(int(host.workbench_water_options.get("pressure_bulk_ballistic_pour",0)))
	_non_wave_policy = PackedInt32Array()
	_non_wave_options.clear()
	_update_wave_controls()
	_sync_studio_solver()

func _set_pf_bulk(on: bool) -> void:
	host.workbench_water_options["pressure_bulk_transport"] = on
	# Imported marine starts retain the donor alias for exact voyage receipts.
	# One ordinary UI action must update that same requested setting atomically.
	if host.workbench_water_options.has("workbench_pressure_bulk"):
		host.workbench_water_options["workbench_pressure_bulk"] = on

func _set_pf_pour_rate(rate: int) -> void:
	host.workbench_water_options["pressure_bulk_ballistic_pour"] = rate
	_pf_pour.set_pressed_no_signal(rate > 0)
	if is_instance_valid(_pf_pour_rate): _pf_pour_rate.set_value_no_signal(rate)

# Stage an entire profile rather than depending on the previous transport toggle history.
# Gas policy, worker pool, other liquid assignments and authored cells are not replaced.
func stage_water_profile(index: int) -> bool:
	_chose()
	if index < 0 or index >= WATER_PROFILES.size():
		return _comparison_refused("Choose an available Water profile before staging.")
	if not host.pending_microscenario_apply.is_empty():
		return _comparison_refused("Wait for the current solver application before staging a Water profile.")
	if index == 6:
		stage_fast_lip_drain()
		return _option_on("workbench_wave_flow")
	var entry: Array = WATER_PROFILES[index]
	if bool(entry[1]):
		if not _option_on("workbench_wave_flow"): _set_wave(true)
		if not _option_on("workbench_wave_flow"): return false
		_wave.set_pressed_no_signal(true)
		if index == 11:
			# The historical v2 reference has no gameplay spill or parcel overlay.
			_select_wave_preset(0)
			_set_spill("workbench_wave_spill",false)
			_construction("workbench_ballistic",false)
			_ballistic.set_pressed_no_signal(false)
			_construction("workbench_face_release",false)
			_face.set_pressed_no_signal(false)
		else:
			for i: int in WAVE_PRESETS.size():
				if WAVE_PRESETS[i].get("gameplay",false): _select_wave_preset(i)
		var overrides := {}
		# Only the hybrid profiles request the #1015 transport.
		_set_spill("workbench_wave_hybrid",false)
		if index == 12 or index == 13:
			stage_wave_hybrid(HYBRID_SMOOTH_SLOT if index == 13 else 0)
			return true
		if index == 10:
			overrides = {"workbench_wave_coast":128,"workbench_wave_substeps":2,"workbench_wave_spill_launch_speed":384,"workbench_wave_spill_launch_budget":512}
		for key: String in overrides:
			host.workbench_water_options[key] = int(overrides[key])
			if _wave_fields.has(key): _wave_fields[key].set_value_no_signal(int(overrides[key]))
			if _spill_fields.has(key): _spill_fields[key].set_value_no_signal(int(overrides[key]))
	else:
		var family := "freemass_v1" if index == 0 else "pressure_flow_v1"
		var variant := "reference" if index == 0 else "cached_dormant"
		if not _stage_solver(family,variant): return false
		_set_spill("workbench_wave_hybrid",false)
		_set_pf_bulk(bool(entry[2]))
		_pf_bulk.set_pressed_no_signal(bool(entry[2]))
		_set_pf_pour_rate(int(entry[3]))
		host.workbench_water_options["pressure_bulk_inertia"] = bool(entry[4])
		_pf_inertia.set_pressed_no_signal(bool(entry[4]))
		var ballistic := int(entry[3]) > 0
		_construction("workbench_ballistic",ballistic)
		_ballistic.set_pressed_no_signal(ballistic)
		_construction("workbench_face_release",false)
		_face.set_pressed_no_signal(false)
	_update_wave_controls()
	_sync_studio_solver()
	_fallback_message = "%s staged; Apply or Load / reset. Native World unchanged." % str(entry[0])
	_wave_notice.text = _fallback_message
	return true

func _stage_plain_freemass() -> void:
	_stage_solver("freemass_v1","reference")

func _stage_solver(family: String, variant: String, announce: bool = true) -> bool:
	if not host.pending_microscenario_apply.is_empty():
		if announce: _wave_notice.text = "Wait for the current solver application before choosing another solver."
		return false
	var ui: Control = host.shared_workbench
	if ui == null or ui.applied.is_empty() or ui._liquids == null:
		if announce: _wave_notice.text = "No installed Workbench liquid policy to stage."
		return false
	var bridge: Variant = ui._liquids.bridge
	if bridge == null: return false
	var staged: PackedInt32Array = ui._liquids.requested_policy
	if announce and _option_on("workbench_wave_flow") and not _non_wave_policy.is_empty():
		var selection := _restore_water_selection()
		if not selection.get("accepted",false):
			_wave_notice.text = str(selection.get("refusal",{}).get("detail","Previous Water selection could not be restored."))
			return false
		staged = PackedInt32Array(selection.request)
	if staged.is_empty(): staged = PackedInt32Array(ui.applied.liquid_policy)
	for option: Dictionary in bridge.liquid_policy_assignment_choices(staged,CyberCellWorld.WATER):
		if option.get("family","") == family and option.get("variant","") == variant and option.get("accepted",false):
			if announce: _remember_inertial_signed()
			ui._liquids.requested_policy = PackedInt32Array(option.request)
			ui._liquids._dirty = true
			if announce:
				_wave.set_pressed_no_signal(false)
				host.workbench_water_options["workbench_wave_flow"] = false
				_restore_non_wave_options()
				_stage_inertial_signed(family)
				_update_wave_controls()
			if announce:
				_fallback_message = "%s/%s staged; Apply solver / tuning to rebuild." % [family.trim_suffix("_v1"),variant]
				_wave_notice.text = _fallback_message
			return true
	if announce: _wave_notice.text = "%s/%s is not admitted for Water in this policy." % [family,variant]
	return false

func _apply_wave() -> bool:
	if _workbench == null or not _workbench.has_method(&"apply_liquids"):
		_wave_notice.text = "Workbench liquid rebuild is unavailable."
		return false
	if _workbench.apply_liquids():
		_wave_request_serial = int(host.pending_microscenario_apply.get("serial",0))
		_fallback_message = "Preparing Workbench liquid solver/tuning… retained cells stay; Wave momentum resets."
		_wave_notice.text = _fallback_message
		return true
	_fallback_message = str(_workbench.message)
	_wave_notice.text = _fallback_message
	return false

func _construction(key: String, on: bool) -> void:
	if key == "workbench_inertial_signed": _inertial_signed_preference = on
	host.workbench_water_options[key] = on

func _set_pressure_gas(on: bool) -> void:
	var ui: Control = host.shared_workbench
	if ui == null or ui.applied.is_empty() or ui._liquids == null: return
	var bridge: Variant = ui._liquids.bridge
	if bridge == null or not bridge.has_method(&"liquid_policy_with_pressure_gas"): return
	var staged: PackedInt32Array = ui._liquids.requested_policy
	if staged.is_empty(): staged = PackedInt32Array(ui.applied.liquid_policy)
	var result: Dictionary = bridge.liquid_policy_with_pressure_gas(staged, on)
	if result.get("accepted", false):
		ui._liquids.requested_policy = PackedInt32Array(result.request)
		ui._liquids._dirty = true
		_status.text = "PressureFlow gas %s staged; Apply solver / tuning to rebuild." % ("on" if on else "off")
	else:
		_status.text = "PressureFlow gas refused: %s" % str(result.get("refusal", {}).get("detail", "no active PressureFlow"))

func request(settings: Dictionary) -> bool:
	if host == null or host.simulation_worker == null or not host.simulation_worker.has_method(&"queue_water_spray"):
		return false
	_requested.merge(settings, true)
	return host.simulation_worker.queue_water_spray(settings)

func refresh(context: Dictionary) -> void:
	_sync_studio_solver()
	_refresh_wave(context)
	var spray: Dictionary = context.get("water_spray", {})
	if spray.is_empty():
		_status.text = "Water spray · awaiting native status"
		return
	var applied: Dictionary = spray.get("settings", {})
	var pending := []
	for key: String in _requested:
		if applied.has(key) and str(applied[key]) != str(_requested[key]): pending.append(key)
	var has_ballistic: bool = spray.get("ballistic_enabled", false)
	var worker: Variant = host.simulation_worker if host != null else null
	if has_ballistic and not _had_ballistic and not pending.is_empty() and worker != null and worker.has_method(&"queue_water_spray"):
		worker.queue_water_spray(_requested.duplicate(true))
	_had_ballistic = has_ballistic
	var receipt: Dictionary = spray.get("receipt", {})
	var refusal: String = str(receipt.get("refusal", ""))
	var ledger: Dictionary = spray.get("ledger", {})
	var tick: Dictionary = spray.get("last_coupling", {})
	var spray_line := "Water spray · ballistic %s · IN-B1 %s · live %d/%d · in flight %d · launched %d (+%d lifted) · injected %d · deposited %d · surface %d · bodies hit %d · refused %d%s%s" % [
		"on" if spray.get("ballistic_enabled", false) else "off", "on" if spray.get("inertial_signed", false) else "off",
		int(spray.get("live", 0)), int(spray.get("capacity", 0)), int(spray.get("in_flight_quantity", 0)),
		int(ledger.get("launched_parcels", 0)), int(spray.get("totals", {}).get("lifted", 0)),
		int(ledger.get("injected_parcels", 0)), int(ledger.get("deposited_parcels", 0)),
		int(ledger.get("surface_entries", 0)), int(ledger.get("body_contacts", 0)),
		int(ledger.get("refused_launches", 0)) + int(spray.get("totals", {}).get("refused", 0)),
		(" · pending " + ",".join(pending)) if not pending.is_empty() else "",
		(" · refused: " + refusal) if not refusal.is_empty() else ""]
	spray_line += " · this tick %d launched, %d budget hits" % [int(tick.get("launched", 0)), int(tick.get("budget_hits", 0))]
	_status.text = spray_line
	_status.tooltip_text = spray_line

func _refresh_wave(context: Dictionary) -> void:
	var wave: Dictionary = context.get("wave_flow",{})
	if wave.is_empty() or not wave.get("enabled") is bool:
		_pf_transport_applied.text = "Applied PF transport: native readback unavailable"
		_wave_status.text = "Applied Water: awaiting native readback. Requested controls are not evidence of activation."
		_wave_dialog_status.text = _wave_status.text
		for label: Label in _wave_applied_fields.values(): label.text = "native unavailable"
		return
	var construction: Dictionary = wave.get("construction_options",{})
	_pf_transport_applied.text = "Applied PF transport: bulk %s · pour %s · inertia %s · ballistic pool %s%s" % [
		str(construction.get("pressure_bulk_transport","unavailable")),str(construction.get("pressure_bulk_ballistic_pour","unavailable")),
		str(construction.get("pressure_bulk_inertia","unavailable")),str(wave.get("spill",{}).get("parcels_capacity","unavailable")),
		" · inactive for Wave" if bool(wave.enabled) else ""]
	var active := bool(wave.get("enabled",false))
	var requested := _option_on("workbench_wave_flow")
	var changes: Array[String] = []
	if not host.workbench_water_options.get("workbench_wave_flow",false) is bool: changes.append("invalid Wave selection")
	if active != requested: changes.append("Wave selection")
	var actual_values: Array[String] = []
	for spec: Array in WAVE_SPINS:
		var key: String = spec[0]
		var native_value: Variant = _native_wave_value(wave,key)
		var value := int(native_value) if native_value != null else 0
		var requested_value: Variant = host.workbench_water_options.get(key,spec[5])
		var staged := int(requested_value) if requested_value is int else 0
		var label: Label = _wave_applied_fields[key]
		label.text = "native %d%s" % [value,"" if active else " (off)"] if native_value != null else "native unavailable"
		var different := requested and (not active or native_value == null or not requested_value is int or value != staged)
		label.modulate = Color(1.0,0.76,0.38) if different else Color(0.72,0.90,0.80)
		if different: changes.append(str(spec[1]))
		actual_values.append("%s: requested %s; %s" % [spec[1],str(requested_value),label.text])
	_refresh_spill(wave,requested,changes,actual_values)
	if requested and wave.get("law") is Dictionary:
		for key: String in host.WAVE_SPOKEN+(host.WAVE_SPILL_SPOKEN if _option_on("workbench_wave_spill") else []):
			var asked: Variant = host.workbench_water_options.get(key,WaterLaws.UNSAID[key])
			var runs: Variant = wave.law.get(key,WaterLaws.UNSAID[key])
			if asked == runs and asked == WaterLaws.UNSAID[key]: continue
			if asked != runs: changes.append(WaterLaws.short(key))
			actual_values.append("%s: requested %s; native %s" % [WaterLaws.short(key),asked,runs])
	var native_workers := int(wave.get("workers_requested",1))
	if not host.workbench_water_options.has("workbench_worker_threads"):
		_worker_threads.set_value_no_signal(clampi(native_workers,1,32))
	var worker_request: Variant = host.workbench_water_options.get("workbench_worker_threads",native_workers)
	var requested_workers := int(worker_request) if worker_request is int else 0
	if not worker_request is int or requested_workers != native_workers: changes.append("Pool workers")
	var applied_name := str(_workbench._water_identity(context))
	var requested_rounds: Variant = host.workbench_water_options.get("workbench_wave_substeps",1)
	var requested_name := "Wave OFF"
	if requested:
		requested_name = "Wave ON ×%d" % requested_rounds if requested_rounds is int else "Wave ON · invalid rounds"
	if _workbench._liquids != null and _workbench._liquids.bridge != null:
		var policy: PackedInt32Array = _workbench._liquids.requested_policy
		var native_settings: Dictionary = context.get("liquid_solver_policy",{})
		var native_policy := PackedInt32Array(native_settings.get("envelope",[]))
		if not policy.is_empty() and policy != native_policy: changes.append("Water policy")
		var validation: Dictionary = _workbench._liquids.bridge.validate_liquid_policy(policy)
		if not validation.get("accepted",false): changes.append("invalid Water policy")
		# Apply consumes the effective radius after the policy's minimum. Show
		# both the picker and effective request, then compare to the real World.
		var requested_radius: int = _workbench._liquids.geometry_picker.get_selected_id()
		var minimum_radius: int = int(validation.get("receipt",{}).get("minimum_rule_radius",2))
		var effective_radius: int = maxi(requested_radius,minimum_radius)
		var native_radius: Variant = native_settings.get("maximum_rule_radius")
		if not native_radius is int or native_radius != effective_radius: changes.append("Rule radius")
		actual_values.append("Rule radius: requested %d; effective %d (policy minimum %d); native %s" % [
			requested_radius,effective_radius,minimum_radius,str(native_radius) if native_radius is int else "unavailable"])
		# Rounding is a one-shot construction action, not a persistent law flag.
		# Even zero net mass change must wait for its successful native receipt.
		if _workbench._liquids.normalize_water.button_pressed:
			changes.append("Round Water on next Apply")
			actual_values.append("Water rounding: requested for next Apply; not yet consumed")
		if not requested:
			for assignment: Dictionary in validation.get("receipt",{}).get("assignments",[]):
				if int(assignment.get("material",-1)) == CyberCellWorld.WATER:
					requested_name = "%s/%s" % [str(assignment.get("applied_family","")).trim_suffix("_v1"),assignment.get("applied_variant","")]
	_construction_status(wave,changes,actual_values)
	var pending: bool = not host.pending_microscenario_apply.is_empty()
	if _wave_request_serial > 0 and not pending:
		_wave_request_serial = 0
		if not str(host.microscenario_error).is_empty():
			_fallback_message = "Refused · " + str(host.microscenario_error)
			if active and not requested:
				_fallback_message += " Running Wave World unchanged. Load / reset scene starts the requested solver from authored cells (replaces current simulation)."
		else:
			_fallback_message = "Native rebuild completed. " + ("Requested selection/values match native readback." if changes.is_empty() else "Some requested values differ; inspect highlighted native values.")
		_wave_notice.text = _fallback_message
	var outcome := "PREPARING" if pending else ("APPLIED · active settings match" if changes.is_empty() else "STAGED · %d differences" % changes.size())
	var refusal := str(host.microscenario_error)
	if not pending and not refusal.is_empty(): outcome = "REFUSED · " + refusal
	var worker_failed: bool = host.simulation_worker != null and host.simulation_worker.has_failed()
	if worker_failed or not bool(wave.get("healthy",true)):
		outcome = "NATIVE WORLD FAILED · displayed values are last completed native readback"
		_pf_transport_applied.text += " · LAST COMPLETED READBACK (World failed)"
	_wave_status.text = "Applied: %s%s · requested: %s · %s\nNative tick %d · Wave ticks/rounds %d/%d · pool %d (request %d), observed %d, peak %d · %.3f ms · %d chunks / %d tasks" % [
		applied_name," · %d rounds/tick" % int(wave.get("substeps",1)) if active else " · Wave OFF",requested_name,outcome,
		int(wave.get("completed_tick",0)),int(wave.get("ticks",0)),int(wave.get("rounds",0)),native_workers,requested_workers,
		int(wave.get("workers_observed",0)),int(wave.get("maximum_participants",0)),float(wave.get("native_tick_ms",0.0)),
		int(wave.get("last_solved_chunks",0)),int(wave.get("last_tasks",0))]
	_wave_status.tooltip_text = _wave_status.text + "\n" + _fallback_message \
		+ ("\nStaged differences: " + ", ".join(changes) if not changes.is_empty() else "") + "\n" + "\n".join(actual_values) \
		+ "\nWave storage %d bytes · capacity refusals %d · quantity %s · generation %d\nObserved participants are native task claimants, not CPU utilization. Timings are complete native ticks." % [
			int(wave.get("storage_bytes",0)),int(wave.get("capacity_refusals",0)),str(wave.get("water_quantity","?")),int(wave.get("session_generation",0))]
	_wave_dialog_status.text = _wave_status.text
	_wave_dialog_status.tooltip_text = _wave_status.tooltip_text

func _refresh_spill(wave: Dictionary, wave_requested: bool, changes: Array[String], actual_values: Array[String]) -> void:
	var spill: Dictionary = wave.get("spill",{})
	if not spill.get("enabled") is bool:
		for label: Label in _spill_applied.values(): label.text = "native unavailable"
		_spill_status.text = "Waterwall spill · this runtime does not report spill; rebuild the source-matched runtime."
		if wave_requested and _option_on("workbench_wave_spill"): changes.append("Waterwall spill")
		return
	# A spill request only travels with Wave: staged values under another law
	# are dormant, exactly like dormant Wave tuning.
	var spill_requested := wave_requested and _option_on("workbench_wave_spill")
	for spec: Array in SPILL_SWITCHES:
		var key: String = spec[0]
		var staged := wave_requested and _option_on(key)
		var label: Label = _spill_applied[key]
		if not spill.get(spec[2]) is bool:
			label.text = "native unavailable"
			if staged: changes.append(str(spec[1]))
			actual_values.append("%s: %s" % [spec[1],label.text])
			continue
		var native_value := bool(spill[spec[2]])
		label.text = "native %s" % ("on" if native_value else "off")
		label.modulate = Color(1.0,0.76,0.38) if native_value != staged else Color(0.72,0.90,0.80)
		if native_value != staged: changes.append(str(spec[1]))
		actual_values.append("%s: requested %s; native %s" % [spec[1],"on" if staged else "off","on" if native_value else "off"])
	for spec: Array in SPILL_SPINS:
		var key: String = spec[0]
		var native_value: Variant = spill.get(spec[6])
		var requested_value: Variant = host.workbench_water_options.get(key,spec[5])
		var label: Label = _spill_applied[key]
		label.text = "native %d" % int(native_value) if native_value is int else "native unavailable"
		# Without Ballistic release the native release budget is zero by design.
		var dormant := key == "workbench_wave_spill_launch_budget" and not _option_on("workbench_wave_spill_parcels")
		var different := spill_requested and not dormant and (not native_value is int or not requested_value is int or int(native_value) != int(requested_value))
		label.modulate = Color(1.0,0.76,0.38) if different else Color(0.72,0.90,0.80)
		if different: changes.append(str(spec[1]))
		actual_values.append("%s: requested %s; %s" % [spec[1],str(requested_value),label.text])
	if _hybrid_slot_applied != null:
		var hybrid: Dictionary = wave.get("hybrid",{})
		var native_slot: Variant = hybrid.get("slot")
		var requested_slot := int(host.workbench_water_options.get(HYBRID_SLOT_KEY,0))
		_hybrid_slot_applied.text = "native %d" % int(native_slot) if native_slot is int else "native unavailable"
		var slot_different := wave_requested and _option_on("workbench_wave_hybrid") and (not native_slot is int or int(native_slot) != requested_slot)
		_hybrid_slot_applied.modulate = Color(1.0,0.76,0.38) if slot_different else Color(0.72,0.90,0.80)
		if slot_different: changes.append("Drain slot")
		actual_values.append("Drain slot: requested %d; %s" % [requested_slot,_hybrid_slot_applied.text])
		var native_cap: Variant = hybrid.get("compress_deep")
		var requested_cap := int(host.workbench_water_options.get(HYBRID_DEEP_CAP_KEY,HYBRID_DEEP_CAP_STOCK))
		if requested_cap != HYBRID_DEEP_CAP_STOCK or (int(hybrid.get("enabled",0)) == 1 and native_cap is int and int(native_cap) != HYBRID_DEEP_CAP_STOCK):
			actual_values.append("Hybrid deep cap: requested %d; native %s" % [requested_cap,str(native_cap) if native_cap is int else "unavailable"])
			if wave_requested and _option_on("workbench_wave_hybrid") and (not native_cap is int or int(native_cap) != requested_cap):
				changes.append("Hybrid deep cap")
	if not bool(spill.enabled):
		_spill_status.text = "Waterwall spill OFF"
		return
	_spill_status.text = "Waterwall spill ON · %s · exposed-face transfer %d units · falling %d cells\nParcels: launched %d (%d units) · in flight %d / %d (peak %d, %d units) · landed %d units · refused %d · deferred %d · pool full %d ticks · launch %.3f ms/tick · flight %.3f ms" % [
		"ballistic release" if bool(spill.get("parcels",false)) else "grid only",
		int(spill.get("spill_units",0)),int(spill.get("falling_cells",0)),
		int(spill.get("launched_parcels",0)),int(spill.get("launched_units",0)),
		int(spill.get("parcels_live",0)),int(spill.get("parcels_capacity",0)),int(spill.get("parcels_peak",0)),
		int(spill.get("in_flight_units",0)),int(spill.get("deposited_units",0)),
		int(spill.get("launch_refusals",0)),int(spill.get("launch_deferrals",0)),int(spill.get("launch_capacity_skips",0)),
		float(spill.get("launch_ms_per_tick",0.0)),float(spill.get("parcel_advance_ms",0.0))]
	_spill_status.tooltip_text = "Units are Water mass units (255 = one full cell). Refused = the parcel pool or spawn cell could not take a launch; deferred = beyond the per-tick budget. In both cases the Water stays in its cell and spills through the grid on the next tick."

func _construction_status(wave: Dictionary, changes: Array[String], actual_values: Array[String]) -> void:
	var actual: Dictionary = wave.get("construction_options",{})
	var native_capacity: Variant = actual.get("pressure_gas_compartment_capacity")
	_pf_capacity_applied.text = "native %d" % int(native_capacity) if native_capacity is int else "native unavailable"
	var pressure_requested: bool = not _option_on("workbench_wave_flow") and _requested_water_family() == "pressure_flow_v1"
	var requested_capacity: Variant = host.workbench_water_options.get("pressure_gas_compartment_capacity",1024)
	var capacity_matches: bool = native_capacity is int and requested_capacity is int and native_capacity == requested_capacity
	_pf_capacity_applied.modulate = Color(1.0,0.76,0.38) if pressure_requested and not capacity_matches else Color(0.72,0.90,0.80)
	for spec: Array in CONSTRUCTION_SWITCHES:
		var key: String = spec[0]
		var requested: Variant = host.workbench_water_options.get(key,false)
		var native_value: Variant = actual.get(key)
		if not native_value is bool or not requested is bool or native_value != requested:
			changes.append(str(spec[1]))
		actual_values.append("%s: requested %s; native %s" % [spec[1],str(requested),str(native_value) if native_value is bool else "unavailable"])
	# Dormant tuning belongs to its own law and is not an active construction
	# request. Compare it only when the same admission path will consume it.
	if _option_on("workbench_ballistic") and _option_on("workbench_face_release"):
		for spec: Array in FACE_SPINS:
			_construction_number(actual,str(spec[0]),str(spec[1]),int(spec[5]),changes,actual_values)
	if not _option_on("workbench_wave_flow") and _requested_water_family() == "pressure_flow_v1":
		for spec: Array in [["pressure_bulk_transport","PF bulk"],["pressure_bulk_inertia","PF bulk inertia"]]:
			var native_value: Variant = actual.get(spec[0])
			var requested: Variant = host.workbench_water_options.get(spec[0],false)
			if not native_value is bool or not requested is bool or native_value != requested: changes.append(str(spec[1]))
			actual_values.append("%s: requested %s; native %s" % [spec[1],str(requested),str(native_value)])
		_construction_number(actual,"pressure_bulk_ballistic_pour","PF pour rate",0,changes,actual_values)
		_construction_number(actual,"pressure_gas_compartment_capacity","PF compartment capacity",1024,changes,actual_values)
		_construction_number(actual,"pressure_gas_cadence","PF gas cadence",1,changes,actual_values)
		_construction_number(actual,"pressure_gas_atmosphere_recheck","PF gas recheck",0,changes,actual_values)

func _construction_number(actual: Dictionary, key: String, label: String, fallback: int,
		changes: Array[String], actual_values: Array[String]) -> void:
	var requested: Variant = host.workbench_water_options.get(key,fallback)
	var native_value: Variant = actual.get(key)
	if not requested is int or not native_value is int or requested != native_value: changes.append(label)
	actual_values.append("%s: requested %s; native %s" % [label,str(requested),str(native_value) if native_value is int else "unavailable"])
