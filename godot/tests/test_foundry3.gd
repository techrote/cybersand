extends "res://tests/test_foundry.gd"
## Changes to Play use only real brush footprints. The observer never clocks the CPU.
const Patches = preload("res://tests/test_foundry3_controls.gd")
const BADGES := [
	[228,164,191,164,228], [80,200,69,67,231],
	[241,42,228,138,241], [255,49,241,49,255]
]
# At WR, observe PC, A, B, mode, result and the selected test.
const ADD := [0,0,1,0,1,1]
const LOAD := [1,0,6,3,6,0]
const REUSE := [0,1,1,0,2,0]
const CASES := {
	"default":[[ADD,LOAD,REUSE],"BOO",3,[2,6,0,0],20100],
	"alternate":[[[0,0,2,0,2,0],[2,0,3,2,3,1]],"OB",3,[2,0,3,0],14500],
	"loop":[[[0,0,2,3,2,0],[1,2,1,1,1,0],[1,1,1,1,0,1]],"OOB",3,[0,0,0,0],20100],
	"cut":[[ADD],"B",0,[1,0,0,0],8000],
	"stop":[[ADD],"B",1,[1,0,0,0],8000],
	"no-clock":[[],"",0,[0,0,0,0],4000],
	"open-data":[[ADD,LOAD,ADD],"BOB",1,[0,6,0,0],18600],
}


func nib(x: int, y: int, dx: int, dy := 0) -> int:
	var value := 0
	for i in 4:
		if level(x+dx*i,y+dy*i)>=240: value |= 1<<i
	return value


func mem() -> Array:
	var words := []
	for i in 4: words.append(nib(816,480+80*i,136))
	return words


func pc() -> int:
	return int(level(148,246)>=240)+2*int(level(212,246)>=240)


func badge() -> Array:
	var rows := []
	for r in 5:
		var value := 0
		for c in 8:
			if level(692+26*c,1259+40*r)>=48: value |= 128>>c
		rows.append(value)
	return rows


func issue() -> Array:
	var mode := int(level(767,864)>=240)+2*int(level(767,880)>=240)
	return [pc(),nib(828,783,136),nib(767,816,0,8),mode,nib(848,1119,136),int(level(1398,1164)>=240)]


func run_case(kind: String) -> void:
	if not CASES.has(kind) or not install(3,false,"foundry3"):
		require(false,"Install or case name "+kind)
		return
	var expected: Array = CASES[kind]
	var changes := []
	match kind:
		"alternate": changes = Patches.ALTERNATE
		"loop": changes = Patches.COUNTDOWN
		"cut": world.emit_disc(1720,1384,0,0) # Brine ACK
		"open-data": world.emit_disc(1000,257,0,0) # SET0
		"no-clock": world.emit_disc(581,197,2,0)
	for edit: Vector3i in changes: world.emit_disc(edit.x,edit.y,2,16*edit.z)
	var edges := [Vector2i(767,1036),Vector2i(1094,1215),Vector2i(1478,1215),
			Vector2i(1351,1384),Vector2i(1735,1384),Vector2i(898,1546)]
	var wr := []
	var launches := ""
	var receipts := ""
	var returned := 0
	var previous := 0
	var look := -1
	for t in range(1,int(expected[4])+1):
		if t==2700 and kind=="stop": world.emit_disc(550,197,2,0)
		advance(1)
		var live := 0
		for i in edges.size():
			var tap: Vector2i = edges[i]
			if level(tap.x,tap.y)<240: continue
			live |= 1<<i
			if previous & (1<<i): continue
			match i:
				0:
					require(wr.size()==returned,"Unacknowledged issue at %d"%t)
					wr.append(issue())
					print(kind," WR ",t," ",wr.back()," RAM ",mem())
					look=t+880
				1,2: launches+="O" if i==1 else "B"
				3,4: receipts+="O" if i==3 else "B"
				5: returned+=1
		previous=live
		if t==look:
			require(badge()==BADGES[pc()],"Settled PC%d badge %s"%[pc(),str(badge())])
			print(kind," tray ",t," ",receipts," PC badge ",badge())
	print(kind," t=",expected[4]," launches=",launches," receipts=",receipts," returns=",returned,
		" PC=",pc()," RAM=",mem()," badge=",badge())
	require(wr==expected[0],"Issues %s"%str(wr))
	require(launches==expected[1],"Shutter requests "+launches)
	require(receipts==("" if kind=="cut" else launches) and returned==receipts.length(),"Receipt count")
	require(pc()==expected[2] and nib(240,300,78)==(1<<pc()),"PC and wordline")
	require(mem()==expected[3],"Retained words")
	require(badge()==BADGES[pc()],"Final PC badge")
	if pc()==3: require(level(599,924)==0,"EXEC inhibited")
	if kind=="stop":
		world.emit_disc(92,200,2,16)
		advance(700)
		require(pc()==0 and mem()==[1,0,0,0],"Home preserves RAM")
		world.emit_disc(552,397,2,16)
		advance(1000)
		require(mem()==[0,0,0,0],"Master clear")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty(): args.append("default")
	for kind in args: run_case(kind)
	print("FOUNDRY III errors ",errors)
	quit(1 if errors else 0)
