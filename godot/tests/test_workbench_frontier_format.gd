extends SceneTree

const Format = preload("res://scripts/workbench_frontier_format.gd")
const Queue = preload("res://scripts/workbench_frontier_queue.gd")
var failures: Array = []
var checks := 0

func check(value: bool,label: String) -> void:
	checks+=1
	if not value: failures.append(label)

func _initialize() -> void:
	var interest := preload("res://scripts/workbench_frontier_interest.gd").new()
	interest.observe(512.25,512,0,false)
	check(interest.first==4 and interest.last==8 and interest.wants(8) and not interest.wants(9),"partial east cell")
	interest.observe(512,512,256,false)
	check(interest.low==2 and interest.high==9 and interest.select({})==4,"visible before speculative")
	var visible := {4:true,5:true,6:true,7:true}
	interest.observe(0,512,256,false)
	interest.observe(512,512,256,false)
	check(interest.select(visible)==8,"eastward preference")
	interest.observe(2048,512,256,false)
	interest.observe(512,512,256,false)
	check(interest.select(visible)==3,"westward reversal")
	interest.observe(3584,512,256,false)
	check(not interest.wants(3) and interest.select({})==28,"jump to opposite edge")
	interest.observe(3584,512,0,true)
	var installed := {}
	for pass_index: int in Format.COUNT:
		var index := interest.select(installed)
		if index<0 or index>=Format.COUNT: break
		installed[index]=true
	check(installed.size()==Format.COUNT and interest.select(installed)==-1,"whole is finite and resident")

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
