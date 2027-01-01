extends RefCounted

# A browser selects the same editable recipes as Maps. These illustrations
# share the Playbook's palette and never instantiate or cache a native World.
const Art = preload("res://scripts/workbench_playbook_art.gd")
const INK := Color("0a1622")
const PAPER := Color("edf7ff")
const DIM := Color("abc6d9")
const MINT := Color("75e5c4")
const GOLD := Color("ffd08a")
const HELP := {
	"cableworks":"Aim at a gantry. Hold Space to cast, A/D to swing and X/Z to change rope length. C lets go.",
	"flooded-foundry":"Cast with Space. Swing between the hoists and drop a casting through the sluice. C releases the rope.",
	"hanging-city":"Swing through the workshops with A/D and Space. Try cutting a strap, then inspect the wreckage.",
	"deckwalker":"Run with A/D, jump with Space. Aim with the mouse, press M to use your tool and comma to change it.",
	"industry":"Jump onto the line with Space. Try the selector with I and aim the active tool with M.",
	"equipment-lab":"Open Equipment to tune your rack. Aim with the mouse, use M to try a head and comma to switch.",
	"pressure":"Run with A/D. Explore the mill and docks, try your tools with M or pilot an enrolled scout.",
}


static func style(fill: Color, stroke: Color, pad: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = stroke
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(pad)
	return box


static func skin(button: Button, primary := false) -> void:
	button.custom_minimum_size.y = 42
	button.add_theme_stylebox_override("normal",style(MINT if primary else Color("142a3b"),MINT if primary else Color("305065"),10))
	button.add_theme_stylebox_override("hover",style(Color("a0ffdf") if primary else Color("20455b"),MINT,10))
	button.add_theme_stylebox_override("pressed",style(Color("234963"),MINT,10))
	button.add_theme_color_override("font_color",INK if primary else PAPER)
	button.add_theme_color_override("font_hover_color",INK if primary else PAPER)
	button.add_theme_color_override("font_pressed_color",PAPER)
	button.add_theme_color_override("font_focus_color",INK if primary else PAPER)


static func note(parent: Control, text: String, size: int, tint: Color, wrap := false) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_color_override("font_color",tint)
	if wrap: item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item


static func section(parent: Control) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",style(Color("0e1e2c"),Color("244053"),18))
	parent.add_child(card)
	return card


static func row(parent: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",10)
	flow.add_theme_constant_override("v_separation",8)
	parent.add_child(flow)
	return flow


static func header(parent: Control, profile: String, status: String) -> void:
	var top := row(parent)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(42,42)
	top.add_child(mark)
	mark.draw.connect(func() -> void:
		for y: int in 5:
			for x: int in 5:
				if y == 0 and x in [1,3,4] or y == 1 and x in [0,4] or y == 2 and x == 3: continue
				mark.draw_rect(Rect2(8*x,8*y+2,7,7),GOLD if x+y<4 else MINT))
	note(top,"CYBERSAND",30,PAPER)
	var mode := note(top,"WEB     /     "+profile.to_upper()+"     /     "+status,15,MINT)
	mode.size_flags_vertical = Control.SIZE_SHRINK_CENTER


static func picker(menu: Control, column: Control, maps: Array) -> void:
	var split := BoxContainer.new()
	section(column).add_child(split)
	split.add_theme_constant_override("separation",22)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation",12)
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(details)
	note(details,"EDITABLE START",14,MINT)
	var choice := OptionButton.new()
	choice.name = "BrowserMap"
	choice.fit_to_longest_item = false
	choice.add_theme_font_size_override("font_size",21)
	skin(choice)
	for map: Array in maps:
		choice.add_item(map[1])
		choice.set_item_metadata(choice.item_count-1,map[0])
		choice.set_item_tooltip(choice.item_count-1,map[2])
	details.add_child(choice)
	menu._map_choice = choice
	var description := note(details,"",16,PAPER,true)
	description.custom_minimum_size.y = 66
	var actions := row(details)
	var open := Button.new()
	open.text = "Open map"
	open.custom_minimum_size.x = 152
	skin(open,true)
	open.pressed.connect(func() -> void: menu.launch("map:"+str(choice.get_selected_metadata())))
	open.set_meta("cybersand_feature_destination","shared_workbench")
	menu._launch_buttons.append(open)
	actions.add_child(open)
	menu._button(actions,"New Workbench","shared_workbench")
	var poster := Control.new()
	poster.name = "MapIllustration"
	poster.clip_contents = true
	poster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poster.size_flags_stretch_ratio = 1.4
	split.add_child(poster)
	poster.draw.connect(func() -> void: Art.draw(poster,str(choice.get_selected_metadata())))
	var refresh := func(index: int) -> void:
		description.text = str(HELP.get(maps[index][0],maps[index][2]))
		poster.queue_redraw()
	choice.item_selected.connect(refresh)
	refresh.call(0)
	var reflow := func() -> void:
		split.vertical = split.size.x < 790
		poster.custom_minimum_size.y = clampf((split.size.x if split.vertical else (split.size.x-22)*1.4/2.4)/Art.SIZE.aspect(),120,290)
	split.resized.connect(reflow)
	reflow.call()
