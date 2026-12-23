extends "res://tests/test_material_tile_publication.gd"

# Read both live GPU planes as well as checking the two CPU histories.
func _run() -> void:
	for channels: int in [1,2]:
		var host := _host(Vector2i(2048,512),channels,"blit",3)
		check(host._material_blit_publisher != null,"Compatibility blit ready")
		_patch(host,Rect2i(2000,244,48,13),21,5,"east")
		var old: PackedByteArray = host.image.get_data()
		_patch(host,Rect2i(5,42,32,21),17,28,"west")
		check(host._presentation_previous_image.get_data()==old and host._history_copies==1,
			"Previous CPU image caught up across disjoint viewports")
		var held: Image = host._presentation_previous_image
		_patch(host,Rect2i(22,52,49,10),33,77,"overlap")
		check(host._history_copies==1 and held.get_data()==old,"An external reader retains its exact image")
		check(not host.upload_texture_patches(PackedInt32Array([0,0,4,4,0,4*channels]),
			PackedByteArray(),91,channels),"Incomplete packet refused")
		_patch(host,Rect2i(128,45,16,11),3,68,"fresh after refusal")
		check(host._history_copies==1,"No reuse after failed validation")
		old = host.image.get_data()
		_patch(host,Rect2i(409,366,10,77),4,23,"resume")
		check(host._history_copies==2 and host._presentation_previous_image.get_data()==old,"Reuse after fresh packet")
		host.create_render_textures()
		_patch(host,Rect2i(34,400,64,35),3,23,"replaced pair")
		check(host._history_copies==2,"No reuse across reinitialization")
		_release(host)
	print("HISTORY ",JSON.stringify({"checks":assertions,"failures":failures}))
	quit(0 if failures==0 else 1)
