class_name CyberActorArt
extends Control

## Painted machines on their real part poses. Presentation only: it reads the drawn parts, the World's cell picture and
## the arriving light, and owns no pose, collider or cell. Without its data file, or switched to plain, the overlay
## draws the bare collider shapes instead. The sheet is made by tools/actor_art/paint.py.
const SHEET := "res://data/actor_art/machines.art"
const INDEX := "res://data/actor_art/machines.json"
const Treads = preload("res://scripts/pixeltanks/pixeltanks_virtual_treads.gd")
const PLATE := 100000.0
static var _data: Dictionary = {}
static var _sheet: ImageTexture
static var _detail: ImageTexture
static var _shading: ImageTexture
static var _loaded := false
var shadows := 1.0
var lamp_colour := 1.0
var _ground := Control.new()
var _mirror := Control.new()
var _points := PackedVector2Array()
var _uvs := PackedVector2Array()
var _colours := PackedColorArray()
var _indices := PackedInt32Array()
var _ground_points := PackedVector2Array()
var _ground_uvs := PackedVector2Array()
var _ground_colours := PackedColorArray()
var _ground_indices := PackedInt32Array()
var _origin := Vector2.ZERO
var _scale := Vector2.ONE
var _tone := Color.WHITE
var _trail := {}
var _clock := 0.0
var lamps: Array[Dictionary] = []     # what this frame's machines shine on the World
var drawn := {}                       # actor ids painted this frame
var casters := {}                     # actor id -> rows for actor_shadows.gd, of what is solid in the painting: no flame, no after-image
var flames := {}                      # actor id -> rows of its flames, which light the room and hide nothing
var trails := false                   # fading copies of an actor that the art marks for it. A matter of style, off unless asked for
var _casting: Variant = null
var _as := 0                          # how _sprite() records what it draws: 0 body, 3 flame

static func ready_art() -> bool:
	if _loaded: return not _data.is_empty()
	_loaded = true
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX)) if FileAccess.file_exists(INDEX) else null
	if not index is Dictionary or index.get("format") != "cybersand-actor-art" or int(index.get("version",0)) != 1: return false
	var raw := FileAccess.get_file_as_bytes(SHEET).decompress(int(index.bytes),FileAccess.COMPRESSION_DEFLATE)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	if raw.size() > 0: hash.update(raw)
	if raw.size() != int(index.bytes) or hash.finish().hex_encode() != str(index.sha256):
		push_warning("Machine art is damaged; showing plain shapes.")
		return false
	var half := raw.size()/2
	_sheet = ImageTexture.create_from_image(Image.create_from_data(int(index.size[0]),int(index.size[1]),false,Image.FORMAT_RGBA8,raw.slice(0,half)))
	_detail = ImageTexture.create_from_image(Image.create_from_data(int(index.size[0]),int(index.size[1]),false,Image.FORMAT_RGBA8,raw.slice(half)))
	_shading = ImageTexture.create_from_image(CyberMaterialShading.create_image())
	# Dress the existing link IDs. Trihex has its own polygonal shell and
	# an integral shin tool, so only the six leg sprites belong to the sheet.
	for model in ["cw_pure","cw_sidejet","cw_hauler"]:
		index.models[model] = index.models.swinger
	index.models.cw_winchbug = index.models.winchbug.duplicate(true)
	for item: Array in index.models.cw_winchbug.skin:
		if item[0] == "chassis": item[3]["wide"] = 10.0/6.0
		if item[0].begins_with("shoe_"): item[3]["wide"] = 8.0/6.0
	index.models.cw_trihex = index.models.scrabbler.duplicate(true)
	index.models.cw_trihex.skin = index.models.cw_trihex.skin.filter(func(item: Array) -> bool:
		return item[0] not in ["chassis","equipment"])
	_data = index
	return true

static func paints(model: String) -> bool:
	return ready_art() and _data.models.has(model)

func _ready() -> void:
	name = "MachineArt"
	for layer: Control in [self,_ground,_mirror]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_behind_parent = true
	_ground.name = "Ground"
	_mirror.name = "Mirror"
	for layer: Control in [_mirror,_ground]:
		layer.show_behind_parent = true
		add_child(layer)
	for layer: Control in [self,_mirror]:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/actor_art.gdshader")
		paint.set_shader_parameter("mirrored",layer == _mirror)
		layer.material = paint
	var dark := ShaderMaterial.new()
	dark.shader = preload("res://shaders/actor_ground.gdshader")
	_ground.material = dark

