class_name CyberPixelTanksExperiments
extends RefCounted

# Input schedules for the actual runtime. The host creates the prescribed
# native World/vehicle and calls input_for once per semantic tick.
const VERSION: int = 1
const IDS: Array[String] = ["drop","stairs","slope","granular","ruts","pump","unweight",
	"anchor","winch","ballast","payload","excavation","compound","bulldoze","crane_load","physical_tracks"]
const LABELS: Array[String] = ["Suspension Drop","Stair Climb","Slope Ascent","Granular Traverse",
	"Repeated Rut Formation","Pump Loading","Unweight Recovery","Anchored Full Torque",
	"Winch Recovery","Dynamic Ballast","Payload Release","Excavation",
	"Compound Mechanical Excitation","Bulldozing","Crane Load","Articulated Track Stress"]
const VEHICLES: Array[String] = ["scout","scout","scout","scout","mammoth","mammoth",
	"mammoth","mammoth","atlas","proteus","mammoth","excavator","excavator","terraformer","atlas","proteus"]
const ENVIRONMENTS: Array[String] = ["suspension","suspension","traction","granular","granular",
	"granular","granular","constraints","constraints","suspension","suspension",
	"excavation","excavation","granular","articulation","suspension"]
const DURATIONS: Array[int] = [360,900,900,900,1440,900,900,900,900,900,900,1200,1800,900,1080,1200]
const DESCRIPTIONS: Array[String] = [
	"Settle from the authored clearance and measure compression, rebound and support.",
	"Drive into ascending native steps and compare suspension architectures.",
	"Drive onto the ramp and inspect contact-relative speed, slip and progress.",
	"Cross the native Sand bed and observe support and persistent material displacement.",
	"Run three forward/reverse passes with the heavy crawler over loose terrain.",
	"Increase effective loading on loose terrain, then release it without changing inertial mass.",
	"Ballast the heavy crawler, engage loose terrain, then reduce effective loading.",
	"Attach to a raised native column, drive away to tension the cable, then apply a torque burst and increased loading.",
	"Reel toward a raised native column under normal and reduced effective loading.",
	"Change actual ballast, sweep fore/aft trim and briefly increase effective loading.",
	"Accelerate a ballasted crawler and release an independent physical weight in motion.",
	"Approach the bank, deploy supports, collect at the bucket mouth, lift and release.",
	"Combine drive, loading, ballast, trim, suspension, equipment and payload transitions.",
	"Lower the blade toward the loose bed, drive through it, then raise it and reverse.",
	"Settle supports, lower the hook to an authored independent load, lift it with powered joints, then release.",
	"Exercise the articulated belt with drive reversals, torque bursts and changing effective loading."
]


static func labels() -> Array[String]:
	return LABELS.duplicate()


static func preset(id: String, architecture: String = "sampled") -> Dictionary:
	var index: int = IDS.find(id)
	if index < 0 or architecture not in ["sampled","suspended_wheels","linked_tracks"]:
		return {}
	return {"schema":VERSION,"id":id,"label":LABELS[index],"description":DESCRIPTIONS[index],
		"duration_ticks":DURATIONS[index],"dt":1.0/60.0,
		"settings":{"vehicle":VEHICLES[index],"architecture":"linked_tracks" if id=="physical_tracks" else architecture,
			"environment":ENVIRONMENTS[index],"extent":Vector2i(1024,512),"workers":1},
		"measurements":["position","velocity","vehicle.contact_count","vehicle.slip_ratio",
			"equipment.actuators","equipment.tether","equipment.bucket_cells",
			"material","step_ms","native_ms","physics_ms"],
		"initialization":"fresh prescribed native world and vehicle; selected architecture retained",
		"evidence":"repeatable workload; completion alone is not a physical pass",
		"fidelity":"laboratory: explicit track links and joints; inspect body/joint cost" if architecture=="linked_tracks" or id=="physical_tracks" else "production or physical-wheel comparison"}


static func duration(id: String) -> int:
	var index: int = IDS.find(id)
	return DURATIONS[index] if index >= 0 else 0


