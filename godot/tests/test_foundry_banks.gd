extends "res://tests/test_foundry.gd"
## Full authored Play plane. Input edits are the same radius-two Brine discs as
## in Workbench. Probe D, the stored Seal bits and the read lamps independently.

const SETTLE := 1000
const WET := 200
const DRY := 180


func nibble(x: int, y: int, threshold := 240) -> int:
	var bits := 0
	for bit in 4:
		if level(x+136*bit,y)>=threshold:
			bits |= 1<<bit
	return bits


func observe(label: String, result: int, stored_a: int, stored_b: int) -> void:
	var q := word(214,390)
	var taps := [nibble(243,535),nibble(243,638)]
	var stored := [nibble(262,536),nibble(262,639)]
	var lamps := [nibble(293,536,48),nibble(293,639,48)]
	print(label," tick=",world.tick_index," Q=",q," D=",taps," seals=",stored," lamps=",lamps)
	require(q==result,label+" ALU result")
	require(taps==[q&15,q&15],label+" data reaches both rows")
	require(stored==[stored_a,stored_b],label+" held words")
	require(lamps==stored,label+" lamps match stored bits after settling")


func command(bank: int, clear: bool) -> void:
	var x := 65 if clear else 128
	var y := 483+103*bank
	world.emit_disc(x,y,2,24)
	advance(WET)
	world.emit_disc(x,y,2,0)
	advance(DRY)


func _initialize() -> void:
	var began := Time.get_ticks_msec()
	if not install(2):
		push_error("Full Foundry install failed")
		quit(1)
		return
	# Keep the authored 93 + 78, exercising the actual upstream mill at startup.
	advance(SETTLE)
	observe("93+78",171,0,0)
	command(0,false)
	observe("WR A",171,11,0)
	set_inputs(32,20,0)
	advance(SETTLE)
	observe("32+20",52,11,0)
	command(1,false)
	observe("WR B",52,11,4)
	command(0,false)
	observe("WR A without clear",52,15,4)
	set_inputs(255,1,0)
	advance(SETTLE)
	observe("255+1",0,15,4)
	command(0,true)
	observe("CLR A",0,0,4)
	command(1,true)
	observe("CLR B",0,0,0)
	print("FOUNDRY BANKS ",world.tick_index," ticks in ",Time.get_ticks_msec()-began," ms, errors ",errors)
	quit(1 if errors else 0)