## World pictures this frame: {cells, world_size} and, with the lighting pass on, {lit, way, window_origin, window_size, ambient}.
func present(parts: Array, origin: Vector2, view: Vector2, area: Vector2, scene: Dictionary) -> void:
	drawn.clear()
	casters.clear()
	flames.clear()
	lamps.clear()
	_points.clear(); _uvs.clear(); _colours.clear(); _indices.clear()
	_ground_points.clear(); _ground_uvs.clear(); _ground_colours.clear(); _ground_indices.clear()
	if not ready_art() or view.x <= 0.0 or view.y <= 0.0 or area.x <= 0.0 or area.y <= 0.0:
		_flush(area)
		return
	_clock = float(scene.get("clock",0.0))
	_origin = origin
	_scale = area/view
	var known := scene.get("cells") is Texture2D
	for layer: Control in [self,_mirror,_ground]:
		var paint: ShaderMaterial = layer.material
		paint.set_shader_parameter("world_origin",origin)
		paint.set_shader_parameter("view_size",view)
		paint.set_shader_parameter("overlay_size",area)
		paint.set_shader_parameter("world_size",Vector2(scene.get("world_size",Vector2.ONE)))
		paint.set_shader_parameter("shading",_shading)
		if known: paint.set_shader_parameter("cells",scene.cells)
		if layer == _ground: continue
		paint.set_shader_parameter("sheet",_sheet)
		paint.set_shader_parameter("detail",_detail)
		paint.set_shader_parameter("sheet_size",Vector2(_data.size[0],_data.size[1]))
		paint.set_shader_parameter("twin",float(_data.size[1])*0.5)
		paint.set_shader_parameter("cells_known",known)
		paint.set_shader_parameter("clock",float(scene.get("clock",0.0)))
	receive_light(scene)
	_ground.visible = known and shadows > 0.0
	(_ground.material as ShaderMaterial).set_shader_parameter("strength",shadows)
	_mirror.visible = known and bool(scene.get("mirror",true))
	var actors := {}
	for part: Dictionary in parts:
		var id := int(part.actor_id)
		if not actors.has(id): actors[id] = []
		actors[id].append(part)
	for id: int in actors:
		var row: Array = actors[id]
		var model := str(row[0].get("model",""))
		if not _data.models.has(model) or row.any(func(p: Dictionary) -> bool: return bool(p.get("water_composed",false))): continue
		_machine(id,_data.models[model],row,Rect2(origin,view).grow(90.0))
	for id: int in _trail.keys(): if not trails or not drawn.has(id): _trail.erase(id)
	_flush(area)

func receive_light(light: Dictionary) -> void:
	var lamps: bool = light.get("lit") is Texture2D and light.get("way") is Texture2D
	for layer: Control in [self,_mirror]:
		var paint: ShaderMaterial = layer.material
		paint.set_shader_parameter("lamps",lamps)
		paint.set_shader_parameter("lamp_colour",lamp_colour*float(light.get("seen",1.0)))
		paint.set_shader_parameter("open_day",clampf(float(light.get("ambient",1.0)),0.0,1.0) if lamps else 1.0)
		paint.set_shader_parameter("daylight",clampf(float(light.get("ambient",1.0)),0.0,1.0)*0.55+0.45*clampf(float(light.get("actor",1.0)),0.0,1.0) if lamps else 1.0)
		if lamps:
			for key: String in ["lit","way","lean_a","lean_b","gloss","window_origin","window_size"]: if light.has(key): paint.set_shader_parameter(key,light[key])
		# The air in front of an actor and the light behind it, as on everything else that stands in Play.
		paint.set_shader_parameter("air_on",lamps and light.get("air") is Texture2D)
		if light.get("air") is Texture2D: for key: String in ["air","air_cells","air_thick","rim"]: paint.set_shader_parameter(key,light[key])
	(_mirror.material as ShaderMaterial).set_shader_parameter("squeeze",float(light.get("reflect",0.0)))
	# A body with a shadow of its own needs no dark blob under each part. The landing mark below a falling one stays.
	(_ground.material as ShaderMaterial).set_shader_parameter("blobs",1.0-clampf(float(light.get("cast",0.0)),0.0,1.0))

func _flush(area: Vector2) -> void:
	for row: Array in [[self,_points,_uvs,_colours,_indices],[_mirror,_points,_uvs,_colours,_indices],[_ground,_ground_points,_ground_uvs,_ground_colours,_ground_indices]]:
		var item: RID = row[0].get_canvas_item()
		RenderingServer.canvas_item_clear(item)
		RenderingServer.canvas_item_set_custom_rect(item,true,Rect2(Vector2.ZERO,area))
		if not row[4].is_empty(): RenderingServer.canvas_item_add_triangle_array(item,row[4],row[1],row[3],row[2])

