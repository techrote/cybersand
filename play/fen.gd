
func play_fen() -> bool:
	ui.set_camera(0); ui._set_view(Vector2(4180,300),Vector2i(480,270)); await wait(40); await shot("a")
	ui._set_view(Vector2(4187,303),Vector2i(480,270)); await wait(30); await shot("b")
	ui.lighting.change("light",0.0); ui._set_view(Vector2(4215,306),Vector2i(480,270)); await wait(40); await shot("dark"); return true
