extends RefCounted

# Read-only certificates for a bounded corrective path between actual RID
# transforms. These are sweep enclosures, never extra physical pose samples.
# Keep all world-coordinate arithmetic scalar-double: Vector2 multiplies would
# round to float32 and cannot certify the small gaps between eroded fragments.
const PIECES: int = 16
const ROUND_UNIT: float = 2.220446049250313e-16
const ROUND_OPERATIONS: float = 256.0
const FLOAT32_ROTATION_NORM_ERROR: float = 1.0/8388608.0

static func path(first: Transform2D, last: Transform2D, reference: Vector2) -> Dictionary:
	if not first.is_finite() or not last.is_finite() or not reference.is_finite(): return {}
	for basis: Transform2D in [first,last]:
		# The installed Rapier rotation is conformal. A scale/shear introduced
		# elsewhere cannot silently enter the rigid-compound certificate.
		if basis.x.x!=basis.y.y or basis.x.y!=-basis.y.x: return {}
	var n0: float = sqrt(float(first.x.x)*float(first.x.x)+float(first.x.y)*float(first.x.y))
	var n1: float = sqrt(float(last.x.x)*float(last.x.x)+float(last.x.y)*float(last.x.y))
	if not is_finite(n0) or not is_finite(n1) \
		or absf(n0-1.0)>FLOAT32_ROTATION_NORM_ERROR or absf(n1-1.0)>FLOAT32_ROTATION_NORM_ERROR: return {}
	var angle: float = atan2(float(first.x.y),float(first.x.x))
	var rotation: float = wrapf(atan2(float(last.x.y),float(last.x.x))-angle,-PI,PI)
	var c0: Array[float] = [float(first.origin.x)+float(first.x.x)*float(reference.x)+float(first.y.x)*float(reference.y),
		float(first.origin.y)+float(first.x.y)*float(reference.x)+float(first.y.y)*float(reference.y)]
	var c1: Array[float] = [float(last.origin.x)+float(last.x.x)*float(reference.x)+float(last.y.x)*float(reference.y),
		float(last.origin.y)+float(last.x.y)*float(reference.x)+float(last.y.y)*float(reference.y)]
	return {"first":first,"last":last,"reference":[float(reference.x),float(reference.y)],
		"com0":c0,"com1":c1,"angle":angle,"rotation":rotation,"norm":n0,"norm_delta":n1-n0,
		"maximum_norm":maxf(n0,n1)}

static func corners(rectangles: PackedInt32Array, index: int, reference: Array) -> Array:
	var at: int = index*4
	var x: float = float(rectangles[at])-float(reference[0])
	var y: float = float(rectangles[at+1])-float(reference[1])
	var w: float = float(rectangles[at+2])
	var h: float = float(rectangles[at+3])
	return [[x,y],[x+w,y],[x+w,y+h],[x,y+h]]

static func point(p: Dictionary, local: Array, t: float) -> Array[float]:
	# Exact reported endpoints avoid substituting trig reconstructions for the
	# actual float32 RID basis. Interior values only evaluate the enclosure.
	if t==0.0 or t==1.0:
		var pose: Transform2D = p.first if t==0.0 else p.last
		var x: float = float(local[0])+float(p.reference[0])
		var y: float = float(local[1])+float(p.reference[1])
		return [float(pose.origin.x)+float(pose.x.x)*x+float(pose.y.x)*y,
			float(pose.origin.y)+float(pose.x.y)*x+float(pose.y.y)*y]
	var angle: float = float(p.angle)+float(p.rotation)*t
	var scale: float = float(p.norm)+float(p.norm_delta)*t
	var cs: float = cos(angle)
	var sn: float = sin(angle)
	return [float(p.com0[0])+(float(p.com1[0])-float(p.com0[0]))*t+scale*(cs*float(local[0])-sn*float(local[1])),
		float(p.com0[1])+(float(p.com1[1])-float(p.com0[1]))*t+scale*(sn*float(local[0])+cs*float(local[1]))]

static func curvature(p: Dictionary, local: Array) -> float:
	var radius: float = sqrt(float(local[0])*float(local[0])+float(local[1])*float(local[1]))
	var rotation: float = absf(float(p.rotation))
	# With measured endpoint norm n and angle theta interpolated linearly,
	# |point''| <= r*(max(n)*theta'^2+2*|n'|*|theta'|). This explicitly encloses
	# the tiny endpoint basis norm drift instead of assuming unit float32 rows.
	return radius*(float(p.maximum_norm)*rotation*rotation+2.0*absf(float(p.norm_delta))*rotation)

