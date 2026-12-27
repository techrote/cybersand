extends RefCounted
## Selection-sized assemblies. Components are local material rectangles in
## front-to-back review order. All parts are still ordinary editable cells.
const LINING := 210
const STEEL := 62
const BRASS := 119
const CONCRETE := 58


static func make(kind: String, size: Vector2i) -> Dictionary:
	if size.x < 18 or size.y < 10 or size.x > 128 or size.y > 128: return {}
	var parts := {}
	var w := size.x
	var h := size.y
	var sockets: Array = [[0,h-1],[w-1,h-1]]
	match kind:
		"Vessel":
			parts["shell"] = [[0,0,2,h,STEEL],[w-2,0,2,h,STEEL],[2,h-2,w-4,2,STEEL]]
			parts["lining"] = [[2,0,2,h-2,LINING],[w-4,0,2,h-2,LINING],[4,h-4,w-8,2,LINING]]
			parts["rim"] = [[0,0,2,3,BRASS],[w-2,0,2,3,BRASS]]
		"Truss":
			parts["chords"] = [[0,0,w,2,STEEL],[0,h-2,w,2,STEEL]]
			var web := []
			var bays := maxi(1,roundi(float(w)/h))
			for x: int in w:
				var f := float(x)*bays/(w-1)
				var y := roundi((1.0-absf(fmod(f,2.0)-1.0))*(h-4))
				var previous: int = web.back()[1] if x > 0 else y
				web.append([x,y,1,4,STEEL])
				if absi(previous-y) >= 4:
					web.insert(web.size()-1,[x,mini(previous,y)+3,1,absi(previous-y)-2,STEEL])
			parts["web"] = web
			parts["ends"] = [[0,0,2,h,STEEL],[w-2,0,2,h,STEEL]]
		"Door frame":
			parts["posts"] = [[0,3,3,h-3,CONCRETE],[w-3,3,3,h-3,CONCRETE]]
			parts["header"] = [[0,0,w,3,STEEL]]
			parts["trim"] = [[2,3,1,h-3,BRASS],[w-3,3,1,h-3,BRASS],[3,2,w-6,1,BRASS]]
		"Firing bay","Quench trough","Kiln repair":
			if w < 36 or h < 24: return {}
			# A replaceable 7-cell shelf bridges a refractory partition.
			# Remove the link to isolate the oil. Every part can be omitted.
			var x := (w >> 1)-4
			var y := h-9
			parts["case"] = [[0,0,2,h,STEEL],[w-2,0,2,h,STEEL],[2,h-2,w-4,2,STEEL],
				[2,0,x+5,2,STEEL],[x+1,2,6,y-2,104],[x+1,y+2,6,h-y-4,104]]
			parts["fireclay"] = [[2,2,2,h-4,302],[4,h-4,x-3,2,302],
				[4,2,x-3,2,302],[x,4,1,y-4,302],[x,y+2,1,3,302]]
			parts["feed"] = [[4,y-4,x-4,9,8]]
			parts["shelf"] = [[x,y,3,2,303],[x+4,y,3,2,303]]
			if kind != "Kiln repair": parts["link"] = [[x+3,y,1,2,303]]
			if kind == "Quench trough":
				parts["wick"] = [[x+7,y-3,2,10,305]]
				parts["water"] = [[x+9,y-1,w-x-11,8,3]]
				parts["fuel"] = [[x+7,y-4,w-x-9,1,243]]
			else:
				parts["oil"] = [[x+7,y-3,w-x-9,10,16]]
				parts["fuel"] = [[x+7,y-6,w-x-9,3,243]]
		_: return {}
	return {"id":"%s %d×%d" % [kind,w,h],"parent":"","run":"workbench-stock-v1","model":"Local construction",
		"settings":kind,"brief":{"role":kind,"size":[w,h],"plane":"play","orientation":"upright",
		"sockets":sockets,"clearance":"Interior stays editable.","protect":[],"vary":"Select components."},"parts":parts}
