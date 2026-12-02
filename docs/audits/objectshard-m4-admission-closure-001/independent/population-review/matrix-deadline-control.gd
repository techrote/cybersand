extends SceneTree

const Fixture = preload("res://tests/support/object_shard_m4_population_fixture.gd")

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var fixture = Fixture.new(self)
	var started: int = Time.get_ticks_msec()
	var ordinary: int = fixture.operation_deadline_msec()
	var allowance: int = Fixture.Watchdogs.milliseconds("operation_seconds")
	var ordinary_ok: bool = ordinary>=started+allowance and ordinary<=Time.get_ticks_msec()+allowance
	var ordinary_ready: bool = await fixture.until(func(): return true,"ordinary ready predicate retains default admission")
	fixture.matrix_deadline_msec=Time.get_ticks_msec()-1
	var expired_expected: int = fixture.matrix_deadline_msec
	var expired: bool = await fixture.until(func(): return true,"deliberate expired aggregate must refuse even a ready predicate")
	var expired_direct: bool = fixture.operation_deadline_msec()==expired_expected
	fixture.matrix_deadline_msec=Time.get_ticks_msec()+75
	var bounded_started: int = Time.get_ticks_msec()
	var pending: bool = await fixture.until(func(): return false,"deliberate pending operation uses remaining aggregate allowance")
	var bounded_elapsed: int = Time.get_ticks_msec()-bounded_started
	var ok: bool = ordinary_ok and ordinary_ready and not expired and expired_direct and not pending \
		and bounded_elapsed>=75 and bounded_elapsed<1500 and fixture.failures.size()==2
	print(JSON.stringify({"schema":"objectshard-independent-matrix-deadline-control-v1","passed":ok,
		"ordinary_allowance_msec":allowance,"ordinary_default_preserved":ordinary_ok and ordinary_ready,
		"expired_ready_predicate_refused":not expired,"direct_inventory_deadline_is_aggregate":expired_direct,
		"pending_operation_refused":not pending,"pending_elapsed_msec":bounded_elapsed,
		"expected_negative_assertions":fixture.failures,"scope":"Actual Godot fixture deadline helper controls; deliberate failures are expected and this log is not a passing application campaign."}))
	quit(0 if ok else 1)
