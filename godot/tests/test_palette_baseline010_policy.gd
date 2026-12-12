extends SceneTree

# The explicitly selected development evaluator has one additional bounded
# material-domain arm. The inherited measured/default fixture is unchanged.
const Domain = preload("res://scripts/palette_material_domain_variant.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
var checks := 0
var failures: Array[String] = []

func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)

func _initialize() -> void:
	call_deferred("run")

func plane(ids: Array, channels: int) -> Image:
	var data := PackedByteArray()
	for id: int in ids:
		data.append(id)
		if channels == 2: data.append(255-id)
	return Image.create_from_data(ids.size(),1,false,Image.FORMAT_R8 if channels == 1 else Image.FORMAT_RG8,data)

func run() -> void:
	check(Domain.selection_policy("baseline010") == "baseline010","named evaluator policy is explicit")
	check(Domain.selection_policy("") == "measured","retained empty-environment default is unchanged")
	check(Domain.selection_policy("0") == "off" and Domain.selection_policy("1") == "all","existing complete and all-mask alternatives remain explicit")
	for unknown: String in ["true","Baseline010","baseline010 ","baseline011"]:
		check(Domain.selection_policy(unknown) == "off","unknown selection refuses: " + unknown)
	for absent: int in range(-1,34):
		check(Domain.policy_allows("baseline010",absent) == (absent in [31,30,7]),"closed named mask population %d" % absent)
		check(Domain.policy_allows("measured",absent) == (absent in [31,7]),"unchanged default mask population %d" % absent)
	check(ClassDB.class_exists("CyberNativeCellWorld"),"genuine native domain classifier is available")
	for channels: int in [1,2]:
		test_pair(channels)
	print("PALETTE_BASELINE010_POLICY_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"policy":"baseline010","allowed_masks":[31,30,7],"source_sha256":Palette.code.sha256_text(),
		"scope":"exact native-classified current/previous resource custody; rendered pixels and operation deadlines remain separate"}))
	quit(0 if failures.is_empty() else 1)

func test_pair(channels: int) -> void:
	var legacy := plane([0,33,3,58],channels)
	var building := plane([81,0,3,58],channels)
	var botanical := plane([161,167,0,58],channels)
	var exotic := plane([132,0,3,58],channels)
	var proof := Certificate.new()
	var current := proof.create_texture(legacy)
	var previous := proof.create_texture(legacy)
	var material := ShaderMaterial.new()
	material.shader = Selector.palette_for_driver(Palette,"opengl3_angle")
	material.set_shader_parameter("current_world_texture",current)
	material.set_shader_parameter("previous_world_texture",previous)
	material.set_shader_parameter("world_size_px",Vector2(4,1))
	var drawable := TextureRect.new()
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawable.texture = current
	drawable.material = material
	check(proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010") \
		and proof.status().absent_families == 31,"explicit candidate begins at exact31 R%d" % channels)
	check(proof.publish(previous,building) and not proof.status().active,"previous-only building revokes31 synchronously")
	check(proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010") \
		and proof.status().absent_families == 30 \
		and Selector.material_domain_identity(material.shader).get("absent_families") == 30,"both complete planes admit exact previous-only30")
	check(proof.publish(current,building) and proof.publish(previous,legacy) \
		and proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010") \
		and proof.status().absent_families == 30,"current-only building admits exact30")
	check(not proof.bind(material,drawable,current,previous,"opengl3_angle","measured") \
		and Selector.material_domain_identity(material.shader).is_empty(),"retained measured policy still refuses30")
	check(proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010"),"explicit candidate can reacquire exact30")
	check(proof.publish(previous,exotic) and not proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010") \
		and Selector.material_domain_identity(material.shader).is_empty(),"previous-only unselected family restores complete program")
	check(proof.publish(current,botanical) and proof.publish(previous,legacy) \
		and proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010") \
		and proof.status().absent_families == 7,"existing botanical7 remains admitted")
	check(proof.publish(previous,building) and not proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010") \
		and Selector.material_domain_identity(material.shader).is_empty(),"mixed6 still refuses under named evaluator")
	check(proof.publish(current,building) and proof.publish(previous,legacy),"restore exact30 input for explicit reversals")
	for policy: String in ["off","unknown"]:
		check(not proof.bind(material,drawable,current,previous,"opengl3_angle",policy) \
			and Selector.material_domain_identity(material.shader).is_empty(),"explicit complete or unknown policy cannot specialize30")
	check(not proof.bind(material,drawable,current,previous,"opengl3","baseline010"),"native OpenGL retains its existing complete renderer")
	var foreign := Shader.new()
	foreign.code = Palette.code + "\n// unreviewed source\n"
	material.shader = foreign
	check(not proof.bind(material,drawable,current,previous,"opengl3_angle","baseline010") \
		and Selector.material_domain_identity(material.shader).is_empty(),"named policy cannot authorize edited palette source")
	proof.retire()
	drawable.free()
