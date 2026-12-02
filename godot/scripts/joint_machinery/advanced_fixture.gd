extends "res://scripts/joint_machinery/fixture.gd"
## New opt-in apparatuses; same bridge, body constructors and single step.
const EXTRA: Array[String] = ["crank_slider", "scissor_lift", "gear_clutch", "impact_suspension"]
const ALL_KINDS: Array[String] = ["loaded_hinge", "reaction_wheel", "four_bar", "oscillator", "tether", "guided_suspension", "crank_slider", "scissor_lift", "gear_clutch", "impact_suspension"]
var floor_body: StaticBody2D
var transmission_receipt: Dictionary = {}
var peak_contact_count: int = 0

func supported_kinds() -> Array[String]:
	return ALL_KINDS

func _bar(a: Vector2, b: Vector2, width: float, mass_value: float, gravity: float = 0.0) -> RigidBody2D:
	return _body((a + b) * 0.5, Vector2(a.distance_to(b), width), mass_value, gravity, false, (b - a).angle())

func _rail(a: RigidBody2D, b: RigidBody2D, start: Vector2, direction: Vector2, length: float, initial: float, spacing: float = 3.0) -> void:
	for offset: float in [-spacing, spacing]:
		var rail := GrooveJoint2D.new()
		rail.position = start + direction * offset
		rail.rotation = direction.angle() - PI * 0.5
		rail.length = length
		rail.initial_offset = initial
		_add_joint(rail, a, b)

func _floor(y: float) -> void:
	floor_body = StaticBody2D.new()
	floor_body.position = Vector2(0, y + 4.0)
	floor_body.collision_layer = 1
	floor_body.collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(220, 8)
	var col := CollisionShape2D.new()
	col.shape = shape
	floor_body.add_child(col)
	var graphic := Polygon2D.new()
	graphic.color = Color("647b75")
	graphic.polygon = PackedVector2Array([Vector2(-110,-4), Vector2(110,-4), Vector2(110,4), Vector2(-110,4)])
	floor_body.add_child(graphic)
	scene.add_child(floor_body)

func _build_extra(g: float, load: float) -> bool:
	match kind:
		"crank_slider":
			var frame := _body(Vector2.ZERO, Vector2(120, 5), 10.0, 0.0, true)
			var pin_at := Vector2(15, 0).rotated(-0.6)
			var slider_at := Vector2(pin_at.x + sqrt(45.0 * 45.0 - pin_at.y * pin_at.y), 0)
			var crank := _bar(Vector2.ZERO, pin_at, 5.0, 1.0)
			var rod := _bar(pin_at, slider_at, 4.0, 1.0)
			var shoe := _body(slider_at, Vector2(10, 14), 2.0 * load, 0.0)
			_pin(frame, crank, Vector2.ZERO)
			_pin(crank, rod, pin_at)
			_pin(rod, shoe, slider_at)
			_rail(frame, shoe, Vector2(25, 0), Vector2.RIGHT, 40.0, slider_at.x - 25.0)
		"scissor_lift":
			var ll := Vector2(-25, 30)
			var lr := Vector2(25, 30)
			var ul := Vector2(-25, -30)
			var ur := Vector2(25, -30)
			var frame := _body(Vector2(0,30), Vector2(95,6), 8.0, 0.0, true)
			var a := _bar(ll, ur, 4.0, 1.0)
			var b := _bar(lr, ul, 4.0, 1.0)
			var bottom := _body(lr, Vector2(10, 8), 1.0, 0.0)
			var deck := _body(Vector2(0,-30), Vector2(95,6), 1.0 * load, g)
			var top := _body(ur, Vector2(10, 8), 1.0, 0.0)
			_pin(frame, a, ll)
			_pin(a, b, Vector2.ZERO)
			_pin(b, bottom, lr)
			_pin(b, deck, ul)
			_pin(a, top, ur)
			_rail(frame, bottom, Vector2(-10,30), Vector2.RIGHT, 70.0, 35.0)
			_rail(deck, top, Vector2(-10,-30), Vector2.RIGHT, 70.0, 35.0)
		"gear_clutch":
			var housing := _body(Vector2.ZERO, Vector2(86,8), 10.0, 0.0, true)
			var input_shaft := _body(Vector2(-24,0), Vector2(5,30), 1.0, 0.0)
			var output_shaft := _body(Vector2(24,0), Vector2(5,38), 2.0 * load, 0.0)
			_pin(housing, input_shaft, Vector2(-24,0))
			_pin(housing, output_shaft, Vector2(24,0))
		"impact_suspension":
			var chassis := _body(Vector2(0,-45), Vector2(42,14), 5.0 * load, g)
			var shoe := _body(Vector2(0,-15), Vector2(18,12), 1.5, g)
			shoe.collision_layer = 1
			shoe.collision_mask = 1
			shoe.max_contacts_reported = 8
			shoe.contact_monitor = true
			_rail(chassis, shoe, Vector2(0,-37), Vector2.DOWN, 52.0, 22.0)
			_floor(50.0)
		_:
			return false
	return true

