extends SceneTree

class PanelHost extends Control:
	var apply_calls: int = 0
	func material_name(id: int) -> String: return str(id)
	func tower_apply_profile(_profile: Dictionary) -> void: apply_calls += 1

func _init() -> void: call_deferred("_run")

func _run() -> void:
	var world: Variant=ClassDB.instantiate(&"CyberNativeCellWorld")
	var bridge: Variant=ClassDB.instantiate(&"CyberDemoBridge")
	var recipe: PackedInt32Array=CyberExperimentTower.rectangles()
	var hashes: Array=[]
	for i: int in range(3):
		var p: Dictionary=CyberTransportProfiles.preset(i)
		var resolved: Dictionary=CyberTransportProfiles.resolve(p)
		assert(resolved.ok)
		assert(resolved.packed.size()==39529)
		assert(CyberTransportProfiles.parse(JSON.stringify(p)).hash==resolved.hash)
		assert(bridge.build_tuned_world(world,recipe,resolved.packed))
		assert(world.get_tick_index()==0)
		assert(int(CyberTransportProfiles.effective(p,33,2)["values"][5])==30)
		assert(int(CyberTransportProfiles.effective(p,2,33)["values"][5])==30)
		assert(int(CyberTransportProfiles.effective(p,33,2)["values"][1])==0)
		hashes.append(resolved.hash)
	var original: PackedByteArray=bridge.export_level(world)
	var bad: PackedInt32Array=CyberTransportProfiles.resolve(CyberTransportProfiles.preset(0)).packed
	bad[1]=0
	assert(not bridge.build_tuned_world(world,recipe,bad))
	assert(bridge.export_level(world)==original)
	bad[1]=3
	assert(not bridge.build_tuned_world(world,recipe,bad))
	assert(bridge.export_level(world)==original)
	assert(not CyberTransportProfiles.parse("{}").ok)
	assert(not CyberTransportProfiles.parse("[]").ok)
	assert(not CyberTransportProfiles.parse("x").ok)
	var p: Dictionary=CyberTransportProfiles.preset(0)
	p.materials["2"]={"mixing":12,"pickup":90}
	p.pairs=[{"source":2,"target":14,"direction":"symmetric","values":{"mixing":23}}]
	assert(CyberTransportProfiles.resolve(p).ok)
	assert(CyberTransportProfiles.effective(p,2,14)["values"][0]==23)
	assert(CyberTransportProfiles.effective(p,14,2)["values"][0]==23)
	assert(CyberTransportProfiles.effective(p,3,2)["values"][2]==90)
	p.pairs.append(p.pairs[0].duplicate(true))
	assert(not CyberTransportProfiles.resolve(p).ok)
	for index: int in range(8):
		for n: int in [CyberTransportProfiles.MINIMUM[index],CyberTransportProfiles.MAXIMUM[index]]:
			assert(CyberTransportProfiles.valid_values({CyberTransportProfiles.FIELDS[index]:n}))
		assert(not CyberTransportProfiles.valid_values({CyberTransportProfiles.FIELDS[index]:CyberTransportProfiles.MAXIMUM[index]+1}))
	assert(not CyberTransportProfiles.valid_values({"mixing":0.5}))
	assert(not CyberTransportProfiles.valid_values({"mixing":true}))
	assert(not CyberTransportProfiles.valid_values({"unexpected":1}))
	if not _test_panel_pair_editing():
		push_error("TRANSPORT_PROFILES: pair editor changed or duplicated the wrong directed/symmetric record")
		quit(1)
		return
	print("TRANSPORT_PROFILES: preset/roundtrip/inheritance/pair/minimum/extreme/invalid-preservation passed ",hashes)
	quit()


func _test_panel_pair_editing() -> bool:
	var host := PanelHost.new()
	root.add_child(host)
	var panel := CyberTransportProfilePanel.new()
	host.add_child(panel)
	panel.setup(host)
	var profile: Dictionary = CyberTransportProfiles.preset(0)
	profile.pairs = [{"source":2,"target":14,"direction":"symmetric","values":{"mixing":23}}]
	panel.editor.text = JSON.stringify(profile)
	panel.source.select(panel.source.get_item_index(14))
	panel.target.select(panel.target.get_item_index(2))
	panel.scope.select(3)
	panel.field.select(CyberTransportProfiles.FIELDS.find("mixing"))
	panel.value.value = 42
	panel.edit_value()
	var symmetric_ok: bool = (
		panel.draft.pairs.size() == 1
		and int(panel.draft.pairs[0].source) == 2 and int(panel.draft.pairs[0].target) == 14
		and CyberTransportProfiles.effective(panel.draft,2,14)["values"][0] == 42
		and CyberTransportProfiles.effective(panel.draft,14,2)["values"][0] == 42)
	# Opposite directed pairs are distinct. Editing the inverse must append a
	# second directed record, and subsequently editing the first preserves it.
	profile.pairs[0].direction = "directed"
	panel.editor.text = JSON.stringify(profile)
	panel.scope.select(2)
	panel.value.value = 44
	panel.edit_value()
	var directed_ok: bool = (
		panel.draft.pairs.size() == 2
		and CyberTransportProfiles.effective(panel.draft,2,14)["values"][0] == 23
		and CyberTransportProfiles.effective(panel.draft,14,2)["values"][0] == 44)
	panel.source.select(panel.source.get_item_index(2))
	panel.target.select(panel.target.get_item_index(14))
	panel.value.value = 29
	panel.edit_value()
	directed_ok = (directed_ok and panel.draft.pairs.size() == 2
		and CyberTransportProfiles.effective(panel.draft,2,14)["values"][0] == 29
		and CyberTransportProfiles.effective(panel.draft,14,2)["values"][0] == 44)
	var draft_only: bool = host.apply_calls == 0
	host.free()
	print("TRANSPORT_PAIR_EDITOR ", JSON.stringify({"symmetric":symmetric_ok,"directed":directed_ok,"draft_only":draft_only}))
	return symmetric_ok and directed_ok and draft_only
