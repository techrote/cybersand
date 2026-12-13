extends RefCounted
## Bounded transport of original persistent manifests and native area envelopes.
## No decompression, source reconstruction or compatibility translation occurs.
const Store = preload("res://scripts/persistent_area_store.gd")
const Storage = preload("res://scripts/web_persistent_storage.gd")
const MAX_BYTES := 64 * 1024 * 1024
const MAX_HEADER := 65536
const MAGIC := "CYSPBACK"
const PROFILE_ID := "gen006-three-areas-v1"
const DOMAIN_ID := "gen006-current-freemass-512-cyps2-v1"
const BOOKMARK_KEY := "cybersand-imported-profile-v1-"


static func _fail(reason: String) -> Dictionary:
	return {"ok":false,"error":reason}


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) \
		and float(value)==floor(float(value)) and value>=minimum and value<=maximum


static func runtime_identity() -> Dictionary:
	if not OS.has_feature("web"): return _fail("Portable browser checkpoints require the Web runtime")
	var provenance: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://addons/cybersand_native/runtime-provenance.web.json"))
	var digest := str(provenance.get("sha256","")) if provenance is Dictionary else ""
	if not Store._hex(digest,64): return _fail("The installed native runtime cannot be identified")
	return {"ok":true,"profile":"threaded" if OS.has_feature("threads") else "compat",
		"compatibility":DOMAIN_ID+":"+digest}


static func encode(files: Dictionary, compatibility: String) -> Dictionary:
	var checked := Store.inspect_profile_files(files,PROFILE_ID,compatibility)
	if not checked.get("ok",false): return checked
	var names := files.keys()
	names.sort()
	var entries: Array = []
	for name: String in names:
		var data: PackedByteArray = files[name]
		entries.append({"name":name,"bytes":data.size(),"sha256":Store.digest(data)})
	var header := JSON.stringify({"schema":1,"profile_id":PROFILE_ID,
		"compatibility":compatibility,"files":entries}).to_utf8_buffer()
	if header.size()>MAX_HEADER or 16+header.size()+int(checked.bytes)+32>MAX_BYTES:
		return _fail("Saved profile exceeds the 64 MiB portable checkpoint limit; its browser save is retained")
	var output := MAGIC.to_ascii_buffer()
	output.resize(16)
	output.encode_u32(8,1)
	output.encode_u32(12,header.size())
	output.append_array(header)
	for name: String in names: output.append_array(files[name])
	output.append_array(Store.digest(output).hex_decode())
	return {"ok":true,"bytes":output,"sha256":Store.digest(output),"manifest":checked.manifest}


static func decode(data: PackedByteArray, compatibility: String) -> Dictionary:
	if data.size()<49 or data.size()>MAX_BYTES or data.slice(0,8).get_string_from_ascii()!=MAGIC \
			or data.decode_u32(8)!=1:
		return _fail("Unsupported or oversized persistent checkpoint archive")
	var header_size := int(data.decode_u32(12))
	if header_size<1 or header_size>MAX_HEADER or 16+header_size>data.size()-32:
		return _fail("Persistent checkpoint header exceeds its bound")
	var header_bytes := data.slice(16,16+header_size)
	var header_text := header_bytes.get_string_from_utf8()
	if header_text.to_utf8_buffer()!=header_bytes: return _fail("Persistent checkpoint header is not UTF-8")
	var header: Variant = JSON.parse_string(header_text)
	if not header is Dictionary or not Store._keys(header,["schema","profile_id","compatibility","files"]) \
			or not _integer(header.schema,1,1) or header.profile_id!=PROFILE_ID \
			or not header.compatibility is String or header.compatibility!=compatibility:
		return _fail("Checkpoint requires its original exact native runtime and persistent-area format")
	if not header.files is Array or header.files.is_empty() or header.files.size()>64:
		return _fail("Persistent checkpoint inventory exceeds its entry bound")
	if Store.digest(data.slice(0,data.size()-32))!=data.slice(data.size()-32).hex_encode():
		return _fail("Persistent checkpoint archive checksum does not match")
	var files := {}
	var offset := 16+header_size
	for entry: Variant in header.files:
		if not entry is Dictionary or not Store._keys(entry,["name","bytes","sha256"]) \
				or not entry.name is String or not Storage._valid_name(entry.name) or files.has(entry.name) \
				or not _integer(entry.bytes,0,MAX_BYTES) or not Store._hex(entry.sha256,64) \
				or int(entry.bytes)>data.size()-32-offset:
			return _fail("Persistent checkpoint inventory entry is invalid")
		var bytes := data.slice(offset,offset+int(entry.bytes))
		if Store.digest(bytes)!=entry.sha256: return _fail("Persistent checkpoint entry checksum does not match")
		files[entry.name] = bytes
		offset += int(entry.bytes)
	if offset!=data.size()-32: return _fail("Persistent checkpoint has unclaimed trailing data")
	var inspected := Store.inspect_profile_files(files,PROFILE_ID,compatibility)
	if not inspected.get("ok",false): return inspected
	return {"ok":true,"files":files,"manifest":inspected.manifest,"sha256":Store.digest(data)}