func _advance_extra(command: Dictionary) -> Dictionary:
	match kind:
		"crank_slider":
			return Act.rotary(bodies[0], bodies[1], str(command.get("mode", "velocity")), float(command.get("target", 1.0)), 3.0,
				float(command.get("damping", 1800.0)), 1.5, float(command.get("effort", 12000.0)), float(command.get("power", 40000.0)), DT)
		"scissor_lift":
			return Act.rotary(bodies[0], bodies[1], str(command.get("mode", "position")), float(command.get("target", -1.05)), 3.0,
				float(command.get("damping", 8000.0)), 1.0, float(command.get("effort", 16000.0)), float(command.get("power", 60000.0)), DT)
		"gear_clutch":
			var mode: String = str(command.get("mode", "velocity"))
			var drive: Dictionary = Act.rotary(bodies[0], bodies[1], mode, float(command.get("target", 1.0)), 3.0,
				float(command.get("damping", 1800.0)), 1.5, float(command.get("effort", 12000.0)), float(command.get("power", 40000.0)), DT)
			if not bool(drive.get("admitted", false)): return drive
			transmission_receipt = Act.transmission(bodies[0], bodies[1], bodies[2], 2.0, 1800.0,
				12000.0, 40000.0, mode != "free" and bool(command.get("engaged", true)), DT)
			if not bool(transmission_receipt.get("admitted", false)): return transmission_receipt
			return drive
		"impact_suspension":
			return Act.axial(bodies[0], bodies[1], Vector2.ZERO, Vector2.ZERO,
				float(command.get("target", 30.0)), float(command.get("stiffness", 100.0)), float(command.get("damping", 55.0)),
				float(command.get("effort", 6500.0)), float(command.get("power", 400000.0)), false, DT)
	return super._advance_extra(command)

func _refresh_line() -> void:
	if kind == "impact_suspension" and is_instance_valid(line):
		if released: line.clear_points()
		else: line.points = PackedVector2Array([Body.pose(bodies[0]).origin, Body.pose(bodies[1]).origin])
	else:
		super._refresh_line()

func observation() -> Dictionary:
	var o: Dictionary = super.observation()
	if kind == "crank_slider":
		o["output_x"] = Body.pose(bodies[3]).origin.x
		o["guide_y_error"] = absf(Body.pose(bodies[3]).origin.y)
	elif kind == "scissor_lift":
		o["deck_y"] = Body.pose(bodies[4]).origin.y
		o["deck_angle"] = Body.pose(bodies[4]).get_rotation()
	elif kind == "gear_clutch":
		o["input_omega"] = Body.omega(bodies[1]) - Body.omega(bodies[0])
		o["output_omega"] = Body.omega(bodies[2]) - Body.omega(bodies[0])
		o["ratio_error"] = absf(float(o.output_omega) + 2.0 * float(o.input_omega))
		o["transmission"] = {} if released else transmission_receipt.duplicate(true)
	elif kind == "impact_suspension":
		o["chassis_y"] = Body.pose(bodies[0]).origin.y
		o["shoe_y"] = Body.pose(bodies[1]).origin.y
		o["chassis_vy"] = Body.velocity(bodies[0]).y
		o["shoe_vy"] = Body.velocity(bodies[1]).y
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(bodies[1].get_rid())
		o["shoe_contacts"] = direct.get_contact_count() if direct != null else 0
		peak_contact_count = maxi(peak_contact_count, int(o.shoe_contacts))
		o["peak_shoe_contacts"] = peak_contact_count
	return o