static func local_extent(points: Array) -> float:
	var extent: float = 0.0
	for point_value: Array in points:
		extent = maxf(extent,absf(float(point_value[0]))+absf(float(point_value[1])))
	return extent

static func rounding_bound(a: Dictionary, b: Dictionary, extent_a: float = 0.0, extent_b: float = 0.0) -> float:
	var magnitude: float = 1.0+extent_a+extent_b
	for p: Dictionary in [a,b]:
		for key: String in ["com0","com1","reference"]:
			magnitude += absf(float(p[key][0]))+absf(float(p[key][1]))
	# A gamma_n forward-error allowance for the bounded scalar-double
	# coordinate, dot-product, norm and trig reconstruction arithmetic. It is
	# subtracted from a separating gap, never added as penetration tolerance.
	var gamma: float = ROUND_OPERATIONS*ROUND_UNIT/(1.0-ROUND_OPERATIONS*ROUND_UNIT)
	return magnitude*gamma

static func rectangle_bounds(p: Dictionary, local: Array) -> Array[float]:
	var left: float = INF
	var top: float = INF
	var right: float = -INF
	var bottom: float = -INF
	var k: float = 0.0
	for corner: Array in local:
		k = maxf(k,curvature(p,corner))
		for t: float in [0.0,1.0]:
			var value: Array = point(p,corner,t)
			left = minf(left,float(value[0]));right = maxf(right,float(value[0]))
			top = minf(top,float(value[1]));bottom = maxf(bottom,float(value[1]))
	var allowance: float = k*.125+rounding_bound(p,p,local_extent(local))
	return [left-allowance,top-allowance,right+allowance,bottom+allowance]

static func separated_bounds(a: Array, b: Array) -> bool:
	return float(a[2])<=float(b[0]) or float(b[2])<=float(a[0]) \
		or float(a[3])<=float(b[1]) or float(b[3])<=float(a[1])

static func exact_sum(a: float, b: float) -> Array[float]:
	# Knuth TwoSum: if the residual is zero, the finite binary sum was exact.
	# This proves exact grid tangency; it is not a near-zero acceptance rule.
	var value: float = a+b
	var recovered: float = value-a
	var residual: float = (a-(value-recovered))+(b-recovered)
	return [value,residual]

static func exact_linear_axis(a: Dictionary, ar: Array, b: Dictionary, br: Array) -> Dictionary:
	for p: Dictionary in [a,b]:
		if float(p.rotation)!=0.0 or float(p.norm_delta)!=0.0: return {}
		var first: Transform2D = p.first
		var last: Transform2D = p.last
		if first.x!=last.x or first.y!=last.y: return {}
		if float(p.norm)!=1.0: return {}
		for value: float in [first.x.x,first.x.y,first.y.x,first.y.y]:
			if value not in [-1.0,0.0,1.0]: return {}
	for axis: int in range(2):
		var ranges: Array = []
		var exact: bool = true
		for index: int in range(2):
			var p: Dictionary = a if index==0 else b
			var local_points: Array = ar if index==0 else br
			var ends: Array = []
			for pose: Transform2D in [p.first,p.last]:
				var low: float = INF
				var high: float = -INF
				for local: Array in local_points:
					var x: Array = exact_sum(float(local[0]),float(p.reference[0]))
					var y: Array = exact_sum(float(local[1]),float(p.reference[1]))
					var integer: float = float(pose.x[axis])*float(x[0])+float(pose.y[axis])*float(y[0])
					var world: Array = exact_sum(float(pose.origin[axis]),integer)
					if x[1]!=0.0 or y[1]!=0.0 or x[0]!=roundf(x[0]) or y[0]!=roundf(y[0]) \
						or world[1]!=0.0 or not is_finite(world[0]): exact = false;break
					low = minf(low,float(world[0]));high = maxf(high,float(world[0]))
				if not exact: break
				ends.append([low,high])
			if not exact: break
			ranges.append(ends)
		if not exact: continue
		for order: int in [1,-1]:
			var minimum: float = INF
			var ordered: bool = true
			for endpoint: int in range(2):
				var gap: Array = exact_sum(float(ranges[1][endpoint][0]),-float(ranges[0][endpoint][1])) if order==1 \
					else exact_sum(float(ranges[0][endpoint][0]),-float(ranges[1][endpoint][1]))
				if gap[1]!=0.0 or not is_finite(gap[0]) or float(gap[0])<0.0: ordered=false;break
				minimum = minf(minimum,float(gap[0]))
			if ordered:
				return {"ok":true,"outcome":"ExactAxisAlignedTranslationClear","pieces":1,
					"minimum_separation":minimum,"curvature_allowance":0.0,"rounding_allowance":0.0,
					"axis":axis,"order":order,"exact_endpoint_sums":true}
	return {}