func _pack(glow: float, blur: float = 0.0, cover: float = 1.0) -> float:
	return floorf(clampf(glow,0.0,2.0)*31.0)+64.0*floorf(clampf(blur,0.0,1.0)*63.0)+4096.0*floorf(clampf(cover,0.0,1.0)*63.0)

# One sprite. pose carries the part, at its own centre in cells; size in cells may be stretched or mirrored.
func _sprite(region: Array, pose: Transform2D, size_: Vector2, light: float) -> void:
	var first := _points.size()
	var half := size_*0.5
	for corner: Vector2 in [Vector2(-half.x,-half.y),Vector2(half.x,-half.y),half,Vector2(-half.x,half.y)]:
		_points.append((pose*corner-_origin)*_scale)
		_colours.append(Color(light,_tone.g,_tone.b,1.0))
	if _casting != null: CyberActorShadows.part(_casting,pose,size_,_as,Rect2(region[0],region[1],region[2],region[3]),fmod(light,64.0)/31.0)
	var w := Vector2(_data.size[0],_data.size[1])
	var a := Vector2(region[0],region[1])/w
	var b := Vector2(region[0]+region[2],region[1]+region[3])/w
	_uvs.append_array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)])
	_indices.append_array([first,first+1,first+2,first,first+2,first+3])

func _between(from: Vector2, to: Vector2, region: Array, width: float, light: float) -> void:
	var along := to-from
	if along.length_squared() < 0.0004: return
	# A link sprite is ten cells long plus its margin; the margin stretches with it.
	var texels := float(_data.texels)
	var size_ := Vector2(width*(region[2]/texels)/maxf(region[2]/texels-0.8,0.5),along.length()*region[3]/texels/10.0)
	_sprite(region,Transform2D(along.angle()-PI*0.5,(from+to)*0.5),size_,light)

