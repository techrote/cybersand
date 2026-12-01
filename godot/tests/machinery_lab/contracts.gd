extends SceneTree
const Controls = preload("res://scripts/machinery_lab/controls.gd")
const Telemetry = preload("res://scripts/machinery_lab/telemetry.gd")
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var controls = Controls.new()
	controls.key(KEY_D, true)
	controls.key(KEY_E, true)
	var first: Dictionary = controls.command("recovery")
	check(first.drive == 1.0 and first.winch, "drive and one attachment edge")
	check(not controls.command("recovery").winch, "held attachment cannot toggle each semantic step")
	controls.key(KEY_E, true, true)
	check(not controls.command("recovery").winch, "keyboard repeat is not another deployment")
	controls.key(KEY_E, false)
	controls.key(KEY_E, true)
	check(controls.command("recovery").winch, "second actual press emits edge")
	controls.key(KEY_A, true)
	check(controls.command("recovery").drive == 0.0, "opposed drive inputs cancel")
	controls.clear()
	var cleared: Dictionary = controls.command("excavator")
	check(cleared.drive == 0.0 and not cleared.tool and not cleared.outriggers, "pause/focus clear releases all actions")
	controls.key(KEY_E, true)
	check(controls.command("excavator").tool and controls.command("excavator").tool, "bucket collection is deliberately held")
	controls.clear()
	controls.key(KEY_TAB, true)
	controls.key(KEY_S, true)
	check(controls.command("excavator").equipment_axis == Vector3(0,1,0), "one active stick axis")
	controls.key(KEY_TAB, false)
	controls.key(KEY_TAB, true)
	check(controls.command("excavator").equipment_axis == Vector3(0,0,1), "one active bucket axis")
	controls.clear()
	controls.key(KEY_E, true)
	check(controls.command("crane").tool, "crane controls address existing hook contract")
	controls.key(KEY_Q, true)
	check(controls.command("crane").dump, "explicit hook release")
	controls.clear()
	controls.key(KEY_Q, true)
	check(controls.command("recovery").release, "explicit tether release")
	controls.clear()
	controls.key(KEY_C, true)
	check(controls.command("ballast").drop_weight, "physical ballast release edge")
	check(not controls.command("ballast").drop_weight, "no repeated ballast spawning")
	controls.clear()
	controls.key(KEY_Q, true)
	check(controls.command("ballast").unweight, "ballast Unweight starts on the actual key press")
	check(controls.command("ballast").unweight and controls.command("ballast").unweight,
		"held ballast Unweight remains active across semantic steps without another edge")
	controls.key(KEY_Q, false)
	check(not controls.command("ballast").unweight, "releasing Q stops the physical Unweight stroke")
	controls.key(KEY_Q, true)
	controls.clear()
	check(not controls.command("ballast").unweight, "pause and focus clear stop held Unweight")
	for kind: String in ["telescope", "turret_azimuth", "turret_elevation"]:
		controls.clear()
		controls.key(KEY_Q, true)
		controls.key(KEY_X, true)
		controls.key(KEY_C, true)
		var contextual: Dictionary = controls.command(kind)
		check(not contextual.has("unweight") and not contextual.has("drop_weight"),
			kind + ": irrelevant ballast actions are absent even while their keys are held")
		check(not Controls.help(kind).contains("Q ") and not Controls.help(kind).contains("C "),
			kind + ": help advertises only applicable ballast actions")
		if kind == "telescope":
			check(contextual.kick and not controls.command(kind).kick, "slider Kick remains a single reciprocal impulse edge")
		else:
			check(not contextual.has("kick") and not Controls.help(kind).contains("X "),
				kind + ": unsupported rotary Kick is neither emitted nor advertised")
	controls.key(-42, true)
	check(not controls._held.has(-42), "unrecognized keys do not grow control state")
	var telemetry = Telemetry.new()
	var empty: Array[RigidBody2D] = []
	for index: int in range(Telemetry.CAPACITY + 20):
		telemetry.record(float(index), float(index) * 0.5, empty, 0)
	var snapshot: Dictionary = telemetry.summary()
	check(snapshot.samples == Telemetry.CAPACITY and snapshot.total_steps == Telemetry.CAPACITY + 20, "bounded ring retains latest window")
	check(snapshot.step_p50_ms == 2067.0 and snapshot.step_p99_ms == 4075.0, "nearest rank quantiles reflect replaced samples")
	check(not telemetry.record(NAN, 1.0, empty, 0), "nonfinite observations refused")
	check(telemetry.summary().total_steps == snapshot.total_steps, "rejected observation does not advance sample count")
	check(telemetry.summary().invalid_samples == 1, "invalid observations are visible")
	check(checks == 33, "complete control and telemetry corpus executed")
	print("MACHINERY_CONTRACTS " + JSON.stringify({"checks": checks, "failures": failures, "telemetry": telemetry.summary()}))
	quit(0 if failures.is_empty() else 1)
