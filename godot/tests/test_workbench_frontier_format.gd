extends SceneTree

const Format = preload("res://scripts/workbench_frontier_format.gd")
const Queue = preload("res://scripts/workbench_frontier_queue.gd")
var failures: Array = []
var checks := 0

func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures.append(label)

func _initialize() -> void:
	var raw := PackedInt32Array([128,124,24,12,58])
	var bytes := Format.encode(1,raw)
	check(Format.decode(1,bytes)==raw,"round trip")
	check(Format.decode(2,bytes).is_empty(),"wrong tile")
	for i: int in bytes.size():
		var mutation := bytes.duplicate()
		mutation[i] ^= 1
		check(Format.decode(1,mutation).is_empty(),"edited byte %d" % i)
		check(Format.decode(1,bytes.slice(0,i)).is_empty(),"truncation %d" % i)
	bytes.append(0)
	check(Format.decode(1,bytes).is_empty(),"trailing data")
	check(Format.encode(32,raw).is_empty(),"tile count")
	check(Format.encode(1,raw.slice(0,4)).is_empty(),"incomplete run")
	var q := Queue.new(17)
	check(q.offer(1,[Array(raw)]) and not q.offer(2,[Array(raw)]),"single slot")
	q.stop("edited")
	q.owner_pump(null,17,true)
	check(q.state().retired and q.state().reason_closed=="edited" and not q.offer(1,[Array(raw)]),"cancel before first write")
	q = Queue.new(17)
	q.offer(1,[Array(raw)])
	q.owner_pump(null,18,true)
	check(q.state().retired and not q.state().busy,"stale generation")
	print("WB_FRONTIER_FORMAT ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
