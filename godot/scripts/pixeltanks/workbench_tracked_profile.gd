extends RefCounted

# Namespaced because "scout" already identifies a different Workbench actor.
const ID := "pixeltank_scout"
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const TrackedEquipment = preload("res://scripts/pixeltanks/workbench_tracked_equipment.gd")


static func ids() -> Array[String]:
	var result: Array[String] = [ID]
	for vehicle: String in Definitions.workshop_ids():
		result.append("pixeltank_" + vehicle + "_virtual")
	return result


static func has_model(model: String) -> bool:
	if model == ID: return true
	return model.begins_with("pixeltank_") and model.ends_with("_virtual") \
		and model.trim_prefix("pixeltank_").trim_suffix("_virtual") in Definitions.workshop_ids()


static func definition(model: String = ID) -> Dictionary:
	if model == ID: return _sampled_scout()
	if not has_model(model): return {}
	var spec := Definitions.entry(model.trim_prefix("pixeltank_").trim_suffix("_virtual"), "raycast_virtual")
	var size: Vector2 = spec.chassis_size
	var bounds := Rect2(-size * 0.5, size)
	var parts: Array[Dictionary] = []
	var joints: Array[Dictionary] = []
	for index: int in int(spec.section_count):
		var offset := Vector2.LEFT * index * (size.x + float(spec.section_gap))
		# The finite stock is already fitted on the lead chassis by Vehicle.
		var stock := float(spec.get("initial_ballast_mass", 0.0)) if index == 0 else 0.0
		parts.append({"id":"chassis" if index == 0 else "rear_chassis",
			"offset":offset, "size":size, "mass":float(spec.chassis_mass) + stock,
			"shape":"rectangle", "native_mask":"circumscribed_rectangle", "color":spec.tint})
		bounds = bounds.merge(Rect2(offset - size * 0.5, size))
		if index == 1:
			# Passive hinge already constructed by ArticulatedVehicle. Never
			# request another powered joint from the actor rig.
			var limit := float(spec.articulation_limit)
			joints.append({"id":"articulation", "type":"rotary", "a":0, "b":1,
				"anchor":offset * 0.5, "limits":Vector2(-limit, limit), "softness":0.002})
	var result := {"id":model, "name":str(spec.name).capitalize() + " · virtual tracks",
		"description":str(spec.description), "controls":"A/D drive · S brake · H latch · Q/E ride · Shift brace · Space pump · U unweight · T assist. I/K, J/L, O/Y tool · M/N load/dump · G feet · V/B tether/anchor · X/Z reel.",
		"limitations":["The hull has bevelled corners and a conservative rectangular cell mask.",
			"Suspension rollers are contact samples, not independent bodies."],
		"equipment_preparation":"none", "bounds":bounds,
		"profile":{"movement":"virtual tracks", "gravity":spec.gravity}, "vehicle":spec,
		"parts":parts, "joints":joints, "mounts":[]}
	TrackedEquipment.append_definition(result)
	if spec.has("hydromechanics"):
		result["hydromechanics"] = spec.hydromechanics.duplicate()
		result["propulsor_mount"] = Vector2(spec.water_propulsor.local_x, spec.water_propulsor.local_y)
	return result


static func _sampled_scout() -> Dictionary:
	var spec := Definitions.entry("scout", "sampled")
	var size: Vector2 = spec.chassis_size
	return {"id":ID, "name":"Scout crawler", "description":"Light crawler with four sampled suspension stations.",
		"controls":"A/D drive · hold S to brake. Place above a hard surface.",
		"limitations":["One solid chassis. Sampled rollers are not collision bodies.",
			"Hard contacts only. No granular bearing, equipment or amphibious drive."],
		"equipment_preparation":"none", "bounds":Rect2(-size * 0.5, size),
		"profile":{"movement":"sampled tracks", "gravity":spec.gravity}, "vehicle":spec,
		"parts":[{"id":"chassis", "offset":Vector2.ZERO, "size":size, "mass":spec.chassis_mass,
			"shape":"rectangle", "color":spec.tint}], "joints":[], "mounts":[]}
