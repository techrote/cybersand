extends RefCounted

# Stock IDs 254..328. Optional last entry: live colour, condition from, to, glow. Surface programs and descriptions for the PAINT shelf.
const BASE := 254
const ROWS := [
	["Hydraulic Lime",0xd3ba8bff,1,"Water sets this joint to Concrete. Dry joints stay workable."], # 0
	["Sand Cast",0xc79762ff,1,"Touch live heat to sinter a loose mould into Glass. A wet mould falls as Sand."], # 1
	["Boiler Scale",0xa2ab9bff,9,"Steam plates it into Limestone. Acid loosens a scale into Chalk Block."], # 2
	["Ceramic Fibre",0xeab99cff,2,"A flame bakes the mat into Heat Shield Tile and goes out. One capture only."], # 3
	["Bitumen Roll",0x775457ff,15,"Heat sweats Oil. Cold locks it into Asphalt. Install over a catch tray."], # 4
	["Straw Bale",0xd8ab43ff,2,"Water turns it to Swell Board. Heat turns dry straw to a burning Quick Match."], # 5
	["Frost Block",0xaad2deff,6,"Warm to Slush or freeze against Ice for a solid Packed Snow wall."], # 6
	["Cast Wax",0xe6cd92ff,15,"A hot seal vents Flammable Vapour. Cold sets Wax Block instead."], # 7
	["Foam Concrete",0xb9b2a6ff,1,"Touch Brine for a porous Sandstone block. Heat sheds insulating Aerogel."], # 8
	["Tempering Clay",0xbe7355ff,5,"Heat with Copper to cast Terracotta Tile. Unfired Water slakes it to Paste."], # 9
	["Oilcloth",0x956450ff,22,"Oil primes it to a Tar Block. A bare hot sheet gives off Smoke."], # 10
	["Sea Cement",0xa19f85ff,24,"Fresh Water strips the joint to Cement powder. Brine sets a sea wall of Cobblestone."], # 11
	["Slag Glass",0x698f83ff,6,"Lava contact remelts this panel. A fire blackens it to Obsidian."], # 12
	["Copper Laminate",0xd48356ff,23,"Brine exposes Verdigris Copper. Sustained heat strips it to a conducting Copper core."], # 13
	["Bloom Steel",0x729097ff,14,"Needs both burning heat and Coal contact to become Steel Plate. Water alone gives Bare Iron."], # 14
	["Shock Grout",0xbaa1a2ff,1,"Hold against heat, then cool against Ice to shed tagged Cullet. Cool slowly to save it."], # 15
	["Smoke Baffle",0x9185b4ff,7,"Pass only Smoke straight up one cell. Block Steam, powders and liquids."], # 16
	["Steam Trap",0x80c8cfff,13,"Condense rising Steam below into a falling drop of Water. No drain space needed."], # 17
	["Salt Screen",0xbaa6a0ff,4,"Admit Salt straight down while retaining mixed sand or ash above."], # 18
	["Cullet Chute",0x539d94ff,23,"Drop glass chips through a single floor without stripping their parent ID."], # 19
	["Filings Grate",0x778baeff,22,"Sort Alloy Filings downward. Larger stock and grit stay on the deck."], # 20
	["Oil Wick",0xd2994aff,2,"Draw one Oil cell upward through a sheet into open air. Blocks Water."], # 21
	["Ember Screen",0xb56238ff,4,"Cool a Fire directly below into rising Smoke above. A blocked outlet stops it."], # 22
	["Soot Bed",0x787166ff,17,"Collect four Smoke cells from below, then release a Coal grain in place of the bed."], # 23
	["Reed Knot",0x9dad49ff,19,"Stand on Rich Loam with Water touching to grow a reed upward. Dry tips wait."], # 24
	["Salt Fan",0x80bab1ff,8,"Hang from Rock Salt with Brine to grow downward. The tip must stay wet."], # 25
	["Brick Ivy",0x5e9e58ff,8,"Seed beside Red Brick on the left. With Water it climbs the wall one cell at a time."], # 26
	["Cinder Cup",0xd5ab4bff,19,"Water a cup above Ash. It uses the ash bed to fruit as an Ember Bloom."], # 27
	["Rust Root",0xb56e49ff,9,"Grow on Rust with Brine. The root eats that rust to make a Rust Lichen."], # 28
	["Silk Pod",0xb0d8b2ff,19,"Plant against Oak Timber on the left. Wet pods spin a Silk cell on their right, then go dormant."], # 29
	["Salt Bladder",0x94bb71ff,6,"Set on Spent Loam. Brine fills the bladder, which sets as a salt plug and restores the bed."], # 30
	["Ash Mat",0x84893eff,17,"Plant on Fire Char. Wet mats creep right along the char line and stop at a gap."], # 31
	["Oil Float",0xeab14dff,13,"Outputs a steady signal while touching Oil. Ignores Water."], # 32
	["Brine Probe",0x72c6d1ff,7,"Signals on Brine only. Pair with a Float Switch to distinguish fresh water."], # 33
	["Frost Stat",0x9baadbff,13,"Ice or packed snow closes this thermostat. Slush and Water switch it off."], # 34
	["Steam Bell",0xdb9171ff,23,"Signals when rising Steam touches the cell below. Bypasses Smoke."], # 35
	["Glass Counter",0x93cf9fff,6,"Signals while a Cullet grain sits directly on top. Pair with a Cullet Chute."], # 36
	["Ore Pickup",0xd7a662ff,7,"Signals while resting directly under Alloy Filings. Ignores iron rust."], # 37
	["Root Tap",0x9bbb4eff,19,"Wet Dock Moss on the left sends a continuous signal. Dry roots go dark."], # 38
	["Flue Stat",0xcd6152ff,23,"Requires both Smoke and live heat. Use a cool smoke bypass as the control."], # 39
	["Diode Plate",0x36aea3ff,4,"Read the left neighbour only. Draw a horizontal one-way signal line."], # 40
	["Fork Relay",0xb689dbff,22,"Pass left input only when there is no signal directly above."], # 41
	["Coincidence Gate",0x45b9b2ff,13,"Both left and upper inputs must be live at once."], # 42
	["Odd Gate",0xba85cbff,13,"Exactly one of left or upper input must be live. Both live shuts it off."], # 43
	["Seal Relay",0xd18263ff,23,"A left input latches the output. A signal directly above resets it."], # 44
	["Tick Relay",0x87a9d7ff,13,"A held left input produces spaced pulses. Release to reset the timer."], # 45
	["Drop Glass",0x828dd1ff,16,"An adjacent pulse releases a glass floor as Cullet. A nearby inhibitor blocks it."], # 46
	["Flood Patch",0x65b193ff,24,"Water plus a signal hardens the patch into Glazed Lining. Dry pulses do nothing."], # 47
	["Fireclay",0xbb714cff,5,"Sustained heat fires this lining to Heat Shield Tile. Dousing it partway spoils the hot clay."], # 48
	["Kiln Shelf",0x9a5742ff,23,"Run a short level shelf from heat to dry timber or Oil. A break or wet link cuts conduction."], # 49
	["Char Board",0xa47f61ff,2,"A sacrificial heat barrier. Its exposed face darkens to Fire Char. Water can wash the spent char away."], # 50
	["Drench Pad",0x6383a8ff,19,"Charge with Water before ignition. Each local quench spends the blue reserve. Brine cannot refill it."], # 51
	["Drain Cord",0xcdc292ff,2,"Leave air under one end of a horizontal wick. It draws damp from timber and empties a charged pad."], # 52
	["Slip Grout",0xc4b89aff,1,"Hang over a one-cell gap flanked by masonry. Water triggers a drop into the gap. A wider breach will not hold."], # 53
	["Stitch Plate",0x96a8adff,14,"Put Alloy Filings immediately below, next to steel. A hot Kiln Shelf touching the plate welds the grain into Steel Plate."], # 54
	["Ash Cement",0x827d75ff,24,"Hold Ash on top beside masonry. Wet the binder, then drain to set that ash into Lime Mortar."], # 55
	["Blast Laminate",0x75b6c3ff,16,"A standing pane holds together through one blast. Heat destroys the cracked film."], # 56
	["Mesh Concrete",0x85888aff,26,"Blast the face off to expose steel ties. Cut the ties to release the load."], # 57
	["Ablative Tile",0xcc925eff,25,"A sacrificial heat shield. Fire chars each layer until it sheds as stone. Cool it before it burns through."], # 58
	["Brine Seal",0x537d79ff,20,"Line opposite sides of a one-cell leak. Brine plugs it with rock salt. Fresh Water passes through."], # 59
	["Jacket Cable",0xd09233ff,7,"An insulated lead. Fire or a standing blast strips the jacket, exposing a live path."], # 60
	["Retained Glass",0xbcd4d0ff,6,"Cracked film holds a pane together. Fire or another blast frees Cullet."], # 61
	["Bare Mesh",0xa65742ff,11,"A load-bearing steel tie. Brine eats exposed ties and leaves falling rust."], # 62
	["Cable Core",0xec864bff,14,"Carry power up to 32 cells from a Spark or Metal. Wet, live cores short to filings."], # 63
	["Lava Crust",0x68463eff,6,"The skin Water leaves on Lava. A splash makes a thin one, a steady pour a thick one. Break it to reach the melt. Fresh Lava on both sides melts it again.",[0xff5a1cff,40,235,0.75]], # 64
	["Cladding Panel",0x5c707cff,29,"Insulated outer wall. One blast or a long fire strips the sheet and shows the core."], # 65
	["Cladding Core",0xc4a05cff,11,"Foam behind a cladding sheet. Light, weak, and it takes fire.",[0xff8a30ff,20,200,0.35]], # 66
	["Ladle Lining",0x8e7464ff,25,"Holds Lava for good. It soaks up heat, glows and gives it back slowly. Water on the hot face breaks it to dust.",[0xff6a24ff,60,255,0.6]], # 67
	["Enamel Steel",0x588e88ff,28,"Acid cannot touch the enamel. A blast, or Water on it while hot, chips it to bare steel, which Acid eats."], # 68
	["Condenser Fin",0x96a8b0ff,12,"Takes all the Water back out of Steam that touches it. Does nothing while it is beside fire."], # 69
	["Lagged Pipe",0xaa9e84ff,32,"Wrapped steam pipe. Fire or a blast strips the lagging and leaves Steel Pipe."], # 70
	["Powered Louvre",0x465462ff,12,"Slats that turn while powered. Shut they stop light; open they let a beam through in bars. Power runs along the row."], # 71
	["Shade Glass",0x96bec4ff,16,"Clear while cold. Fire or hot lining beside it turns it dark, and it stops light until it cools."], # 72
	["Sentry Plate",0x546862ff,13,"Trips for good on fire, Lava, Acid or a blast, then glows and powers what touches it."], # 73
	["Sentry Plate, tripped",0xde4834ff,13,"A tripped Sentry Plate. A steady signal for lamps, shutters and louvres.",[0xff3a26ff,0,255,0.9]], # 74
]


static func help(id: int) -> String:
	return ROWS[id-BASE][3]


static func write_surfaces(image: Image) -> void:
	# The shader indexes by actual ID for uncoated stock.
	for index: int in ROWS.size():
		var row := index+BASE
		var base := Color.hex(ROWS[index][1])
		image.set_pixel(0,row,base.darkened(0.53))
		image.set_pixel(1,row,base)
		image.set_pixel(2,row,base.lightened(0.55))
		image.set_pixel(3,row,Color(ROWS[index][2],6 if index >= 16 else 10,0.81,0.37))
		image.set_pixel(4,row,Color(1,0,0,1))
		if ROWS[index].size() > 4:
			var live: Array = ROWS[index][4]
			var shine := Color.hex(int(live[0]))
			shine.a = float(live[3])
			image.set_pixel(5,row,shine)
			image.set_pixel(6,row,Color(float(live[1]),float(live[2]),0,1))