func _machine(id: int, look: Dictionary, parts: Array, near: Rect2) -> void:
	var pose := {}
	var spin := {}
	var bounds := Rect2(parts[0].transform.origin,Vector2.ZERO)
	for part: Dictionary in parts:
		pose[str(part.part_id)] = part.transform
		spin[str(part.part_id)] = float(part.get("spin",0.0))
		var t: Transform2D = part.transform
		var reach: Vector2 = t.x.abs()*part.size.x*0.5+t.y.abs()*part.size.y*0.5
		bounds = bounds.merge(Rect2(t.origin-reach,reach*2.0))
		if part.has("rollers"):
			for roller: Vector2 in part.rollers: bounds = bounds.merge(Rect2(t*roller-Vector2.ONE*part.radius,Vector2.ONE*2.0*part.radius))
	drawn[id] = bounds
	if not near.intersects(bounds): return
	if parts[0].has("craft_pose"): pose["*craft"] = parts[0].craft_pose
	var cue: Dictionary = parts[0].get("cue",{})
	var turn := -1.0 if float(cue.get("facing",1.0)) < 0.0 else 1.0
	var charge := clampf(float(cue.get("charge",0.0)),0.0,1.0)
	var thrust := clampf(absf(float(cue.get("thrust",0.0))),0.0,1.0)
	var live := bool(cue.get("live",true))
	_tone = Color(0,floorf(maxf(bounds.position.x,0.0))*4096.0+floorf(clampf(bounds.end.x,0.0,4095.0)),floorf(maxf(bounds.position.y,0.0))*4096.0+floorf(clampf(bounds.end.y,0.0,4095.0)),1)
	var lights := {"charge":0.30+1.5*charge,"thrust":0.35+1.2*thrust if live else 0.12,"power":1.0 if live else 0.2,"puff":1.0}
	var regions: Dictionary = _data.regions
	for part: Dictionary in parts: _press(part)
	_landing(bounds)
	var stack: Array = []
	for row: Array in look.get("skin",[]): stack.append([float(row[2]),0,row])
	for row: Array in look.get("links",[]): stack.append([float(row[6]),1,row])
	if look.has("track"):
		for part: Dictionary in parts: if part.has("rollers"): stack.append([0.5,2,part])
	stack.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var start := _points.size()
	_casting = PackedFloat32Array()
	_as = 3
	_plumes(look,pose,thrust,charge,live)
	flames[id] = _casting
	_as = 0
	_casting = PackedFloat32Array()
	for row: Array in stack:
		match int(row[1]):
			0:
				var item: Array = row[2]
				if not pose.has(item[0]): continue
				var region: Array = regions[item[1]]
				var how: Dictionary = item[3]
				var flip: float = turn if how.has("f") else 1.0
				var at := Vector2(region[4],region[5])
				if how.has("o"): at += Vector2(how.o[0],how.o[1])
				at.x *= flip
				var texels := float(_data.texels)
				if item[0] == "*craft" and not bool(parts[0].get("whole",true)):
					_broken(parts,region,pose["*craft"],_pack(float(lights.get(how.get("g",""),1.0))))
					continue
				_sprite(region,(pose[item[0]] as Transform2D).translated_local(at),Vector2(region[2]*flip*float(how.get("wide",1.0)),region[3])/texels,
					_pack(float(lights.get(how.get("g",""),1.0)),smoothstep(7.0,26.0,absf(spin[item[0]])) if how.has("s") else 0.0))
			1:
				var link: Array = row[2]
				if pose.has(link[0]) and pose.has(link[2]):
					_between(pose[link[0]]*Vector2(link[1][0],link[1][1]),pose[link[2]]*Vector2(link[3][0],link[3][1]),regions[link[4]],float(link[5]),_pack(1.0))
			2: _tracks(row[2],look.track)
	for lamp: Array in look.get("lamps",[]):
		if not live or not pose.has(lamp[0]): continue
		var follow := 1.0 if lamp[8] == "power" else thrust if lamp[8] == "thrust" else charge
		if follow < 0.04: continue
		var body: Transform2D = pose[lamp[0]]
		lamps.append({"actor":id,"at":body*Vector2(float(lamp[1])*(turn if lamp[9] else 1.0),lamp[2]),"aim":body.basis_xform(Vector2(float(lamp[3])*(turn if lamp[9] else 1.0),lamp[4])).normalized(),
			"reach":float(lamp[5]),"cone":float(lamp[6]),"soft":0.22,"colour":Color(str(lamp[7])),"power":follow*float(lamp[10])})
	casters[id] = _casting
	_casting = null
	if look.has("ring"):                 # charge lamps round the flywheel port light one after another
		var ring: Array = look.ring
		for i: int in 9:
			var on: float = charge*9.0-float(i)
			var a := -PI*0.5+(float(i)-4.0)*PI/5.2
			_sprite(regions[ring[4]],(pose[ring[0]] as Transform2D).translated_local(Vector2(ring[1],ring[2])+Vector2.from_angle(a)*float(ring[3])),Vector2.ONE*(1.4 if on > 0.0 else 0.9),_pack(clampf(on,0.0,1.0)*1.6+0.05))
	if cue.get("rope") is Vector2:
		_between(pose[str(parts[0].part_id)]*Vector2(0,-parts[0].size.y*0.5),cue.rope,regions.rope,0.8,_pack(1.0))
	if trails and bool(look.get("ghost",false)): _after_image(id,start,cue)

# Every link rides the real belt: its place comes from the measured tread phase, its lean from the path under it.
func _tracks(part: Dictionary, art: Array) -> void:
	var hull: Transform2D = part.transform
	var regions: Dictionary = _data.regions
	var texels := float(_data.texels)
	var wheel: Array = regions[art[0]]
	var link: Array = regions[art[1]]
	var mounts: Array = Array(part.get("mounts",[]))
	for i: int in part.rollers.size():
		var hub: Vector2 = part.rollers[i]
		var pivot: Vector2 = mounts[i] if i < mounts.size() else hub+Vector2(0,-5)
		_between(hull*(pivot+Vector2(2.4 if hub.x < 0.0 else -2.4,0.4)),hull*hub,regions.strut,2.0,_pack(1.0))
	for hub: Vector2 in part.rollers:
		_sprite(wheel,hull*Transform2D(float(part.phase),hub),Vector2(wheel[2],wheel[3])/texels*(float(part.radius)-0.7)/float(part.radius),_pack(1.0,smoothstep(9.0,30.0,absf(float(part.get("belt_rate",0.0))))))
	var path: PackedVector2Array = Treads.wrap_path(part.rollers,Vector2.RIGHT,float(part.radius)-1.05)
	for stroke: Vector4 in Treads.marks(path,float(part.tread_phase)):
		var a := Vector2(stroke.x,stroke.y)
		var b := Vector2(stroke.z,stroke.w)
		_sprite(link,hull*Transform2D((a-b).angle()+PI*0.5,(a+b)*0.5),Vector2(link[2],link[3])/texels,_pack(1.0))
	if part.has("support_legs"):
		var legs: PackedVector2Array = part.support_legs
		for i: int in range(0,legs.size(),2): _between(hull*legs[i],hull*legs[i+1],regions.strut,2.4,_pack(1.0))
	if part.has("winch_line"): _between(hull*Vector2(part.winch_line[0]),part.winch_line[1],regions.rope,0.8,_pack(1.0))

