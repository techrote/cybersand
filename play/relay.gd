
func play_relay() -> bool:
	await key(KEY_P); await wait(70); press(KEY_D,true)
	await until(func() -> bool: return ui.body_state(2).position.x >= 258,"on the deck",15000); press(KEY_H,true); press(KEY_D,false); await wait(8); press(KEY_H,false)
	if not await until(func() -> bool: return ui.route.progress >= 2,"handoff",8000): await shot("stuck"); return false
	await wait(10); var a: Vector2 = ui.body_state(2).position; say(ui.pilot_id()==1,"the ferry has the helm"); press(KEY_W,true)
	await until(func() -> bool: return host.paused or ui.route.progress >= 3,"far bank",20000); press(KEY_W,false); await wait(20); await shot("across")
	print("HAND Scout ",a.round()," to ",ui.body_state(2).position.round()," ferry ",ui.body_state(1).position.round()," ",ui.route.status()); return say(ui.route.progress == 3,"Scout carried across")
