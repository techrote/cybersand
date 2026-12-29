extends RefCounted
# Rendering only; no physical links, collision bodies, rays or soil commands.
const PITCH: float=3.5
const MAX_MARKS: int=96

static func outline(centers: PackedVector2Array,forward: Vector2,radius: float) -> PackedVector2Array:
	var result:=PackedVector2Array()
	if centers.size()<2 or radius<=0.0 or forward.length_squared()<0.5: return result
	var axis: Vector2=forward.normalized()
	var up: Vector2=axis.rotated(-PI*0.5)*radius
	for center: Vector2 in centers: result.append(center+up)
	for i: int in range(1,9):
		result.append(centers[-1]+axis.rotated(-PI*0.5+PI*float(i)/8.0)*radius)
	for i: int in range(centers.size()-2,-1,-1):
		result.append(centers[i]-up)
	for i: int in range(1,9):
		result.append(centers[0]+axis.rotated(PI*0.5+PI*float(i)/8.0)*radius)
	result[-1]=result[0]
	return result

static func marks(path: PackedVector2Array,phase: float) -> Array[Vector4]:
	var result: Array[Vector4]=[]
	if path.size()<2 or not is_finite(phase): return result
	var lengths:=PackedFloat64Array()
	var total: float=0.0
	for i: int in range(1,path.size()):
		var length: float=path[i-1].distance_to(path[i])
		lengths.append(length)
		total+=length
	if total<=0.001 or not is_finite(total): return result
	var count: int=clampi(roundi(total/PITCH),1,MAX_MARKS)
	var spacing: float=total/float(count)
	var offset: float=fposmod(phase,1.0)*spacing
	var segment: int=0
	var start: float=0.0
	for i: int in range(count):
		var distance: float=offset+float(i)*spacing
		while segment<lengths.size()-1 and distance>=start+lengths[segment]:
			start+=lengths[segment]
			segment+=1
		var length: float=lengths[segment]
		if length<=0.001: continue
		var tangent: Vector2=(path[segment+1]-path[segment])/length
		var center: Vector2=path[segment]+tangent*clampf(distance-start,0.0,length)
		var normal: Vector2=tangent.rotated(PI*0.5)*1.65
		var a: Vector2=center-normal
		var b: Vector2=center+normal
		result.append(Vector4(a.x,a.y,b.x,b.y))
	return result

# Cosmetic suspension stroke slew, advanced once per actual turn. This array
# is never used for support, contact telemetry, damage or soil exchange.
static func update_strokes(history: PackedFloat32Array, rows: Array[Dictionary], dt: float) -> void:
	var first := history.size() != rows.size()
	if first: history.resize(rows.size())
	for i: int in range(rows.size()):
		var target := float(rows[i].extension)
		var rate := 84.0 if target < history[i] else 36.0
		history[i] = target if first else move_toward(history[i], target, dt * rate)

# Short tensioned upper return and a flexible lower span. Offsetting in
# local normals keeps the track around the wheel arcs even at full droop.
static func wrap_path(centers: PackedVector2Array, forward: Vector2, radius: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	if centers.size() < 2: return path
	var up := Vector2(forward.y, -forward.x)
	var height := -INF
	for p: Vector2 in centers: height = maxf(height, p.dot(up))
	for i: int in range(centers.size()):
		if i == 0 or i == centers.size() - 1 or centers[i].dot(up) == height:
			path.append(centers[i] + up * (radius + minf(radius * 0.65, height - centers[i].dot(up))))
	var normal := up
	for i: int in range(centers.size()-1, -1, -1):
		var target := up
		if i > 0: target = (centers[i-1] - centers[i]).normalized().rotated(-PI * 0.5)
		var angle := normal.angle_to(target)
		if i == 0 or i == centers.size()-1:
			if angle < 0.0: angle += TAU
		if angle > 0.0:
			var steps := maxi(1, ceili(angle * 3.0))
			for j: int in range(steps+1):
				path.append(centers[i] + normal.rotated(angle * float(j) / steps) * radius)
		else:
			path.append(centers[i] + (normal + target).normalized() * radius)
		normal = target
	path.append(path[0])
	return path

static func draw_wrap(host: Node2D, centers: PackedVector2Array, mounts: PackedVector2Array,
		forward: Vector2, radius: float, tint: Color, phase: float) -> void:
	var path := wrap_path(centers, forward, radius - 1.05)
	for i: int in range(centers.size()):
		var pivot := mounts[i] - forward * radius * 0.65
		host.draw_line(pivot, centers[i], Color("#18202a"), 3.3)
		host.draw_line(pivot, centers[i], tint.darkened(0.46), 1.5)
	host.draw_polyline(path, Color("#10181e"), 2.4)
	host.draw_polyline(path, Color("#445661"), 1.1)
	for mark: Vector4 in marks(path, phase):
		var outer := Vector2(mark.x, mark.y)
		var inner := Vector2(mark.z, mark.w)
		host.draw_line(outer.lerp(inner, 0.13), inner.lerp(outer, 0.16), Color("#91a0a1"), 0.8)
