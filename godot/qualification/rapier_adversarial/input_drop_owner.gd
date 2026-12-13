extends "res://scripts/rapier_owned_session.gd"

# Research-only control. Leave the admitted queue, original value payload,
# acceptance and count unchanged. Suppress exactly one actual application call.
var audit_armed: bool = false
var audit_skipped: Array = []
var audit_forwarded: Array = []

func _apply_command(command: Dictionary) -> void:
	if audit_armed and command.get("kind") == "impulse" and command.get("slot") == 0:
		audit_skipped.append(command.duplicate(true))
		audit_armed = false
		return
	audit_forwarded.append(command.duplicate(true))
	super._apply_command(command)
