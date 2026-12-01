extends SceneTree

# Setup.rectangles one-entry memo: identical runs to the uncached compiler,
# fresh copies for callers, and recompilation after any key change.
const Setup = preload("res://scripts/workbench_setup.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("WORKBENCH_RECTANGLES_MEMO: " + label)

# The owner Mixed2048 start: full-height walls touch all 2048 rows.
func mixed2048() -> Dictionary:
	var side := 2048
	var setup: Dictionary = Setup.fresh([0],Vector2i(side,side))
	setup.edits = [[0,side-16,side,16,58],[0,0,16,side,58],[side-16,0,16,side,58],
		[32,side-240,112,224,3],[160,side-80,144,64,3],[320,side-48,side-336,32,3],
		[256,side-112,8,96,58],[112,side-272,112,8,58],
		[768,side-192,192,176,CyberCellWorld.SAND],[1104,side-256,16,240,58],[1120,side-224,224,208,3],
		[600,900,40,3]]
	return setup

func _initialize() -> void:
	var setup := mixed2048()
	var oracle: Dictionary = Setup.compile_rectangles(setup)
	check(oracle.has("runs") and not oracle.runs.is_empty(),"oracle compiles")
	var t0 := Time.get_ticks_usec()
	var first: Dictionary = Setup.rectangles(setup)
	var cold := Time.get_ticks_usec()-t0
	t0 = Time.get_ticks_usec()
	var second: Dictionary = Setup.rectangles(setup.duplicate(true))
	var warm := Time.get_ticks_usec()-t0
	check(first == oracle and second == oracle,"memoized runs equal the uncached compiler")
	check(warm*10 < cold,"unchanged start is not recompiled (cold %d us, warm %d us)" % [cold,warm])
	# Returned arrays are private copies.
	second.runs[0] = 999
	check(Setup.rectangles(setup) == oracle,"caller mutation cannot alter the memo")
	# In-place stamp mutation of the caller's array must recompile.
	setup.edits[3][4] = CyberCellWorld.SAND
	var changed: Dictionary = Setup.rectangles(setup)
	check(changed == Setup.compile_rectangles(setup) and changed != oracle,"in-place stamp change recompiles")
	setup.edits.append([10,10,4,4,58])
	check(Setup.rectangles(setup) == Setup.compile_rectangles(setup),"appended stamp recompiles")
	# Same stamps, different extent: clipping differs, so the key must differ.
	var smaller := mixed2048()
	smaller.extent = [2048,1024]
	smaller.edits = [[0,0,16,1024,58],[600,900,200,3]]
	var big := mixed2048()
	big.edits = smaller.edits.duplicate(true)
	check(Setup.rectangles(big) == Setup.compile_rectangles(big),"large extent compiles")
	check(Setup.rectangles(smaller) == Setup.compile_rectangles(smaller)
		and Setup.rectangles(smaller) != Setup.rectangles(big),"extent change recompiles")
	# Off-Main callers (the paint planner Thread) compile directly and never
	# touch the memo: the next Main call for the memoized start stays warm.
	var installed := mixed2048()
	Setup.rectangles(installed)
	var other := mixed2048()
	other.edits.append([40,40,8,8,58])
	var worker := Thread.new()
	worker.start(func() -> Dictionary: return Setup.rectangles(other))
	var off_main: Dictionary = worker.wait_to_finish()
	check(off_main == Setup.compile_rectangles(other),"planner-thread call compiles exactly")
	t0 = Time.get_ticks_usec()
	var still: Dictionary = Setup.rectangles(installed)
	var still_usec := Time.get_ticks_usec()-t0
	check(still == Setup.compile_rectangles(installed) and still_usec*10 < cold,
		"planner-thread call neither replaces nor evicts the Main memo")
	# A blank start compiles to no runs.
	var empty := mixed2048()
	empty.edits = []
	check(Setup.rectangles(empty) == {"runs":[]},"blank start yields no runs")
	# Fields outside extent and stamps (liquid policy, normalization, rule
	# radius, response, actors) never change compiled runs: a hit is exact.
	var base := mixed2048()
	var installed_runs: Dictionary = Setup.rectangles(base)
	var policy := base.duplicate(true)
	policy.liquid_policy = [9,9,9];policy.normalize = not bool(base.get("normalize",false))
	policy.rule_radius = 3;policy.response = "LA";policy.actors = [{"model":"runner"}]
	check(Setup.rectangles(policy) == installed_runs and Setup.last_rectangles_memo_hit == 1
		and installed_runs == Setup.compile_rectangles(policy),"non-terrain field changes reuse exact runs")
	# Restore after paint: the installed start's stamps change, so it recompiles.
	var painted := base.duplicate(true)
	painted.edits.append([900,1200,24,CyberCellWorld.SAND])
	var after_paint: Dictionary = Setup.rectangles(painted)
	check(Setup.last_rectangles_memo_hit == 0 and after_paint == Setup.compile_rectangles(painted)
		and after_paint != installed_runs,"Restore after an authored edit recompiles the edited start")
	# Equal numeric stamp values compile identically, so a hit stays exact.
	var floats := base.duplicate(true)
	floats.edits[0] = [0.0,2032.0,2048.0,16.0,58.0]
	check(Setup.rectangles(floats) == Setup.compile_rectangles(floats),"numeric-type variants return exact runs")
	# A 512 persistent-area start and a scene replacement are different keys.
	var area := Setup.fresh([0],Vector2i(512,512))
	area.edits = [[0,496,512,16,58],[40,40,24,3]]
	check(Setup.rectangles(area) == Setup.compile_rectangles(area) and Setup.last_rectangles_memo_hit == 0,
		"persistent-area-sized start compiles under its own key")
	check(Setup.rectangles(base) == installed_runs and Setup.last_rectangles_memo_hit == 0,
		"returning to the previous scene recompiles (one-entry memo)")
	# Failures are never memoized. Each of 1024 rows holds 16 one-cell stamps
	# offset by row parity inside a full-width row, so no run extends
	# vertically: 33 runs per row (33,792 > MAX_RUNS) must refuse.
	var valid := mixed2048()
	var valid_runs: Dictionary = Setup.rectangles(valid)
	var over := Setup.fresh([0],Vector2i(2048,1024))
	over.edits = []
	for row: int in range(1024):
		over.edits.append([0,row,2048,1,58])
		for k: int in range(16): over.edits.append([64+k*120+(row%2),row,1,1,3])
	var memo_before: Dictionary = Setup._rectangles_memo.duplicate(true)
	var first_error: Dictionary = Setup.rectangles(over)
	check(first_error.has("error") and Setup.last_rectangles_memo_hit == 0 and Setup.compile_rectangles(over).has("error"),
		"over-budget fixture actually exceeds the rectangle budget")
	check(Setup._rectangles_memo == memo_before,"a failed compilation leaves the memo untouched")
	var second_error: Dictionary = Setup.rectangles(over)
	check(second_error.has("error") and Setup.last_rectangles_memo_hit == 0 and Setup._rectangles_memo == memo_before,
		"the same failing start recompiles and fails again instead of being served")
	check(Setup.rectangles(valid) == valid_runs and Setup.last_rectangles_memo_hit == 1,
		"the previous successful entry still hits after the failures")
	# The memo retains exactly one entry with private copies, however many starts.
	for index: int in range(12):
		var other_start := mixed2048()
		other_start.edits.append([100+index,100,8,8,58])
		Setup.rectangles(other_start)
	check(Setup._rectangles_memo.size() == 3 and Setup._rectangles_memo.edits.size() == mixed2048().edits.size()+1,
		"memo stays one bounded entry across repeated distinct starts")
	var last := mixed2048();last.edits.append([111,100,8,8,58])
	var last_runs: Dictionary = Setup.rectangles(last)
	var retained: Array = (Setup._rectangles_memo.edits as Array).duplicate(true)
	last.edits[0][4] = 3
	check(Setup._rectangles_memo.edits == retained and not is_same(Setup._rectangles_memo.edits,last.edits)
		and Setup.rectangles(last) == Setup.compile_rectangles(last) and Setup.rectangles(last) != last_runs,
		"memo keeps a private deep copy; a caller's later in-place edit recompiles")
	print("WORKBENCH_RECTANGLES_MEMO checks=%d failures=%d cold_us=%d warm_us=%d" % [checks,failures,cold,warm])
	quit(1 if failures else 0)
