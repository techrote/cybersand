extends SceneTree
## Observe the native accumulator on a rack of the authored cells. The only
## test stimuli are physical socket edits and intentional severing of a wire.

var world: Variant
var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
var errors := 0
var offset := Vector2i.ZERO


func require(ok: bool, note: String) -> void:
	if not ok:
		push_error(note)
		errors+=1


func level(x: int, y: int) -> int:
	return world.inspect_pressure_cell(Vector2i(x,y)+offset).state_a


func read_bits(x: int, y: int, threshold := 240) -> int:
	var word := 0
	for i in 8:
		if level(x+58*i,y)>=threshold:
			word |= 1<<i
	return word


func advance(n: int) -> void:
	for t in n:
		if not world.simulation_tick():
			require(false,"native tick")
			return


func oil(x: int, y: int, high: bool) -> void:
	world.emit_disc(x+offset.x,y+offset.y,2,16 if high else 0)


func command(clear := false) -> void:
	var x := 60 if clear else 16
	oil(x,28,true)
	advance(48)
	oil(x,28,false)
	advance(252)


func check_rows(label: String, count: int, expected: Array, check_lamps := false) -> void:
	var flags := 0
	var stored := []
	var incoming := []
	var lamps := []
	for i in 4:
		var y := 38+i*70
		var a := 172+i*28
		if level(111+i*16,y+18)>=240:
			flags |= 1<<i
		stored.append(read_bits(a+28,y+61))
		incoming.append(read_bits(a,y+4))
		lamps.append(read_bits(a+42,y+61,48))
	print(label," ",world.tick_index," flags=",flags," A=",incoming," Q=",stored," lamps=",lamps)
	require(flags==(1<<count)-1,label+" completed rows")
	require(stored==expected,label+" registered sequence "+str(expected))
	if check_lamps:
		require(lamps==stored,label+" settled indicators")


func test(label: String, workers: int, expected: Array) -> void:
	var path := "res://../build/acc-v2/"+label+".json"
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Array:
		require(false,"Run python tools/worlds/foundry2_accumulator.py first")
		return
	print(label," ",FileAccess.get_sha256(path)," offset=",offset," workers=",workers)
	world=ClassDB.instantiate(&"CyberNativeCellWorld")
	var size := Vector2i(832,384)
	require(world.diagnostic_reset({"workers":workers,"extent":size,"wave_flow":true,"liquid_policy":bridge.default_liquid_policy()}),"reset")
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,size,0,0)
	for rect: Array in data:
		require(world.diagnostic_fill_rect(Vector2i(rect[0],rect[1])+offset,Vector2i(rect[2],rect[3]),rect[4]),"fill")
	var accepted := [0,0,0,0]
	advance(300)
	check_rows("idle",0,accepted,true)
	for i in 4:
		command()
		accepted[i]=expected[i]
		if i==3:
			# The admission flag can precede the last word. Observe the
			# fourth capture without sending a fifth event to complete it.
			var first_match := -1
			for t in range(300,520):
				if first_match<0 and read_bits(284,309)==expected[3]:
					first_match=t
				advance(1)
			print("fourth byte first match relative to command ",first_match)
			require(first_match>=0,"fourth byte before next command")
		check_rows("delivery "+str(i+1),i+1,accepted)
	command()
	advance(200)
	check_rows("saturated",4,expected,true)
	# Change A0 without touching any Seal. All prior rows must stay frozen.
	oil(172,37,false)
	advance(420)
	command()
	check_rows("retained",4,expected,true)
	require(read_bits(186,69)==expected[0]-1,"new combinational result")
	command(true)
	advance(360)
	check_rows("cleared",0,[0,0,0,0],true)
	for i in 4:
		command()
	advance(340)
	var updated := []
	for value: int in expected:
		updated.append(value-1)
	check_rows("rearmed",4,updated,true)
	if label=="HEAT":
		command(true)
		advance(360)
		# The changed seed gives 8 + 7 = 15. Cut the weight-eight leg
		# between the first and second rows. 7 + 21 must give 28.
		world.emit_disc(374+offset.x,107+offset.y,0,0)
		command()
		command()
		advance(340)
		check_rows("cut Q3",2,[15,28,0,0],true)
	world=null


func _initialize() -> void:
	var began := Time.get_ticks_msec()
	test("HEAT",1,[16,37,101,170])
	offset=Vector2i(13,11)
	test("PRICE",2,[46,105,163,230])
	print("ACCUMULATOR ",Time.get_ticks_msec()-began," ms errors ",errors)
	quit(1 if errors else 0)
