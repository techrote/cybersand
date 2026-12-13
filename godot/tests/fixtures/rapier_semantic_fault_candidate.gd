extends "res://scripts/rapier_semantic_reconstruction.gd"

var fail_body_at: int = -1
var body_attempts: int = 0
var fail_joint_at: int = -1
var joint_attempts: int = 0

func _new_body() -> RigidBody2D:
	var ordinal: int = body_attempts
	body_attempts += 1
	return null if ordinal == fail_body_at else super._new_body()

func _new_joint() -> RID:
	var ordinal: int = joint_attempts
	joint_attempts += 1
	return RID() if ordinal == fail_joint_at else super._new_joint()
