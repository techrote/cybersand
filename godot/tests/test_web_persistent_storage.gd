extends SceneTree
const Storage = preload("res://scripts/web_persistent_storage.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	var store = Storage.new()
	# Test only the bounded staging primitive here. Browser transaction completion
	# and exclusive-tab locking require the separate real-browser storage probe.
	store._prepared = true
	store._root = "/qualification"
	_expect(store.acquire("/qualification").ok,"prepared owner acquired")
	var first := "exact-authority".to_utf8_buffer()
	var second := "new-authority".to_utf8_buffer()
	var one: Dictionary = store.write_new("stage-1.cypm",first)
	_expect(one.ok,"new immutable bytes")
	_expect(not (await store.flush()).ok,"first stage without a current manifest cannot reach IndexedDB")
	_expect(store.write_new("stage-1.cypm",first).idempotent,"same-byte retry")
	_expect(not store.write_new("stage-1.cypm",second).ok,"different-byte replacement refused")
	_expect(not store.publish("stage-1.cypm","current.cypm","bad",one.sha256).ok,"stale target refused")
	_expect(not store.read_file("current.cypm",100).exists,"failed CAS did not publish")
	_expect(store.publish("stage-1.cypm","current.cypm","",one.sha256).ok,"first manifest staged")
	_expect(store.read_file("current.cypm",100).bytes==first,"exact manifest bytes")
	_expect(store.write_new("manifest-candidate.tmp",second).ok,"next temporary manifest staged privately")
	_expect(not (await store.flush()).ok,"staged replacement cannot leak beside an acknowledged manifest")
	_expect(store.remove_file("manifest-candidate.tmp").ok,"withdraw private staging")
	var two: Dictionary = store.write_new("stage-2.cypm",second)
	_expect(not store.publish("stage-2.cypm","current.cypm",one.sha256,"wrong").ok,"wrong source digest refused")
	_expect(store.publish("stage-2.cypm","current.cypm",one.sha256,two.sha256).ok,"manifest CAS staged")
	_expect(store._changed.size()==1 and store._changed.has("current.cypm"),"only surviving changed target transfers on flush")
	_expect(store._deleted.has("stage-1.cypm") and store._deleted.has("stage-2.cypm"),"replaced staging names become atomic deletions")
	var readback: Dictionary = store.read_file("current.cypm",100)
	readback.bytes[0] = 0
	_expect(store.read_file("current.cypm",100).bytes==second,"read payload cannot mutate retained authority")
	_expect(not store.read_file("current.cypm",1).ok,"bounded read refusal")
	for invalid: String in ["../escape","profile.lock","UPPER","a/b","con","com1","tail."]:
		_expect(not store.write_new(invalid,first).ok,"unsafe name refused "+invalid)
	for index: int in range(63): _expect(store.write_new("blob-%d"%index,first).ok,"bounded inventory entry")
	_expect(not store.write_new("overflow",first).ok,"entry capacity refused")
	_expect(store.telemetry().pending_durable_publication,"staging is not a durable ACK")
	store._failed = "qualification failed transaction"
	store.close_profile()
	_expect(not store.read_file("current.cypm",100).ok,"closed owner refused")
	_expect(store._files.is_empty() and store._changed.is_empty() and store._deleted.is_empty(),"close discards unacknowledged staging after failed transaction")
	_expect(store._failed.is_empty() and not store._dirty,"released owner can prepare a fresh retained profile")
	print("WEB_PERSISTENT_STORAGE_STAGING "+JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures==0 else 1)

func _expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
