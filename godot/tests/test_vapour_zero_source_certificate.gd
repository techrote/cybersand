extends SceneTree

const Proof = preload("res://scripts/vapour_source_certificate.gd")
const Main = preload("res://scripts/main.gd")
const SIZE := Vector2i(8, 4)

class ScriptedPlane extends Image:
	pass

var assertions := 0
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error(message)


func _plane(id: int = 74, format: Image.Format = Image.FORMAT_RG8) -> Image:
	var result := Image.create_empty(SIZE.x, SIZE.y, false, format)
	result.fill(Color(float(id)/255.0,4.0/255.0,0,1))
	return result


func _publish(proof: RefCounted, pixels: Image, texture: ImageTexture = null) -> ImageTexture:
	var initial := texture == null
	if initial: texture = ImageTexture.new()
	var immutable := pixels.duplicate()
	var token: int = proof.begin_publication(texture,pixels,immutable,true,initial)
	if initial: texture.set_image(immutable)
	else: texture.update(immutable)
	proof.finish_publication(token,texture,pixels,true)
	return texture


func _run() -> void:
	var proof := Proof.new()
	# Proof budgets are queried without allocating a world-sized Image.
	_expect(Proof.within_budget(Vector2i(2048,2048),2),"exact RG8 pixel/byte budget refused")
	_expect(Proof.within_budget(Vector2i(4194304,1),1),"exact R8 pixel budget refused")
	_expect(not Proof.within_budget(Vector2i(2048,2049),2),"over-budget RG8 extent admitted")
	_expect(not Proof.within_budget(Vector2i(4194305,1),1),"over-budget R8 extent admitted")
	for extent: Vector2i in [Vector2i.ZERO,Vector2i(-1,4),Vector2i(2147483647,2147483647)]:
		_expect(not Proof.within_budget(extent,2),"invalid or hostile dimensions admitted")
	for channels: int in [0,3]:
		_expect(not Proof.within_budget(SIZE,channels),"unknown source channel count admitted")
	var pixels := _plane()
	var texture := _publish(proof,pixels)
	_expect(not proof.certified_for(texture,pixels),"unclassified texture gained a proof")
	for format: Image.Format in [Image.FORMAT_R8,Image.FORMAT_RG8]:
		pixels = _plane(74,format)
		proof.classify_full(pixels,SIZE,true)
		texture = _publish(proof,pixels)
		_expect(proof.certified_for(texture,pixels),"non-gas R8/RG8 publication not certified")
		pixels.fill(Color(74.0/255.0,22.0/255.0,0,1))
		proof.classify_full(pixels,SIZE,true)
		texture = _publish(proof,pixels)
		_expect(proof.certified_for(texture,pixels),"condition channel was mistaken for material ID")
		for gas: int in [4,22]:
			pixels = _plane(gas,format)
			proof.classify_full(pixels,SIZE,true)
			texture = _publish(proof,pixels)
			_expect(not proof.certified_for(texture,pixels),"actual Smoke/Steam was certified absent")
	pixels = _plane()
	proof.classify_full(pixels,SIZE,true)
	texture = _publish(proof,pixels)
	var other := ImageTexture.create_from_image(pixels)
	_expect(not proof.certified_for(other,pixels),"foreign equal-byte texture reused a proof")
	proof.classify_full(pixels,SIZE,true)
	texture = _publish(proof,pixels)
	texture.update(pixels)
	_expect(not proof.certified_for(texture,pixels),"external changed signal retained certification")
	# A source-free patch cannot re-establish a proof revoked by a foreign write.
	proof.observe_patch(_plane(),true)
	texture = _publish(proof,pixels,texture)
	_expect(not proof.certified_for(texture,pixels),"patch granted a missing full-plane certificate")
	proof.classify_full(pixels,SIZE,true)
	texture = _publish(proof,pixels,texture)
	proof.observe_patch(_plane(),true)
	texture = _publish(proof,pixels,texture)
	_expect(proof.certified_for(texture,pixels),"source-free patch revoked complete-plane absence")
	proof.observe_patch(_plane(4),true)
	texture = _publish(proof,pixels,texture)
	_expect(not proof.certified_for(texture,pixels),"gas patch failed to revoke")
	proof.observe_patch(_plane(),true)
	texture = _publish(proof,pixels,texture)
	_expect(not proof.certified_for(texture,pixels),"gas removal patch granted a certificate")
	for supported: bool in [false,true]:
		var invalid := _plane(74,Image.FORMAT_RGB8) if supported else pixels
		proof.classify_full(invalid,SIZE,supported)
		var target := _publish(proof,invalid)
		_expect(not proof.certified_for(target,invalid),"unsupported owner/format was certified")
	proof.classify_full(pixels,SIZE+Vector2i.ONE,true)
	texture = _publish(proof,pixels)
	_expect(not proof.certified_for(texture,pixels),"wrong world extent was certified")
	var scripted_plane: Image = ScriptedPlane.new()
	scripted_plane.set_data(SIZE.x,SIZE.y,false,Image.FORMAT_RG8,_plane().get_data())
	_expect(scripted_plane.get_script() != null,"scripted Image control has no script")
	proof.classify_full(scripted_plane,SIZE,true)
	var scripted_texture := _publish(proof,scripted_plane)
	_expect(not proof.certified_for(scripted_texture,scripted_plane),"scripted CPU plane was certified")
	proof.classify_full(pixels,SIZE,true)
	var new_texture := ImageTexture.new()
	_expect(proof.begin_publication(new_texture,pixels,scripted_plane,true,true) == 0,
		"scripted upload payload admitted")
	proof.classify_full(pixels,SIZE,true)
	_expect(proof.begin_publication(new_texture,pixels,pixels,true,true) == 0,
		"upload payload aliased the mutable CPU plane")
	# Exact expected mutation: zero, extra, nested and CPU-image edits all refuse.
	proof.classify_full(pixels,SIZE,true)
	texture = _publish(proof,pixels)
	var epoch_payload: Image = pixels.duplicate()
	var token: int = proof.begin_publication(texture,pixels,epoch_payload,true)
	_expect(token > 0,"zero-epoch adverse control did not hold a publication")
	_expect(not proof.finish_publication(token,texture,pixels,true),"no update emitted but proof accepted")
	proof.classify_full(pixels,SIZE,true)
	epoch_payload = pixels.duplicate()
	token = proof.begin_publication(texture,pixels,epoch_payload,true)
	_expect(token > 0,"two-epoch adverse control did not hold a publication")
	texture.update(epoch_payload)
	texture.update(epoch_payload)
	_expect(not proof.finish_publication(token,texture,pixels,true),"two update epochs were accepted")
	proof.classify_full(pixels,SIZE,true)
	var nested := {"fired":false}
	var nested_callback := func() -> void:
		if nested.fired: return
		nested.fired = true
		texture.update(pixels)
	texture.changed.connect(nested_callback)
	epoch_payload = pixels.duplicate()
	token = proof.begin_publication(texture,pixels,epoch_payload,true)
	_expect(token > 0,"nested-signal adverse control did not hold a publication")
	texture.update(epoch_payload)
	_expect(not proof.finish_publication(token,texture,pixels,true),"reentrant signal update was accepted")
	texture.changed.disconnect(nested_callback)
	proof.classify_full(pixels,SIZE,true)
	epoch_payload = pixels.duplicate()
	token = proof.begin_publication(texture,pixels,epoch_payload,true)
	_expect(token > 0,"CPU-mutation adverse control did not hold a publication")
	texture.update(epoch_payload)
	pixels.set_pixel(0,0,Color(4.0/255.0,0,0,1))
	_expect(not proof.finish_publication(token,texture,pixels,true),"CPU image changed during publication")
	pixels = _plane()
	proof.classify_full(pixels,SIZE,true)
	texture = _publish(proof,pixels)
	var payload := pixels.duplicate()
	var cpu_before := pixels.get_data()
	token = proof.begin_publication(texture,pixels,payload,true)
	_expect(token > 0,"payload-mutation adverse control did not hold a publication")
	payload.set_pixel(0,0,Color(22.0/255.0,1,0,1))
	texture.update(payload)
	_expect(pixels.get_data() == cpu_before,"payload-mutation control also changed the CPU plane")
	_expect(not proof.finish_publication(token,texture,pixels,true),
		"mutated upload payload borrowed unchanged CPU-plane absence")
	proof.classify_full(pixels,SIZE,true)
	payload = pixels.duplicate()
	var weak_payload: WeakRef = weakref(payload)
	token = proof.begin_publication(texture,pixels,payload,true)
	_expect(token > 0,"payload-lifetime adverse control did not hold a publication")
	payload = null
	_expect(weak_payload.get_ref() == null,"publication retained a strong upload payload reference")
	texture.update(pixels.duplicate())
	_expect(not proof.finish_publication(token,texture,pixels,true),"retired upload payload was accepted")
	pixels = _plane()
	proof.classify_full(pixels,SIZE,true)
	texture = _publish(proof,pixels)
	pixels.set_pixel(0,0,Color(22.0/255.0,1,0,1))
	_expect(proof.begin_publication(texture,pixels,pixels.duplicate(),true) == 0,
		"foreign CPU edit reused old source absence before publication")
	pixels = _plane()
	proof.classify_full(pixels,SIZE,true)
	epoch_payload = pixels.duplicate()
	token = proof.begin_publication(texture,pixels,epoch_payload,true)
	_expect(token > 0,"nested-owner adverse control did not hold a publication")
	_expect(proof.begin_publication(texture,pixels,pixels.duplicate(),true) == 0,"nested owner publication admitted")
	texture.update(epoch_payload)
	_expect(not proof.finish_publication(token,texture,pixels,true),"poisoned nested owner publication accepted")
	proof.classify_full(pixels,SIZE,true)
	texture = _publish(proof,pixels)
	var weak_texture: WeakRef = weakref(texture)
	texture = null
	_expect(weak_texture.get_ref() == null,"proof retained a strong texture reference")
	proof.retire()
	var held := ImageTexture.create_from_image(pixels)
	var ephemeral := Proof.new()
	ephemeral.classify_full(pixels,SIZE,true)
	held = _publish(ephemeral,pixels)
	_expect(held.changed.is_connected(ephemeral._texture_changed),"texture signal not watched")
	ephemeral.retire()
	_expect(not held.changed.is_connected(ephemeral._texture_changed),"retirement left signal attached")
	var weak_proof: WeakRef = weakref(ephemeral)
	ephemeral = null
	_expect(weak_proof.get_ref() == null,"retirement retained proof through signal lifetime")
	var canonical: Shader = load(Proof.TRAIL_PATH)
	_expect(proof.original_shader(canonical),"canonical trail source refused")
	var custom := Shader.new()
	custom.code = canonical.code
	_expect(not proof.original_shader(custom),"foreign shader resource gained canonical custody")
	var original_code := canonical.code
	canonical.code = original_code+"\n// changed source\n"
	_expect(not proof.original_shader(canonical),"edited canonical shader source retained proof")
	canonical.code = original_code
	# Main owner scope stays independent from the optional ambient environment.
	var host: Control = Main.new()
	host.shared_workbench = Control.new()
	host.world_extent = SIZE
	host.image = pixels
	host._material_publication_mode = "full"
	host._check_ambient_sources = false
	host.create_render_textures()
	if DisplayServer.get_name() == "headless":
		_expect(not host._vapour_certificate_owner_supported(),"headless Main admitted a presentation certificate owner")
		_expect(not host._vapour_source_certificate.certified_for(host.texture,pixels),
			"headless Main certified a presentation-only optimization")
		_expect(not host._vapour_sources_proven_absent(),"headless Main skipped the normal vapour path")
	host._vapour_history_possible = true
	host._reset_ambient_bounds(pixels)
	_expect(host._vapour_history_possible,"gas-free full refresh cleared possible history")
	host._workbench_submission_requested = true
	_expect(not host._vapour_sources_proven_absent(),"actual-submission path used proof")
	host._workbench_submission_requested = false
	host._material_publication_mode = "blit"
	_expect(not host._vapour_sources_proven_absent(),"blit selection used proof")
	host.shared_workbench.free()
	host._vapour_source_certificate.retire()
	host.free()
	proof.retire()
	print("VAPOUR_ZERO_SOURCE_CERTIFICATE: %d assertions, %d failures" % [assertions,failures])
	quit(failures)