static func valid_bookmark(value: Variant, identity: Dictionary) -> bool:
	if not value is Dictionary or not Store._keys(value,["uri","compatibility","archive_sha256"]) \
			or value.compatibility!=identity.get("compatibility","") or not Store._hex(value.archive_sha256,64) \
			or not value.uri is String: return false
	var prefix := "user://persistent-areas/imported-web-"+str(identity.profile)+"-"
	return value.uri.begins_with(prefix) and Store._hex(value.uri.trim_prefix(prefix),32)


static func read_bookmark(identity: Dictionary) -> Dictionary:
	if not identity.get("ok",false): return {}
	var key := JSON.stringify(BOOKMARK_KEY+str(identity.profile))
	var encoded: Variant = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+key+")||'';}catch(_){return '';}})()",true)
	var parsed: Variant = JSON.parse_string(str(encoded)) if not str(encoded).is_empty() else null
	return parsed if valid_bookmark(parsed,identity) else {}


static func import_as_copy(data: PackedByteArray) -> Dictionary:
	var identity := runtime_identity()
	if not identity.get("ok",false): return identity
	var decoded := decode(data,str(identity.compatibility))
	if not decoded.get("ok",false): return decoded
	# A unique destination means import cannot overwrite a prior live profile,
	# a previous import, or the normal default. Failed staging is never flushed.
	var uri := "user://persistent-areas/imported-web-"+str(identity.profile)+"-"+Store.new_nonce()
	var absolute := ProjectSettings.globalize_path(uri)
	var storage := Storage.new()
	var opened: Dictionary = await storage.prepare_open(absolute)
	if not opened.get("ok",false): return opened
	var acquired: Dictionary = storage.acquire(absolute)
	if not acquired.get("ok",false) or not acquired.files.is_empty():
		storage.close_profile()
		return _fail("The new checkpoint destination is unavailable or already contains data")
	for name: String in decoded.files:
		var written: Dictionary = storage.write_new(name,decoded.files[name])
		if not written.get("ok",false):
			storage.close_profile()
			return written
	var durable: Dictionary = await storage.flush()
	storage.close_profile()
	if not durable.get("ok",false): return durable
	var bookmark := {"uri":uri,"compatibility":identity.compatibility,"archive_sha256":decoded.sha256}
	var key := JSON.stringify(BOOKMARK_KEY+str(identity.profile))
	var value := JSON.stringify(JSON.stringify(bookmark))
	var remembered := bool(JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+key+","+value+");return true;}catch(_){return false;}})()",true))
	return {"ok":true,"bookmark":bookmark,"remembered":remembered,"manifest":decoded.manifest,
		"storage":durable,"scope":"Original checkpoint envelopes copied to an independent browser profile; native activation is checked by the ordinary owner"}
