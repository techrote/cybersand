extends "res://tests/support/object_shard_m4_workbench_fixture.gd"

# The complete in-process matrix uses one existing complex-fixture allowance.
# Ordinary operation guards still apply inside that explicitly shared deadline.
# A single-case development invocation retains the original operation policy.
var matrix_deadline_msec: int = 0

func operation_deadline_msec() -> int:
	var deadline: int = super.operation_deadline_msec()
	return mini(deadline,matrix_deadline_msec) if matrix_deadline_msec>0 else deadline

func until(predicate: Callable, message: String, timeout_ms: int = -1) -> bool:
	var allowance: int = Watchdogs.milliseconds("operation_seconds") if timeout_ms<0 else timeout_ms
	if matrix_deadline_msec>0:
		var remaining: int = matrix_deadline_msec-Time.get_ticks_msec()
		if remaining<=0: return expect(false,"complete population matrix deadline expired / "+message)
		allowance=mini(allowance,remaining)
	return await super.until(predicate,message,allowance)
