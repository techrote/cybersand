extends "res://tests/test_workbench_session_lifetime.gd"

func exercise() -> bool:
	var start := Time.get_ticks_msec()
	if not check(ui.wideworld.create(true,true,true),"build Meridian / "+ui.message): return false
	if not await until(func()->bool: return paused_publication() and ui.fieldwork.visible and ui.simulation_scope.basin,"ready on the same World"): return false
	var field: Control = ui.fieldwork
	var generation: int = host.last_uploaded_world_generation
	if not check(field.rows.size()==8 and ui.applied.actors.size()==3,"three vehicles · eight surveys"): return false
	evidence.append({"open_ms":Time.get_ticks_msec()-start,"generation":generation,"actors":ui.applied.actors.size()})
	var studio: Control = ui.workspace_layout.studio
	var tools_open := studio.visible
	studio.show_tools(true)
	for i: int in 8:
		if not check(ui.wideworld.visit(i),"visit stop %d" % i): return false
		for wait: int in 5: await process_frame
		check(studio.is_visible_in_tree() and studio.left.is_visible_in_tree() and studio.right.is_visible_in_tree(),
			"Studio tools surround the district")
		for hint: Label in [ui.wideworld.info,field.status]:
			check(hint.is_visible_in_tree() and not hint.text.is_empty() and not hint.clip_text \
				and root.get_visible_rect().encloses(hint.get_global_rect()) \
				and hint.get_visible_line_count() >= hint.get_line_count(),"Studio shows the full instruction / "+hint.text)
		await capture("coast-"+str(i))
	studio.show_tools(tools_open)
	for i: int in field.rows.size():
		if not check(field.choose(i),"Locate "+field.rows[i].label): return false
		for wait: int in 4: await process_frame
		if not check(field.begin(true),"Run / "+ui.message): return false
		if not await until(func()->bool: return field._phase.is_empty(),field.rows[i].label): return false
		print("FIELD ",i," ",field.status.text," ",field.results.get(i,{}))
		if not check(field.results.has(i),"Count / "+field.status.text): return false
		var result: Dictionary = field.results[i]
		check(result.passed and result.steps>=180 and result.gate_changed>0 and result.to.generation==generation,field.rows[i].label+" / "+field.status.text)
		evidence.append(result)
		for wait: int in 5: await process_frame
		await capture("field-"+str(i))
	return true
