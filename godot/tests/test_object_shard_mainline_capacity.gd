extends "res://tests/test_object_shard_m4_capacity_recovery.gd"

# Preserve every original saturation/deferred-split/reabsorption assertion,
# adding a genuine ordinary actor to the same native/Rapier owner. Original M4
# capacity-only evidence remains a separately registered execution.
var actor_frame_before: int = -1

func _install_saturated_start() -> bool:
	if not await f.pause(): return false
	var authored: Dictionary = Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),Vector2i(512,512))
	authored.edits = [[0,464,512,48,1],[0,0,3,512,1],[509,0,3,512,1],
		[20,120,8,8,7],[29,120,8,8,7],[28,123,1,1,7]]
	for i: int in range(15):
		authored.edits.append([54+i*28,112+(i%3)*28,8,8,7])
	authored.actors = [Setup.instance("runner",1,Vector2(480,420))]
	authored.next_id = 2
	authored.selected = 1
	if not f.expect(f.bench.apply(authored),"compound capacity construction and ordinary actor admitted together"): return false
	if not await f.until(f.installed,"capacity and actor World installed"): return false
	f.bench.set_camera(2)
	if not f.play() or not await f.until(func(): return f.runtime().owns_terrain(),"structural owner attaches beside live actor"):
		return false
	if not await f.until(func(): return f.body_count()==16,"all sixteen structural rigid slots coexist with ordinary actor members") \
		or not await f.pause(): return false
	actor_frame_before = f.host.physical_actor_session.tick
	f.expect(not f.bench.actor_observation(1).is_empty() and f.host.rapier_bridge._members.size()>0,
		"ordinary actor capacity is distinct from the saturated structural body capacity")
	return f.expect(int(f.runtime().capabilities.get("max_bodies",0))==16 and f.body_count()==16,
		"the integrated M4 native cap remains exactly sixteen")

func _finish() -> void:
	if f != null and f.host != null and f.failures.is_empty():
		var current: Dictionary = f.host._resolve_workbench_presentation_frame(f.host.workbench_display_frame())
		f.expect(current.get("valid",false) and current.get("actor_authority")=="completed_physics",
			"after capacity recovery and scene replacement the ordinary actor still has physical-owner presentation")
		evidence.integrated_actor = {"before_step":actor_frame_before,"after_replacement_step":f.host.physical_actor_session.tick,
			"frame":current.get("physical_frame",{}),"material_publication":f.host.material_publication_status()}
		var target: Dictionary = f.moving_target(7)
		if not target.is_empty():
			var source: Dictionary = f.runtime().visible_observation()
			var old_native: int = int(f.diagnostics().native_instance_id)
			f.expect(not f.runtime().can_preserve_world(),"persistent-style preservation refuses live detached inventory")
			f.expect(int(f.diagnostics().native_instance_id)==old_native and f.runtime().visible_observation()==source,
				"preservation refusal does not mutate the structural native owner")
	if f != null and f.host != null:
		f.validate_display()
		evidence.display_coherence = f.display_witness()
		evidence.inventory_witnesses = f.inventory_witnesses
		await f.close()
	print(JSON.stringify({"schema":"objectshard-mainline-capacity-v1","source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"checks":f.checks,"failures":f.failures,"evidence":evidence,
		"scope":"actual 16-body saturation plus ordinary Actor Compose, deferred islands, acknowledged reabsorption, publication and replacement"}))
	quit(0 if f.failures.is_empty() else 1)