static func input_for(id: String, tick: int, observation: Dictionary = {}) -> Dictionary:
	if tick < 0 or tick >= duration(id):
		return {}
	var t: int = tick
	var input: Dictionary = {}
	match id:
		"drop":
			return {}
		"stairs","slope","granular":
			return {"drive":1.0 if t>=120 else 0.0,"brake":t>=840}
		"ruts":
			if t < 120: return {}
			var phase: int = (t-120)%440
			return {"drive":0.8 if phase<220 else -0.8}
		"pump":
			return {"drive":0.65 if t>=120 and t<800 else 0.0,"pump":t>=300 and t<600,
				"brake":t>=800}
		"unweight":
			return {"ballast":t==60,"drive":0.7 if t>=120 and t<780 else 0.0,
				"unweight":t>=360 and t<660,"brake":t>=780}
		"anchor":
			input = {"anchor":t==120,"drive":-1.0 if t>=150 and t<720 else 0.0,
				"kick":t==300,"pump":t>=420 and t<600,"brake":t>=720}
		"winch":
			input = {"winch":t==120,"reel":1.0 if t>=150 and t<780 else 0.0,
				"unweight":t>=420 and t<660,"brace":t>=150}
		"ballast":
			return {"ballast":t in [120,300,480],"trim":sin((t-120)*0.012) if t>=120 and t<780 else 0.0,
				"pump":t>=600 and t<720,"brace":t>=780}
		"payload":
			return {"ballast":t==60,"drive":0.7 if t>=120 and t<720 else 0.0,
				"drop_weight":t==420,"brake":t>=720}
		"excavation":
			var axes := Vector3.ZERO
			if t>=240 and t<420: axes = Vector3(0.08,-0.05,0.15)
			elif t>=420 and t<720: axes = Vector3(-0.20,0.15,-0.15)
			return {"drive":0.5 if t>=120 and t<240 else 0.0,"brake":t>=240,
				"outriggers":t==240,"equipment_axis":axes,
				"tool":t>=240 and t<420,"dump":t>=800 and t<1100}
		"compound":
			if t < 120: return {}
			var active: int = t-120
			return {"drive":0.55*sin(active*0.008),"pump":active%240<60,
				"unweight":active%240>=180,"brace":active%180<60,
				"ballast":active in [60,660],"trim":0.7*sin(active*0.01),
				"ride":0.5*sin(active*0.02),"kick":active%240==120,
				"drop_weight":active==960,"outriggers":active in [300,600],
				"equipment_axis":Vector3(0.12*sin(active*0.008),-0.1*sin(active*0.009),0.15*sin(active*0.012)),
				"tool":active%600>=120 and active%600<300,
				"dump":active%600>=420}
		"crane_load":
			var axes := Vector3.ZERO
			if t>=120 and t<180: axes = Vector3(0.08,0.0,0.0)
			elif t>=360 and t<480: axes = Vector3(-0.25,0.08,-0.05)
			elif t>=780 and t<900: axes = Vector3(0.20,-0.08,0.05)
			return {"brake":true,"brace":true,"outriggers":t==0,"tool":t==300,
				"equipment_axis":axes,"dump":t==720}
		"physical_tracks":
			return {"drive":0.75 if t>=120 and t<600 else (-0.65 if t>=660 and t<1080 else 0.0),
				"brake":(t>=600 and t<660) or t>=1080,"kick":t in [300,780],
				"pump":t>=360 and t<480,"unweight":t>=840 and t<960}
		"bulldoze":
			return {"drive":0.75 if t>=120 and t<720 else (-0.5 if t>=780 else 0.0),
				"equipment_axis":Vector3(0.03,0.0,0.0) if t>=120 and t<240 else
					(Vector3(-0.25,0.0,0.0) if t>=720 and t<780 else Vector3.ZERO),
				"tool":t>=120 and t<720,"brake":t>=720 and t<780}
	if id in ["anchor","winch"]:
		# Constraint Laboratory: column at x=190, top y=314. Aim above the
		# floor toward its upper face using measured chassis position.
		var position: Variant = observation.get("position",Vector2(84.0,328.0))
		if not position is Vector2 or not position.is_finite():
			position = Vector2(84.0,328.0)
		input["aim"] = (Vector2(194.0,318.0)-Vector2(position)).normalized()
	return input


static func prepare(runtime: Node, id: String) -> bool:
	# Authoring boundary: only a fresh paused runtime may receive fixtures.
	# Physical motion, hooking and lifting subsequently use normal controls.
	if runtime == null or not runtime.has_method("active") or not runtime.active():
		return false
	if runtime.tick != 0 or not runtime.paused or preset(id).is_empty():
		return false
	if id != "crane_load":
		return true
	if not runtime.has_method("spawn_object") or str(runtime.equipment.refresh_observation().kind)!="crane":
		return false
	if runtime.objects == null or not runtime.objects.bodies().is_empty():
		return false
	var index: int = int(runtime.equipment._bucket_index)
	var bodies: Array[RigidBody2D] = runtime.equipment.bodies()
	if index<0 or index>=bodies.size():
		return false
	var pose: Transform2D = PhysicsServer2D.body_get_state(bodies[index].get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	# Existing heavy_crate: mass6, rectangle14x10. Its top is seven cells
	# below the hook, inside the bounded fourteen-cell pickup query.
	return runtime.spawn_object("heavy_crate",pose.origin+Vector2(0.0,12.0))
