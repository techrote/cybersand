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
		_: return {}
	return {"id":"%s %d×%d" % [kind,w,h],"parent":"","run":"workbench-stock-v1","model":"Local construction",
		"settings":kind,"brief":{"role":kind,"size":[w,h],"plane":"play","orientation":"upright",
		"sockets":sockets,"clearance":"Interior stays editable.","protect":[],"vary":"Select components."},"parts":parts}
