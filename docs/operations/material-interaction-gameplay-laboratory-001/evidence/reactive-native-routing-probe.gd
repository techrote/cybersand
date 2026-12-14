extends SceneTree
const Reactive = preload("/workspace/scratch/288592b42f74/lab-reactive/godot/scripts/material_gameplay_reactive_scenes.gd")
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var setup: Dictionary = Reactive.create(Reactive.IDS[0],policy)
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	assert(world.diagnostic_reset({"workers":1,"extent":Vector2i(1024,512),"liquid_policy":policy,"wave_flow":true}))
	world.set_simulation_window_enabled(true)
	world.set_simulation_window(Vector2i.ZERO,Vector2i(1024,512),0,0)
	for row: Array in setup.edits: assert(world.diagnostic_fill_rect(Vector2i(row[0],row[1]),Vector2i(row[2],row[3]),row[4]))
	for tick: int in range(4800):
		if tick == 180: assert(world.diagnostic_fill_rect(Vector2i(228,132),Vector2i(7,65),0))
		assert(world.simulation_tick())
		if tick+1 in [180,1200,2400,3600,4800]:
			var snapshot: Dictionary = world.diagnostic_snapshot(Vector2i.ZERO,Vector2i(512,512))
			var cells: PackedByteArray = snapshot.cells
			var distribution: Dictionary = {}
			var min_x := 999
			var max_x := 0
			var max_y := 0
			for y: int in range(512):
				for x: int in range(512):
					if cells[y*512+x] != 3: continue
					min_x = mini(x,min_x); max_x = maxi(x,max_x);max_y=maxi(y,max_y)
					if x < 220: continue
					var key := "%d,%d" % [x/20*20,y/20*20]
					distribution[key] = int(distribution.get(key,0))+1
			print("DISTRIBUTION ",tick+1," ",JSON.stringify({"min_x":min_x,"max_x":max_x,"max_y":max_y,"grid20":distribution}))
	quit()
