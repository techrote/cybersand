extends "res://tests/test_workbench_collapse_theatre.gd"
## Towers: the plan is checked, the tower stands, it can be climbed, painted, saved, wrecked and had again.
const Plan = preload("res://scripts/workbench_tower_plan.gd")
var towers: Control

func take(main: Control) -> void:
	adopt(main)
	towers = ui.towers
	show_ = towers

func up() -> bool:
	return await until(func() -> bool: return is_instance_valid(current_scene) and current_scene.get("shared_workbench") != null and current_scene.shared_workbench.towers.standing() \
		and not current_scene.shared_workbench.busy() and current_scene.paused and (not current_scene.shared_workbench.towers.staffed() or current_scene.physical_actor_session != null),"the tower opens")

func live() -> bool:
	if not check(towers.go_live(),"it goes live / "+str(ui.message)): return false
	if not await until(func() -> bool: return towers.phase >= Theatre.Phase.READY or towers.phase == Theatre.Phase.OFF,"Structures takes it"): return false
	ctl = host.workbench_mechanics
	return check(towers.phase == Theatre.Phase.READY and ctl.active(),"live and paused / "+str(ui.message)+" / "+str(ctl.fault if ctl != null else ""))