static func rectangle_pair(a: Dictionary, ar: Array, b: Dictionary, br: Array) -> Dictionary:
	var exact: Dictionary = exact_linear_axis(a,ar,b,br)
	if not exact.is_empty(): return exact
	var error: float = rounding_bound(a,b,local_extent(ar),local_extent(br))
	var ka: float = 0.0
	var kb: float = 0.0
	for p: Array in ar: ka = maxf(ka,curvature(a,p))
	for p: Array in br: kb = maxf(kb,curvature(b,p))
	var sagitta: float = (ka+kb)/(8.0*float(PIECES*PIECES))
	if not is_finite(sagitta) or not is_finite(error): return {"ok":false,"outcome":"InvalidCertificateArithmetic"}
	var minimum: float = INF
	var axis_tests: int = 0
	for piece: int in range(PIECES):
		var start: float = float(piece)/float(PIECES)
		var end: float = float(piece+1)/float(PIECES)
		var aa: Array = [[],[]]
		var bb: Array = [[],[]]
		for p: Array in ar:
			aa[0].append(point(a,p,start));aa[1].append(point(a,p,end))
		for p: Array in br:
			bb[0].append(point(b,p,start));bb[1].append(point(b,p,end))
		var best: float = -INF
		var separated: bool = false
		for path_value: Dictionary in [a,b]:
			for t: float in [start,(start+end)*.5,end]:
				var theta: float = float(path_value.angle)+float(path_value.rotation)*t
				for axis: Array in [[cos(theta),sin(theta)],[-sin(theta),cos(theta)]]:
					axis_tests += 1
					var forward: float = INF
					var backward: float = INF
					for endpoint: int in range(2):
						var amin: float = INF
						var amax: float = -INF
						var bmin: float = INF
						var bmax: float = -INF
						for p: Array in aa[endpoint]:
							var projection: float = float(p[0])*float(axis[0])+float(p[1])*float(axis[1])
							amin = minf(amin,projection);amax = maxf(amax,projection)
						for p: Array in bb[endpoint]:
							var projection: float = float(p[0])*float(axis[0])+float(p[1])*float(axis[1])
							bmin = minf(bmin,projection);bmax = maxf(bmax,projection)
						forward = minf(forward,bmin-amax)
						backward = minf(backward,amin-bmax)
					# One axis AND one separation order must work at both ends.
					best = maxf(best,maxf(forward,backward)-sagitta-error)
					if best>=0.0:
						separated = true
						break
				if separated: break
			if separated: break
		if not is_finite(best) or best<0.0:
			return {"ok":false,"outcome":"SynchronizedPairNotSeparated","piece":piece+1,
				"margin":best,"curvature_allowance":sagitta,"rounding_allowance":error}
		minimum = minf(minimum,best)
	return {"ok":true,"pieces":PIECES,"minimum_separation":minimum,
		"curvature_allowance":sagitta,"rounding_allowance":error,"axis_tests":axis_tests}

static func projected_interval(p: Dictionary, corners_value: Array, t: float, axis: Array) -> Array[float]:
	var low: float = INF
	var high: float = -INF
	for local: Array in corners_value:
		var world: Array = point(p,local,t)
		var projection: float = float(world[0])*float(axis[0])+float(world[1])*float(axis[1])
		low = minf(low,projection);high = maxf(high,projection)
	return [low,high]

static func projected_mid_derivative(p: Dictionary, local: Array, axis: Array) -> float:
	var angle: float = float(p.angle)+float(p.rotation)*.5
	var scale: float = float(p.norm)+float(p.norm_delta)*.5
	var x: float = cos(angle)*float(local[0])-sin(angle)*float(local[1])
	var y: float = sin(angle)*float(local[0])+cos(angle)*float(local[1])
	var dx: float = float(p.com1[0])-float(p.com0[0])+float(p.norm_delta)*x-scale*float(p.rotation)*y
	var dy: float = float(p.com1[1])-float(p.com0[1])+float(p.norm_delta)*y+scale*float(p.rotation)*x
	return dx*float(axis[0])+dy*float(axis[1])

