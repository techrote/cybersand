
func play_brk2() -> bool:
	await until(func() -> bool: return ui.breakable.awake,"breakable editor",30000); var digest: String = JSON.stringify(ui.applied,"",true).sha256_text(); await shot("editor")
	if not await click("Test"): return false
	await wait(30); await until(func() -> bool: return not ui.test_play.running(),"returns",100000)
	var r: Dictionary = ui.test_play.last_result; print("HAND result ok ",r.get("ok")," lit ",r.get("lit")," renderer ",r.get("renderer")," exit ",r.get("exit")); await wait(10); await shot("back")
	say(JSON.stringify(ui.applied,"",true).sha256_text()==digest and ui.breakable.awake and host.paused,"the editor's start is unchanged, still breakable and paused")
	return say(r.get("ok",false) == (OS.get_environment("OTHER_") != "1"),"the result counts only for the same map")
func guest_brk2() -> bool:
	await until(func() -> bool: return is_instance_valid(ui) and ui.breakable.awake,"the copy becomes breakable",15000); await wait(30)
	note("HAND guest lit %s relief %s" % [ui.lighting.values.on,ui.lighting.values.relief])
	if host.paused: await key(KEY_P)
	var at: Vector2 = host.camera_origin+Vector2(host.current_view_size)*0.5
	for r: int in 5: click_at(cell(at+Vector2(-40+r*20,40))); await wait(12)
	await wait(90); note("HAND loose %d" % host.workbench_mechanics.material._frame.get("shards",[]).size())
	await click("Again"); await wait(30); await until(func() -> bool: return fresh() and ui.breakable.awake,"Again in the copy",20000); await wait(30)
	say(ui.test_play.child and ui.lighting.values.on and "Test play" in root.title,"still a lit test copy after Again: lit %s, title %s" % [ui.lighting.values.on,root.title]); await shot("again")
	if OS.get_environment("OTHER_") == "1":
		if not host.paused: await key(KEY_P); await wait(20)
		note("HAND other map %s %s" % [ui.actions.invoke("map.smartlab"),ui.message]); await wait(60); await until(func() -> bool: return fresh() and host.pending_microscenario_apply.is_empty(),"other map",20000); await wait(40)
	return await click("Return")
