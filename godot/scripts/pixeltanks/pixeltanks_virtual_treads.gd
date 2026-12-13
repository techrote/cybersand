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
