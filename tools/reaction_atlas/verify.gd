extends "C:/Users/_/CyberSand-Assessments/ReactionAtlas22/Data/open.gd"
# Opens a save exactly as the launcher does, plays it, and stores native captures.
func run() -> void:
	await super.run()
	if panel == null: return
	var out := OS.get_environment("REACTION_ATLAS_OUT")
	for i: int in 30: await process_frame
	await shot(out+"-open.png")
	if guide.surveys:
		wb.fieldwork.choose(0,false)
		print("REACTION ATLAS GATE ",wb.fieldwork.begin(true)," ",wb.message)
	else: wb.toggle_pause()
	var until := Time.get_ticks_msec()+25000
	while Time.get_ticks_msec() < until and int(host.latest_snapshot.tick_index) < 170: await process_frame
	for i: int in 90: await process_frame
	await shot(out+"-run.png")
	print("REACTION ATLAS TICK ",host.latest_snapshot.tick_index," status ",wb.fieldwork.status.text if guide.surveys else wb.message)
	quit(0)
func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
