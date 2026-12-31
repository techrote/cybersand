extends Control

var head := {}
var power := 1.0

# The schematic follows the primary-action geometry in usable_runtime.gd.
# It has no World, so points are candidate slots before contact and clearance.
static func reach_cells(item: Dictionary, strength: float) -> float:
	return float(item.get("range",0))*lerpf(0.35,1.0,strength)


static func launch_speed(item: Dictionary, strength: float) -> float:
	return float(item.speed)*lerpf(0.55,1.0,strength)


static func ray_angle(item: Dictionary, index: int) -> float:
	if item.rays==1: return 0.0
	return float(item.spread)*(2.0*index/(item.rays-1)-1.0)


static func samples(item: Dictionary) -> PackedInt32Array:
	var stride := int(item.stride)
	return PackedInt32Array(range(stride,int(item.steps)+1,stride))


static func stamp_offsets(shape: int) -> Array[Vector2i]:
	var offsets: Array[Vector2i] = [Vector2i.ZERO]
	if shape!=1: offsets.append_array([Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)])
	if shape!=0: offsets.append_array([Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN])
	return offsets


func _init() -> void:
	custom_minimum_size = Vector2(172,98)
	tooltip_text = "Primary pattern at rack power. Hollow stamp marks need matching neighbours. Aim, support, clearance and stock determine actual work."


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0d1824"))
	if head.is_empty(): return
	var p := Vector2(12,size.y/2)
	var ink: Color = head.color
	var span := size.x-24
	var line := Color("41596b")
	for i: int in 6:
		var x := 12+i*span/5
		draw_line(Vector2(x,8),Vector2(x,size.y-8),line)
	draw_line(p,Vector2(size.x-8,p.y),line)
	draw_circle(p,4,Color.WHITE)
	match String(head.category):
		"projectile":
			var velocity := Vector2(1,-0.2).normalized()*launch_speed(head,power)
			var t_max := minf(span/velocity.x,float(head.ttl))
			if head.operation==&"airburst": t_max = minf(t_max,head.fuse)
			for i: int in range(1,25):
				var t := i*t_max/24
				var pt := p+velocity*t+Vector2.DOWN*0.5*float(head.gravity)*t*t
				if pt.y>size.y-4: break
				draw_circle(pt,2,ink)
		"object":
			draw_rect(Rect2(size/2-Vector2(24,15),Vector2(48,30)),ink)
			draw_line(p,size/2-Vector2(25,0),Color("61eacf"),4)
			draw_line(size/2+Vector2(25,0),Vector2(size.x-8,p.y),Color("ffc27b"),4)
		_:
			var d := Vector2.RIGHT*span*reach_cells(head,power)/90.0
			if head.operation==&"fan_deposit":
				var offsets := samples(head)
				var height := d.x*sin(float(head.spread)) if head.rays>1 else 0.0
				if height>p.y-4: d *= (p.y-4)/height
				for i: int in head.rays:
					var ray := d.rotated(ray_angle(head,i))
					draw_line(p,p+ray,ink*0.6)
					for j: int in offsets:
						draw_circle(p+ray*float(j)/head.steps,1.9,ink)
				return
			var end := p+d
			draw_line(p,end,ink*0.6)
			if head.has("radius"):
				draw_circle(end,head.radius*2.0,ink,false,2)
			elif head.has("width"):
				for y: int in range(-head.width,head.width+1):
					draw_circle(end+Vector2.DOWN*y*4,1.7,ink)
			elif head.has("shape"):
				for offset: Vector2i in stamp_offsets(head.shape):
					var pt := end+Vector2(offset)*4
					if head.shape==3: draw_circle(pt,1.7,ink,false,1)
					else: draw_circle(pt,1.7,ink)
			else:
				draw_circle(end,2,ink)
