extends "res://scripts/rapier_owned_session.gd"

# Deliberate qualification-only faults. No application loads this subclass.
var treatment: String = "reference"
var treated: bool = false
var calls: int = 0


func _apply_command(command: Dictionary) -> void:
	calls += 1
	if int(command.get("slot", -1)) == 0 and not treated:
		treated = true
		var altered: Dictionary = command.duplicate(true)
		match treatment:
			"omit":
				return
			"wrong_body":
				altered.slot = 1
			"linear_lost":
				altered.impulse = Vector2.ZERO
			"angular_lost":
				altered.torque = 0.0
		super._apply_command(altered)
		if treatment == "duplicate":
			super._apply_command(altered)
		return
	super._apply_command(command)


func _publish() -> void:
	if treatment == "stale_publication" and _manual_step_count > 0:
		return
	super._publish()
