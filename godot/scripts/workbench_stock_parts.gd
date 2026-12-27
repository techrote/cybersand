extends RefCounted
## Selection-sized assemblies. Components are local material rectangles in
## front-to-back review order. All parts are still ordinary editable cells.
const LINING := 210
const STEEL := 62
const BRASS := 119
const REINFORCED_CONCRETE := 58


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
			parts["posts"] = [[0,3,3,h-3,REINFORCED_CONCRETE],[w-3,3,3,h-3,REINFORCED_CONCRETE]]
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
		"Seam welder":
			if w < 36 or h < 24: return {}
			# A missing column in the horizontal shelf stops the entire bank.
			# Sink each loose grain in its own steel seat until the joint fires.
			var x := (w >> 1)-4
			parts["case"] = [[0,0,w,2,STEEL],[0,h-2,w,2,STEEL],[0,2,2,h-4,STEEL],
				[w-2,2,2,h-4,STEEL],[2,2,2,h-4,302],[4,2,x-4,2,302],[4,h-4,x-4,2,302]]
			parts["heat"] = [[4,4,x-4,h-8,8]]
			for key: String in ["lining","shelf","link","plates","rail","filings"]: parts[key] = []
			var top := 2
			for y: int in range(6,h-5,6):
				parts.lining.append([x,top,2,y-top,104])
				top = y+1
				parts.shelf.append_array([[x,y,2,1,303],[x+3,y,6,1,303]])
				parts.link.append([x+2,y,1,1,303])
				parts.rail.append_array([[x+3,y+2,1,1,STEEL],[x+3,y+3,w-x-5,1,STEEL]])
				for d: int in [4,6,8]:
					parts.plates.append([x+d,y+1,1,1,308])
					parts.rail.append([x+d+1,y+2,1,1,STEEL])
					parts.filings.append([x+d,y+2,1,1,235])
			parts.lining.append([x,top,2,h-top-2,104])
		"Grout sluice":
			if w < 36 or h < 24: return {}
			# The same one-cell plug faces a close seat and a torn joint.
			# The spill collects in the lower basin on the broken side only.
			var mid := w >> 1
			var y := h >> 1
			var a := mid >> 1
			var b := mid+a
			parts["basins"] = [[0,0,2,h,STEEL],[w-2,0,2,h,STEEL],[2,h-2,w-4,2,STEEL],
				[mid-1,0,2,h-2,STEEL],[2,y,a-2,2,57],[a+1,y,mid-a-2,2,57],
				[mid+1,y,b-mid-1,2,57],[b+2,y,w-b-4,2,57]]
			parts["plugs"] = [[a,y-1,1,1,307],[b,y-1,1,1,307]]
			parts["water"] = [[2,2,mid-3,y-3,3],[mid+1,2,w-mid-3,y-3,3]]
		_: return {}
	return {"id":"%s %d×%d" % [kind,w,h],"parent":"","run":"workbench-stock-v1","model":"Local construction",
		"settings":kind,"brief":{"role":kind,"size":[w,h],"plane":"play","orientation":"upright",
		"sockets":sockets,"clearance":"Interior stays editable.","protect":[],"vary":"Select components."},"parts":parts}
