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
		"Lab vat","Brine lock","Heat dump","Strip relay":
			if w < 36 or h < 24: return {}
			parts = _envelope(kind,w,h)
		_: return {}
	return {"id":"%s %d×%d" % [kind,w,h],"parent":"","run":"workbench-stock-v1","model":"Local construction",
		"settings":kind,"brief":{"role":kind,"size":[w,h],"plane":"play","orientation":"upright",
		"sockets":sockets,"clearance":"Interior stays editable.","protect":[],"vary":"Select components."},"parts":parts}


# Field assemblies use the same component review, locks and receipts as a
# hand-made part. All apertures and liquids live on the selected plane.
static func _envelope(kind: String, w: int, h: int) -> Dictionary:
	var bolt := CyberMaterialFinish.value(62,114)
	var cladding := CyberMaterialFinish.value(64,105)
	var beam := CyberMaterialFinish.value(311,92)
	var casing := CyberMaterialFinish.value(68,108)
	var mid := w >> 1
	var ledge := h >> 1
	var parts := {
		"feet":[[0,h-3,6,3,beam],[w-6,h-3,6,3,beam],[0,h-4,w,1,bolt]],
	}
	match kind:
		"Lab vat":
			# The window holds the shell together. Only the independent liner
			# keeps acid off the structure. Omit Seal to test a real bad joint.
			var window := CyberMaterialFinish.value(310,90)
			var liner := CyberMaterialFinish.value(71,60)
			var boss := CyberMaterialFinish.value(63,110)
			var port := maxi(4,h >> 2)
			parts["shell"] = [[1,4,3,4,beam],[w-4,4,3,4,beam],[1,8+port,3,h-14-port,beam],
				[w-4,8+port,3,h-14-port,beam],[1,h-6,w-2,2,beam],
				[0,2,w,2,bolt],[mid-5,0,10,2,casing],[0,5,2,2,boss],[w-2,5,2,2,boss]]
			parts["ports"] = [[1,8,3,port,window],[w-4,8,3,port,window]]
			parts["liner"] = [[4,4,2,h-10,liner],[w-6,4,2,h-10,liner],
				[6,h-8,mid-8,2,liner],[mid+2,h-8,w-mid-8,2,liner]]
			parts["seal"] = [[mid-2,h-8,4,2,liner]]
			parts["acid"] = [[6,9,w-12,h-17,12]]
		"Brine lock":
			var seat := CyberMaterialFinish.value(313,97)
			var left := mid >> 1
			var right := mid+left
			parts["chambers"] = [[0,1,2,h-5,cladding],[mid-1,1,2,h-5,casing],[w-2,1,2,h-5,cladding],
				[0,0,mid,1,77],[mid,0,w-mid,1,80],[2,h-6,w-4,2,beam]]
			parts["deck"] = [[2,ledge,left-4,2,bolt],[left+3,ledge,mid-left-4,2,bolt],
				[mid+1,ledge,right-mid-3,2,bolt],[right+3,ledge,w-right-5,2,bolt]]
			for key: String in ["lining","lip"]: parts[key] = []
			for x: int in [left,right]:
				parts.lining.append([x-2,ledge,2,2,seat])
				parts.lip.append([x+1,ledge,2,2,seat])
			parts["brine"] = [[2,4,mid-3,ledge-4,24]]
			parts["water"] = [[mid+1,4,w-mid-3,ledge-4,3]]
		"Heat dump":
			# One consumable layer and an independent spare. Once breached,
			# the same heat can reach the catch bath under the throat.
			var firebrick := 104
			var seat := CyberMaterialFinish.value(312,95)
			var lining := CyberMaterialFinish.value(312,96)
			parts["hopper"] = [[1,1,3,h-5,beam],[w-4,1,3,h-5,beam],[0,0,w,1,bolt],
				[4,1,2,ledge-1,firebrick],[w-6,1,2,ledge-1,firebrick],
				[4,ledge,mid-10,2,firebrick],[mid+6,ledge,w-mid-10,2,firebrick],
				[4,h-6,w-8,2,cladding],[mid-3,1,6,1,79]]
			parts["tile"] = [[mid-6,ledge,12,1,lining]]
			parts["spare"] = [[mid-6,ledge+1,12,1,seat]]
			parts["heat"] = [[6,4,w-12,ledge-4,8]]
			parts["bath"] = [[4,h-9,w-8,3,3]]
		"Strip relay":
			# Keep the 23-cell run inside the working range of a single live
			# core. The selection changes the bay width, never the voltage.
			var lead := CyberMaterialFinish.value(314,99)
			var lamp := CyberMaterialFinish.value(231,113)
			var wire_y := ledge+2
			parts["case"] = [[0,h-6,w,2,bolt],[0,4,2,h-10,cladding],[w-2,4,2,h-10,cladding],
				[0,2,w,2,bolt],[mid-6,0,12,2,casing],[2,wire_y+1,w-4,2,beam]]
			parts["oven"] = [[mid-5,4,2,wire_y-4,104],[mid+3,4,2,wire_y-4,104]]
			parts["heat"] = [[mid-3,wire_y-4,6,4,8]]
			parts["socket"] = [[mid-15,wire_y-1,3,2,28],[mid-16,wire_y-2,1,3,79]]
			parts["core"] = [[mid-12,wire_y,9,1,317],[mid+3,wire_y,8,1,317]]
			parts["sleeve"] = [[mid-3,wire_y,6,1,lead]]
			parts["lamp"] = [[mid+11,wire_y-3,4,4,lamp],[mid+10,wire_y-4,6,1,casing]]
			# A red push collar marks the live input. The overhang on the
			# output is a light housing, clear of the copper path below it.
			var tray := CyberMaterialFinish.value(68,109)
			var collar := CyberMaterialFinish.value(63,110)
			parts["mount"] = [[mid-16,wire_y-4,2,2,collar],[mid-16,wire_y-6,6,2,casing],
				[mid+10,wire_y-6,6,2,cladding],[mid+10,wire_y-3,1,3,bolt],[mid+15,wire_y-3,1,4,bolt],
				[mid-7,4,2,3,casing],[mid+5,4,2,3,casing]]
			if w >= 48:
				parts.mount.append_array([[2,wire_y-4,mid-18,5,tray],[mid+16,wire_y-4,w-mid-18,5,tray],
					[mid-18,4,2,wire_y-8,cladding],[mid+16,4,2,wire_y-8,cladding]])
			var rack := h-9-wire_y
			if rack >= 7:
				parts["rack"] = [[mid-15,wire_y+3,2,rack,bolt],[mid+13,wire_y+3,2,rack,bolt],
					[mid-13,h-12,6,2,collar],[mid-7,h-12,20,2,tray],[mid-13,h-10,26,1,tray],
					[mid-13,h-9,21,3,tray],[mid+8,h-9,5,3,casing]]
				for x: int in range(mid-10,mid+13,5):
					parts.rack.append([x,wire_y+3,1,rack-6,cladding])
	return parts
