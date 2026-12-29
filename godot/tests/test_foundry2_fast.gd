extends "res://tests/test_foundry.gd"
## Run one continuous native World loaded from the Foundry II Play plane.
## Between trials only changed Oil plugs are painted or erased. Values below
## are test expectations, never signal sources or writes to the circuit.

const HORIZON := 850
const MODES := ["ADD", "SUB", "XOR", "XNOR"]
const CASES := [
	[93,78,0], [93,79,0], [93,78,0], [0,0,0],
	[255,0,0], [255,1,0], [255,1,1], [0,1,1], [93,93,1],
	[170,170,2], [170,85,2], [170,85,3], [7,93,3], [93,78,0],
]


func stroke(x: int, y: int, wet: bool) -> void:
	world.emit_disc(x,y,2,16 if wet else 0)


func edit(old: Array, row: Array) -> void:
	for bit in 8:
		for operand in 2:
			if (old[operand] ^ row[operand]) & (1<<bit):
				stroke(176+38*operand+136*bit,131,bool(row[operand] & (1<<bit)))
	if (old[2]^row[2]) & 1:
		stroke(72,151,bool(row[2] & 1))
	if (old[2]^row[2]) & 2:
		stroke(116,167,bool(row[2] & 2))


func operator_ok(mode: int) -> bool:
	for i in 4:
		if (level(1327-i*16,183)>=240)!=(i==mode) or (level(1361+i*35,226)>=48)!=(i==mode):
			return false
	for r in 5:
		for c in 5:
			var expected := bool(DisplayTest.GLYPHS[mode][r] & (1<<c))
			if (level(1345+c*19,274+r*27)>=48)!=expected:
				return false
	return true


func measure(a: int, b: int, mode: int) -> void:
	var answer: int = [a+b, a-b, a^b, 255^(a^b)][mode] & 255
	var carry := (mode==0 and a+b>255) or (mode==1 and a>=b)
	var label := "%s %d %d" % [MODES[mode],a,b]
	var first := 0
	var ready := [1,1,1,1]
	var trace := []
	var previous := -1
	for t in range(1,HORIZON+1):
		if not world.simulation_tick():
			require(false,world.get_last_tick_error())
			return
		var q := word(214,390)
		var c := level(1461,268)>=240
		var bus := q | (int(c)<<8)
		if bus!=previous:
			trace.append([t,q,int(c)])
			previous=bus
		if q==answer and c==carry and first==0:
			first=t
		# A first match can be transient. Only report the uninterrupted
		# run of good samples ending at HORIZON for each group of probes.
		if q!=answer:
			ready[0]=t+1
		if c!=carry:
			ready[1]=t+1
		if word(211,355,48)!=answer or word(254,330,48)!=255-answer \
				or word(270,357,48)!=255 or (level(1461,286)>=48)!=carry:
			ready[2]=t+1
		if not operator_ok(mode):
			ready[3]=t+1
	print(label," Q=",answer," C8=",int(carry)," first_QC=",first,
		" stable[Q,C8,digits,operator]=",ready," changes[t,Q,C8]=",trace)
	require(ready.max()<=HORIZON,label+" outputs at tick "+str(HORIZON))
	require(word(176,141)==a and word(214,141)==b,label+" live operand leads")
	var operand := b^255 if mode&1 else b
	require(word(248,194)==(a & operand) and word(214,212)==(a ^ operand),label+" generate and propagate")


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	var workers := 1 if "--serial" in OS.get_cmdline_user_args() else 2
	if not install(workers,true,"foundry2"):
		quit(1)
		return
	print("Foundry II ALU workers=",workers," cells=",Maps.read("foundry2").play.sha256)
	var old: Array = CASES[0]
	for row: Array in CASES:
		edit(old,row)
		measure(row[0],row[1],row[2])
		old=row
	print("Foundry II ALU ticks=",world.tick_index," ms=",Time.get_ticks_msec()-started," errors=",errors)
	quit(1 if errors else 0)
