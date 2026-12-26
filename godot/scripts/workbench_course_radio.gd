extends HBoxContainer
## Compact itinerary for author-defined courses. Travelling to a task changes
## the view and pilot only. The player still drives or edits the live World.
var course: Control
var wb: Control
var go: Button
var line: Label
var badge: Label
var muted := false

func mount(owner_course: Control) -> void:
	course = owner_course
	wb = course.wb
	name = "CourseRadio"
	hide()
	wb.add_child(self)
	wb.actions.register_action("course.radio","Course · Radio on / off","Show authored clues and locate the next job.",toggle)

func toggle() -> bool:
	muted = not muted if course._overlay else false
	if not course._overlay: course.toggle()
	refresh()
	return true

func _build() -> void:
	badge = Label.new()
	add_child(badge)
	badge.add_theme_color_override("font_color",Color("ffd164"))
	line = Label.new()
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.clip_text = true
	add_child(line)
	wb._button(self,"Helm",func() -> void: wb.helm.toggle()).tooltip_text = "Pilot controls · Toggle hold, Release all, PAINT eraser and drive trace"
	go = wb._button(self,"Locate",focus_job)
	go.add_theme_color_override("font_color",Color("88ffda"))
	wb._button(self,"×",toggle).tooltip_text = "Hide radio · Ctrl+K → Radio to bring it back"

func refresh() -> void:
	visible = course._overlay and not muted and course._rows.any(func(r: Dictionary) -> bool:
		return r.has("reply") or r.has("brief") or r.has("powered") or r.action=="survey")
	if not visible: return
	if not is_instance_valid(go): _build()
	var index: int = course.progress
	var count: int = course._rows.size()
	badge.text = "  ●  %02d/%02d  " % [mini(index+1,count),count]
	if index==count:
		badge.text = "  ✓  %02d/%02d  " % [count,count]
		line.text = course._rows.back().get("reply","All jobs complete. See stage times in Results.")
		go.text = "Results"
		go.tooltip_text = "Show or hide stage times"
	else:
		var stage: Dictionary = course._rows[index]
		line.text = stage.get("brief",_hint(stage))
		if stage.get("powered",false) and wb.host.workbench_toggle_hold:
			for key: String in ["W","A","S","D"]:
				line.text = line.text.replace("hold "+key+" ","tap "+key+" ")
		go.text = "Inspect  ›" if stage.action=="survey" else ("Take #%d  ›" % stage.actor if stage.actor else "Locate  ›")
		go.tooltip_text = "Pause, then frame this job. Vehicle locations stay unchanged."
	line.tooltip_text = line.text
	badge.tooltip_text = course._rows[index-1].get("reply","") if index>0 else ""

func _hint(stage: Dictionary) -> String:
	if stage.action=="survey": return "Measure "+str(stage.survey)+" in Play."
	return "Cross under power · coasting won't count." if stage.get("powered",false) else stage.label

func focus_job() -> bool:
	if course.progress>=course._rows.size(): return course.show_progress()
	if not wb.host.paused or wb.busy() or not wb.fieldwork._phase.is_empty():
		return wb.refuse("Pause and finish the current job before travelling.")
	var draft: String = wb.course_draft_block_reason()
	if not draft.is_empty(): return wb.refuse(draft)
	var why: String = wb.camera_navigation.unavailable()
	if not why.is_empty(): return wb.refuse(why)
	var row: Dictionary = course._rows[course.progress]
	if row.action=="survey":
		var index: int = wb.fieldwork.rows.find_custom(func(r: Dictionary) -> bool: return r.label==row.survey)
		if index<0: return wb.refuse("Reopen this start to find the survey.")
		if not wb.fieldwork.show_strip(false) or not wb.fieldwork.choose(index,true): return false
		wb.message = "Use Watch after your edit. A trial copy cannot stamp this step." if wb.fieldwork.rows[index].gate.is_empty() else "Run this survey here to earn the stamp."
		return true
	if row.actor and wb.pilot_id()!=row.actor and not wb.pilot_instance(row.actor): return false
	var pos: Variant = wb.goal.accepted_root(wb.pilot_id())
	var zone: Rect2 = course._region()
	if pos is Vector2: zone = zone.expand(pos)
	wb.fieldwork.dismiss()
	if row.actor and wb.districts.frame_driver(): return true
	wb.camera_navigation.remember_view()
	wb.set_camera(0)
	var width := maxi(690,ceili(maxf(zone.size.x+260,(zone.size.y+160)*2)))
	wb.wideworld.sync_position(int(zone.get_center().x))
	wb.districts.sync_position(int(zone.get_center().x))
	wb._set_view(zone.get_center()-Vector2(width*0.5,width*0.25+36),Vector2i(width,width/2))
	return true