static func departing_actual_contact(a: Dictionary, ar: Array, b: Dictionary, br: Array) -> Dictionary:
	var error: float = rounding_bound(a,b,local_extent(ar),local_extent(br))
	var axes: Array = []
	for p: Dictionary in [a,b]:
		var angle: float = float(p.angle)
		for axis: Array in [[cos(angle),sin(angle)],[-sin(angle),cos(angle)]]:
			if not axes.has(axis): axes.append(axis)
	var candidates: Array = []
	var closest: Dictionary = {}
	for axis: Array in axes:
		var first_a: Array = projected_interval(a,ar,0.0,axis)
		var first_b: Array = projected_interval(b,br,0.0,axis)
		for order: int in [1,-1]:
			var gap: float = float(first_b[0])-float(first_a[1]) if order==1 else float(first_a[0])-float(first_b[1])
			if not is_finite(gap) or gap+error>=0.0:
				return {"ok":false,"outcome":"NoVerifiedInitialPairOverlap"}
			var value: Dictionary = {"axis":axis,"order":order,"gap":gap}
			candidates.append(value)
			if closest.is_empty() or gap>float(closest.gap): closest = value
	# Use the current minimum-depth direction, not a farther exit direction
	# that could hide increasing shallow penetration on the contact normal.
	for value: Dictionary in candidates:
		if value==closest: continue
		if float(closest.gap)-float(value.gap)<=2.0*error:
			return {"ok":false,"outcome":"UncertainInitialMinimumContactAxis"}
	var axis: Array = closest.axis
	var order: int = int(closest.order)
	var last_a: Array = projected_interval(a,ar,1.0,axis)
	var last_b: Array = projected_interval(b,br,1.0,axis)
	var last_gap: float = float(last_b[0])-float(last_a[1]) if order==1 else float(last_a[0])-float(last_b[1])
	if not is_finite(last_gap) or last_gap-error<=0.0:
		return {"ok":false,"outcome":"PriorPairNotSeparatedOnContactAxis"}
	var minimum: float = INF
	var allowance: float = 0.0
	for first: Array in ar:
		for second: Array in br:
			var middle: float = float(order)*(projected_mid_derivative(b,second,axis)-projected_mid_derivative(a,first,axis))
			var bound: float = (curvature(a,first)+curvature(b,second))*.5+error
			minimum = minf(minimum,middle-bound)
			allowance = maxf(allowance,bound)
	# Every ordered corner-pair difference has nonnegative derivative over the
	# whole path. Their minimum is the ordered support gap, so the actual
	# initial contact can only separate. Clear/new pairs never use this route.
	if not is_finite(minimum) or minimum<0.0:
		return {"ok":false,"outcome":"ExistingPairDepthWouldIncrease","minimum_separating_derivative":minimum}
	return {"ok":true,"outcome":"ExistingActualPairSeparates","axis":axis,"order":order,
		"initial_directed_gap":closest.gap,"initial_depth":-float(closest.gap),
		"endpoint_separation_margin":last_gap-error,"minimum_separating_derivative":minimum,
		"derivative_allowance":allowance,"rounding_allowance":error,"minimum_depth_axis":true,
		"new_contact":false,"subdivisions_added":0}

static func previous_plane_limit(p: Dictionary, rectangles: PackedInt32Array) -> Dictionary:
	var previous_max: float = -INF
	var points: Array = []
	for index: int in range(rectangles.size()/4):
		for local: Array in corners(rectangles,index,p.reference):
			points.append(local)
			previous_max = maxf(previous_max,float(point(p,local,1.0)[1]))
	var maximum: float = -INF
	var error: float = rounding_bound(p,p,local_extent(points))
	var proven: bool = true
	for local: Array in points:
		var first_y: float = float(point(p,local,0.0)[1])
		var last_y: float = float(point(p,local,1.0)[1])
		var theta: float = float(p.angle)+float(p.rotation)*.5
		var scale: float = float(p.norm)+float(p.norm_delta)*.5
		var rx: float = cos(theta)*float(local[0])-sin(theta)*float(local[1])
		var ry: float = sin(theta)*float(local[0])+cos(theta)*float(local[1])
		var derivative: float = float(p.com1[1])-float(p.com0[1])+float(p.norm_delta)*ry+scale*float(p.rotation)*rx
		var k: float = curvature(p,local)
		var bound: float
		if (float(p.rotation)==0.0 and float(p.norm_delta)==0.0 and p.com0[1]==p.com1[1]) \
			or derivative-k*.5-error>=0.0:
			# A constant or rigorously nondecreasing point has its maximum at
			# the exact target itself. No uncertain depth subtraction is needed.
			bound = last_y
		elif derivative+k*.5+error<=0.0:
			bound = first_y+2.0*error
			proven = proven and bound<=previous_max
		else:
			bound = maxf(first_y,last_y)+k*.125+2.0*error
			proven = proven and bound<=previous_max
		maximum = maxf(maximum,bound)
	return {"ok":proven and is_finite(maximum) and is_finite(previous_max) and maximum<=previous_max,
		"previous_max_y":previous_max,"maximum_path_y":maximum,"rounding_allowance":error}
