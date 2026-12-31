extends Control

var head := {}
var power := 1.0


func _init() -> void:
	custom_minimum_size = Vector2(172,98)
	tooltip_text = "Schematic at rack power. Aim, support, muzzle clearance and contact determine actual work."


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0d1824"))
	if head.is_empty(): return
	var p := Vector2(12,size.y/2)
	var ink: Color = head.color
	var span := size.x-24
	var end := p + Vector2.RIGHT * span * minf(1.0,float(head.get("range",60))/65.0) * power
	var line := Color("41596b")
	for i: int in 6:
		var x := 12+i*span/5
		draw_line(Vector2(x,8),Vector2(x,size.y-8),line)
	draw_line(p,Vector2(size.x-8,p.y),line)
	draw_circle(p,4,Color.WHITE)
	match String(head.category):
		"projectile":
			var speed := float(head.speed)*power
			var t_max := minf(span/maxf(speed,1),float(head.ttl))
			for i: int in range(1,25):
				var t := i*t_max/24
				var pt := p+Vector2(speed*t,-0.2*speed*t+0.5*float(head.gravity)*t*t)
				if pt.y>size.y-4: break
				draw_circle(pt,2,ink)
		"object":
			draw_rect(Rect2(size/2-Vector2(24,15),Vector2(48,30)),ink)
			draw_line(p,size/2-Vector2(25,0),Color("61eacf"),4)
			draw_line(size/2+Vector2(25,0),Vector2(size.x-8,p.y),Color("ffc27b"),4)
		_:
			var rays := int(head.get("rays",1))
			for i: int in rays:
				var angle := float(head.get("spread",0))*(2.0*i/maxi(1,rays-1)-1)
				var d := (end-p).rotated(angle)
				var steps := int(head.get("steps",1))
				draw_line(p,p+d,ink*0.6)
				for j: int in range(steps,0,-int(head.get("stride",1))):
					draw_circle(p+d*float(j)/steps,1.9,ink)
			if head.has("radius"): draw_circle(end,head.radius*2.2,ink,false,2)
			if head.has("width"):
				var w := Vector2.DOWN*(int(head.width)*3+2)
				draw_line(end-w,end+w,ink,4)
			if head.has("shape"):
				for x: int in range(-1,2):
					for y: int in range(-1,2):
						if head.shape==2 or x*y==0: draw_circle(end+Vector2(x,y)*4,1.7,ink)