func _plumes(look: Dictionary, pose: Dictionary, thrust: float, charge: float, live: bool) -> void:
	if not live: return
	for jet: Array in look.get("jets",[]):
		if not pose.has(jet[0]): continue
		var push := thrust if jet[5] == "thrust" else clampf(1.0-charge*4.0,0.0,1.0)*thrust
		if push < 0.06: continue
		var at: Transform2D = pose[jet[0]]
		var flick := 0.86+0.14*sin(_clock*47.0+float(jet[1][0])*3.0)
		var from := at*Vector2(jet[1][0],jet[1][1])
		var to := from+at.basis_xform(Vector2(jet[2][0],jet[2][1]))*float(jet[3])*(0.25+0.75*push)*flick
		_between(from,to,_data.regions[jet[6]],float(jet[4]),_pack(1.4,0.0,0.35+0.6*push))

# A damaged craft: only the cells it still has carry their piece of the painting.
func _broken(parts: Array, region: Array, craft: Transform2D, light: float) -> void:
	var texels := float(_data.texels)
	var inverse := craft.affine_inverse()
	for part: Dictionary in parts:
		var at: Vector2 = inverse*(part.transform as Transform2D).origin-Vector2(region[4],region[5])
		var corner: Vector2 = Vector2(region[2],region[3])*0.5+(at-part.size*0.5)*texels
		_sprite([region[0]+corner.x,region[1]+corner.y,part.size.x*texels,part.size.y*texels],part.transform,part.size,light)

func _after_image(id: int, start: int, cue: Dictionary) -> void:
	var speed := Vector2(cue.get("velocity",Vector2.ZERO)).length()
	var now := int(_clock*1000.0)
	var trail: Array = _trail.get_or_add(id,[])
	if trail.is_empty() or absi(now-int(trail[-1][0])) >= 45:
		var world := PackedVector2Array()
		for i: int in range(start,_points.size()): world.append(_points[i]/_scale+_origin)
		trail.append([now,world,_uvs.slice(start),speed])
		if trail.size() > 4: trail.pop_front()
	var strength := smoothstep(70.0,150.0,speed)*0.34
	if strength < 0.03: return
	for k: int in trail.size()-1:
		var first := _points.size()
		var row: Array = trail[k]
		for i: int in row[1].size():
			_points.append((row[1][i]-_origin)*_scale)
			_uvs.append(row[2][i])
			_colours.append(Color(_pack(0.9,0.0,strength*float(k+1)/float(trail.size())),_tone.g,_tone.b,1.0))
		for q: int in row[1].size()/4: _indices.append_array([first+q*4,first+q*4+1,first+q*4+2,first+q*4,first+q*4+2,first+q*4+3])

func _press(part: Dictionary) -> void:
	var rows: Array = [[part.transform.origin,part.size*0.5,1.0 if str(part.get("shape","")) == "circle" else 0.0]]
	for roller: Vector2 in part.get("rollers",PackedVector2Array()): rows.append([part.transform*roller,Vector2.ONE*part.radius,1.0])
	for row: Array in rows:
		var half: Vector2 = row[1]
		var reach: float = half.length()+7.0
		var first := _ground_points.size()
		for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			_ground_points.append((row[0]+corner*reach-_origin)*_scale)
			_ground_uvs.append(row[0])
			_ground_colours.append(Color(half.x,half.y,row[2],part.transform.get_rotation()))
		_ground_indices.append_array([first,first+1,first+2,first,first+2,first+3])

func _landing(bounds: Rect2) -> void:
	var foot := Vector2(bounds.get_center().x,bounds.end.y)
	var half := bounds.size.x*0.55+1.0
	var first := _ground_points.size()
	for corner: Vector2 in [Vector2(-half,0),Vector2(half,0),Vector2(half,3),Vector2(-half,3)]:
		_ground_points.append((foot+corner-_origin)*_scale)
		_ground_uvs.append(foot)
		_ground_colours.append(Color(half,3.0,2.0,0.0))
	_ground_indices.append_array([first,first+1,first+2,first,first+2,first+3])
