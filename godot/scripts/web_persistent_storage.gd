extends RefCounted
## Browser counterpart of the bounded desktop storage primitive. The shared
## Store keeps its CYPS/envelope/CAS validation. Local methods stage immutable
## bytes; flush() is the only durable acknowledgement and must be awaited by the
## controller/writeback owner before publishing success to the native owner.

const MAX_FILE_BYTES := 64 * 1024 * 1024
const MAX_PROFILE_BYTES := 128 * 1024 * 1024
const MAX_FILES := 64
const WAIT_MSEC := 60000
const JAVASCRIPT := """
(() => {
  if (window.CyberSandPersistent) return;
  const sessions = new Map();
  const MAX_BYTES = 128 * 1024 * 1024, MAX_FILES = 64;
  const reply = (s, token, value) => { if (s.callback) s.callback(token, JSON.stringify(value)); };
  const decode = text => {
    // Avoid an extra uncompressed binary string and JS loop for multi-MiB capsules.
    if (Uint8Array.fromBase64) return Uint8Array.fromBase64(text).buffer;
    const value=atob(text), bytes=new Uint8Array(value.length);
    for(let i=0;i<value.length;i++)bytes[i]=value.charCodeAt(i);
    return bytes.buffer;
  };
  const transaction = (db, mode) => {
    if (mode === 'readwrite') return db.transaction('profiles', mode, {durability:'strict'});
    return db.transaction('profiles',mode);
  };
  const openDatabase = () => new Promise((resolve,reject) => {
    const request=indexedDB.open('cybersand-native-profiles-v1',1);
    request.onupgradeneeded=()=>request.result.createObjectStore('profiles');
    let settled=false;
    request.onsuccess=()=>{if(settled){request.result.close();return;}settled=true;resolve(request.result);};
    request.onerror=()=>{settled=true;reject(request.error||new Error('IndexedDB open failed'));};
    request.onblocked=()=>{settled=true;reject(new Error('Another tab blocks the profile database upgrade'));};
  });
  const load = (db,key) => new Promise((resolve,reject) => {
    const tx=transaction(db,'readonly'); const req=tx.objectStore('profiles').get(key); let value;
    req.onsuccess=()=>{value=req.result;};
    tx.oncomplete=()=>resolve(value);
    tx.onerror=()=>reject(tx.error||new Error('IndexedDB profile read failed'));
    tx.onabort=()=>reject(tx.error||new Error('IndexedDB profile read aborted'));
  });
  const api = {
    bind(id,callback){sessions.set(id,{callback,db:null,key:null,generation:0,release:null,held:false,
      files:new Map(),staged:null,closed:false,committing:false});},
    async open(id,token,key,retry=false){
      const s=sessions.get(id);
      if(!s)return;
      if(window.CyberSandGoblinBootstrap?.isolated_memfs === true){
        reply(s,token,{ok:false,error:'Persistent profiles are unavailable in the isolated developer evaluator.'});return;
      }
      if(!window.isSecureContext||!navigator.locks||typeof indexedDB==='undefined'){
        reply(s,token,{ok:false,error:'Persistent areas need a secure origin, IndexedDB and exclusive Web Locks.'});return;
      }
      if(s.held||s.pending){reply(s,token,{ok:false,error:'This profile owner is already open.'});return;}
      // Cold opens never queue. Explicit Retry may overlap the departing tab's
      // final transaction. Cancel the actual request, never just its waiter.
      const busy='This persistent profile is open in another browser tab.';
      const controller=retry ? new AbortController() : null;
      const options=retry ? {mode:'exclusive',signal:controller.signal} : {mode:'exclusive',ifAvailable:true};
      const timer=retry ? setTimeout(()=>controller.abort(),1000) : null;
      s.pending=controller;
      let answered=false;
      navigator.locks.request('cybersand-native-profile:'+key,options,async lock=>{
        clearTimeout(timer);
        s.pending=null;
        if(s.closed)return;
        if(!lock||controller?.signal.aborted){answered=true;reply(s,token,{ok:false,error:busy});return;}
        s.held=true;s.key=key;
        try {
          s.db=await openDatabase();
          const value=await load(s.db,key);
          if(s.closed)return;
          if(value!==undefined&&(!value||value.schema!==1||!Number.isSafeInteger(value.generation)||value.generation<1||!Array.isArray(value.files)||value.files.length===0))throw new Error('Unrecognized stored profile; refusing seed regeneration.');
          const files=value?.files||[]; let bytes=0;
          if(files.length>MAX_FILES)throw new Error('Stored profile exceeds the entry bound.');
          const names=new Set();
          for(const file of files){
            if(typeof file.name!=='string'||names.has(file.name)||!(file.bytes instanceof ArrayBuffer))throw new Error('Invalid stored profile entry.');
            names.add(file.name);bytes+=file.bytes.byteLength;
            if(file.bytes.byteLength>64*1024*1024||bytes>MAX_BYTES)throw new Error('Stored profile exceeds the browser byte bound.');
          }
          s.generation=value?.generation||0;
          s.files=new Map(files.map(file=>[file.name,file.bytes]));
          const hold=new Promise(resolve=>{s.release=resolve;});
          answered=true;
          reply(s,token,{ok:true,generation:s.generation,files:files.map(file=>({name:file.name,bytes:file.bytes.byteLength})),
            bytes,durability:'exclusive-Web-Lock; IndexedDB-transaction-complete; strict-durability-requested'});
          await hold;
        } catch(error){if(!answered){answered=true;reply(s,token,{ok:false,error:String(error),quarantined:true});}}
        finally{if(s.db)s.db.close();s.db=null;s.release=null;s.held=false;s.staged=null;s.files.clear();}
      }).catch(error=>{
        clearTimeout(timer);
        s.pending=null;
        if(!s.closed&&!answered)reply(s,token,{ok:false,error:controller?.signal.aborted?busy:String(error)});
      });
    },
    readBuffer(id,name){const s=sessions.get(id);return s?.held?s.files.get(name)||null:null;},
    begin(id){const s=sessions.get(id);if(!s?.held||!s.db||s.committing)return false;s.staged=new Map(s.files);return true;},
    stage(id,name,data){
      const s=sessions.get(id);if(!s?.staged)return false;
      if(!s.staged.has(name)&&s.staged.size>=MAX_FILES)throw new Error('Profile entry bound exceeded');
      const bytes=decode(data);
      if(bytes.byteLength>64*1024*1024)throw new Error('Profile file bound exceeded');
      s.staged.set(name,bytes);return true;
    },
    remove(id,name){const s=sessions.get(id);if(!s?.staged)return false;s.staged.delete(name);return true;},
    commit(id,token){
      const s=sessions.get(id);
      if(!s?.held||!s.db||!s.staged||s.committing){if(s)reply(s,token,{ok:false,error:'No exclusively owned staged profile.'});return;}
      const staged=s.staged,files=Array.from(staged,([name,bytes])=>({name,bytes}));s.staged=null;
      if(files.reduce((sum,file)=>sum+file.bytes.byteLength,0)>MAX_BYTES){reply(s,token,{ok:false,error:'Browser profile exceeds 128 MiB.'});return;}
      let tx,conflict='';
      if(!files.length||!Number.isSafeInteger(s.generation+1)){
        reply(s,token,{ok:false,error:'Refusing empty or exhausted profile generation.'});return;
      }
      const started=performance.now();s.committing=true;
      const finish=value=>{
        s.committing=false;
        if(s.closed){if(s.release)s.release();return;}
        reply(s,token,value);
      };
      try{
        tx=transaction(s.db,'readwrite');
        const store=tx.objectStore('profiles');
        const current=store.get(s.key);
        current.onsuccess=()=>{
          const generation=current.result===undefined?0:current.result?.generation;
          if(generation!==s.generation){conflict='Stored generation changed; refusing stale publication.';tx.abort();return;}
          store.put({schema:1,generation:s.generation+1,files},s.key);
        };
        tx.oncomplete=()=>{s.generation++;s.files=staged;finish({ok:true,generation:s.generation,
          durability:'exclusive-Web-Lock; IndexedDB-transaction-complete; strict-durability-requested',
          bytes:files.reduce((n,f)=>n+f.bytes.byteLength,0),transaction_ms:performance.now()-started});};
        tx.onabort=()=>{finish({ok:false,error:conflict||String(tx.error||'Profile transaction aborted'),publication_uncertain:false});};
        tx.onerror=()=>{};
      }catch(error){finish({ok:false,error:String(error),publication_uncertain:false});}
    },
    close(id){const s=sessions.get(id);if(!s)return;s.closed=true;s.callback=null;s.pending?.abort();if(!s.committing&&s.release)s.release();sessions.delete(id);}
  };
  window.CyberSandPersistent=api;
})();
"""

var _bridge: JavaScriptObject
var _callback: JavaScriptObject
var _session := ""
var _root := ""
var _files: Dictionary = {}
var _changed: Dictionary = {}
var _deleted: Dictionary = {}
var _results: Dictionary = {}
var _sequence := 0
var _generation := 0
var _prepared := false
var _acquired := false
var _dirty := false
var _waiting := false
var _failed := ""
var _metrics := {"read_requests":0,"read_bytes":0,"write_requests":0,"write_bytes":0,
	"publication_requests":0,"publication_calls":0,"removal_requests":0,"enumeration_requests":0,
	"file_flush_calls":0,"directory_flush_calls":0,"checkpoint_read_bytes":0,"checkpoint_write_bytes":0,
	"indexeddb_commits":0,"indexeddb_bytes":0,"bridge_sent_bytes":0,"bridge_received_bytes":0,
	"bridge_send_us":0,"transaction_ms":0.0}


static func _fail(message: String, extra: Dictionary = {}) -> Dictionary:
	var result := {"ok":false,"error":message,"published":false}
	result.merge(extra)
	return result


static func _valid_name(name: String) -> bool:
	if name.is_empty() or name.length()>128 or name in [".","..","profile.lock"] or name.ends_with("."): return false
	for character: String in name:
		if not character in "abcdefghijklmnopqrstuvwxyz0123456789_.-": return false
	var stem := name.get_basename()
	if stem in ["con","prn","aux","nul"]: return false
	if stem.length()==4 and (stem.begins_with("com") or stem.begins_with("lpt")) and stem[3] in "123456789": return false
	return true


static func _digest(data: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	if not data.is_empty(): hash.update(data)
	return hash.finish().hex_encode()


func prepare_open(absolute_path: String, retry: bool = false) -> Dictionary:
	if not OS.has_feature("web"): return _fail("Browser storage requires a Web runtime")
	if bool(JavaScriptBridge.eval("window.CyberSandGoblinBootstrap?.isolated_memfs === true",true)):
		return _fail("Persistent profiles are unavailable in the isolated developer evaluator.")
	if _prepared or _waiting: return _fail("This browser profile owner is already opening or open")
	if absolute_path.is_empty() or absolute_path.length()>1024: return _fail("Invalid browser profile key")
	_root = absolute_path
	_session = str(get_instance_id())
	JavaScriptBridge.eval(JAVASCRIPT, true)
	_bridge = JavaScriptBridge.get_interface("CyberSandPersistent")
	_callback = JavaScriptBridge.create_callback(_received)
	_bridge.bind(_session,_callback)
	_sequence += 1
	_bridge.open(_session,_sequence,_digest(absolute_path.to_utf8_buffer()),retry)
	var loaded: Dictionary = await _wait(_sequence)
	if not loaded.get("ok",false):
		close_profile()
		return loaded
	var total := 0
	for entry: Dictionary in loaded.files:
		var name := str(entry.name)
		if not _valid_name(name) or _files.has(name):
			close_profile()
			return _fail("Invalid browser profile name; retained data is quarantined",{"quarantined":true})
		var buffer: Variant = _bridge.readBuffer(_session,name)
		if not JavaScriptBridge.is_js_buffer(buffer):
			close_profile()
			return _fail("Stored browser profile buffer is unavailable; retained data is quarantined",{"quarantined":true})
		var data := JavaScriptBridge.js_buffer_to_packed_byte_array(buffer)
		if data.size()!=int(entry.bytes):
			close_profile()
			return _fail("Stored browser profile byte length changed; retained data is quarantined",{"quarantined":true})
		total += data.size()
		if data.size()>MAX_FILE_BYTES or total>MAX_PROFILE_BYTES or _files.size()>=MAX_FILES:
			close_profile()
			return _fail("Stored browser profile exceeds bounded capacity",{"quarantined":true})
		_files[name] = data
	_metrics.bridge_received_bytes += total
	_generation = int(loaded.generation)
	_prepared = true
	return {"ok":true,"generation":_generation,"bytes":total,"durability":loaded.durability}


func _received(arguments: Array) -> void:
	if arguments.size()!=2: return
	var decoded: Variant = JSON.parse_string(str(arguments[1]))
	if decoded is Dictionary: _results[int(arguments[0])] = decoded


func _wait(token: int) -> Dictionary:
	_waiting = true
	var until := Time.get_ticks_msec()+WAIT_MSEC
	while _bridge != null and not _results.has(token) and Time.get_ticks_msec()<until:
		await (Engine.get_main_loop() as SceneTree).process_frame
	_waiting = false
	if _bridge == null: return _fail("Browser profile closed before completion",{"publication_uncertain":true})
	if not _results.has(token):
		_failed = "Browser storage completion exceeded its deadline; reopen the retained profile before resuming."
		return _fail(_failed,{"publication_uncertain":true,"quarantined":true})
	var result: Dictionary = _results[token]
	_results.erase(token)
	return result


func acquire(absolute_path: String) -> Dictionary:
	if not _prepared or _acquired or absolute_path!=_root: return _fail("Browser profile lacks its exclusive prepared owner")
	_acquired = true
	var result := list_files()
	result["directory"] = _root
	result["durability"] = "staged memory; controller awaits atomic IndexedDB publication before ACK"
	return result


func close_profile() -> void:
	if _bridge != null and not _session.is_empty(): _bridge.close(_session)
	_callback = null
	_bridge = null
	_acquired = false
	_prepared = false
	_files.clear()
	_changed.clear()
	_deleted.clear()
	_results.clear()
	_dirty = false
	_failed = ""
	_generation = 0


func list_files() -> Dictionary:
	_metrics.enumeration_requests += 1
	if not _acquired: return _fail("Persistent browser storage is closed")
	var names := _files.keys()
	names.sort()
	var inventory: Array = []
	var total := 0
	for name: String in names:
		var bytes: PackedByteArray = _files[name]
		inventory.append({"name":name,"bytes":bytes.size()})
		total += bytes.size()
	return {"ok":true,"files":inventory,"bytes":total}


func read_file(name: String, maximum_bytes: int) -> Dictionary:
	_metrics.read_requests += 1
	if not _acquired or not _valid_name(name) or maximum_bytes<0 or maximum_bytes>MAX_FILE_BYTES:
		return _fail("Invalid bounded browser profile read")
	if not _files.has(name): return {"ok":true,"exists":false}
	var data: PackedByteArray = _files[name]
	if data.size()>maximum_bytes: return _fail("Browser profile file exceeds its read bound")
	_metrics.read_bytes += data.size()
	if name.begins_with("area-") and name.ends_with(".cypa"): _metrics.checkpoint_read_bytes += data.size()
	return {"ok":true,"exists":true,"bytes":data.duplicate(),"sha256":_digest(data)}


func write_new(name: String, data: PackedByteArray) -> Dictionary:
	_metrics.write_requests += 1
	if not _acquired or not _valid_name(name) or data.size()>MAX_FILE_BYTES: return _fail("Invalid bounded browser profile write")
	var sha := _digest(data)
	if _files.has(name):
		if _files[name]!=data: return _fail("Existing immutable browser profile file differs")
		return {"ok":true,"sha256":sha,"idempotent":true}
	var inventory := list_files()
	if _files.size()>=MAX_FILES or int(inventory.bytes)+data.size()>MAX_PROFILE_BYTES:
		return _fail("Browser profile exceeds 64 files or 128 MiB; prior durable state retained")
	_files[name] = data.duplicate()
	_changed[name] = true
	_deleted.erase(name)
	_dirty = true
	_metrics.write_bytes += data.size()
	if name.begins_with("area-") and name.ends_with(".cypa"): _metrics.checkpoint_write_bytes += data.size()
	return {"ok":true,"sha256":sha,"idempotent":false}


func publish(stage: String, target: String, expected_target_sha256: String, expected_stage_sha256: String) -> Dictionary:
	_metrics.publication_requests += 1
	if not _acquired or not _valid_name(stage) or not _valid_name(target) or stage==target:
		return _fail("Invalid browser profile publication")
	var current := read_file(target,MAX_FILE_BYTES)
	var source := read_file(stage,MAX_FILE_BYTES)
	if not current.get("ok",false) or not source.get("ok",false): return _fail("Browser publication readback failed")
	var current_sha := str(current.get("sha256",""))
	if not source.get("exists",false) or current_sha!=expected_target_sha256 or str(source.get("sha256",""))!=expected_stage_sha256:
		return _fail("Browser manifest compare-and-swap refused stale or mismatched bytes")
	_files[target] = _files[stage]
	_files.erase(stage)
	_changed[target] = true
	_changed.erase(stage)
	_deleted[stage] = true
	_deleted.erase(target)
	_dirty = true
	_metrics.publication_calls += 1
	return {"ok":true,"published":true,"sha256":expected_stage_sha256}


func remove_file(name: String) -> Dictionary:
	_metrics.removal_requests += 1
	if not _acquired or not _valid_name(name): return _fail("Invalid browser profile removal")
	if _files.erase(name):
		_dirty = true
		_changed.erase(name)
		_deleted[name] = true
	return {"ok":true}


func flush() -> Dictionary:
	if not _failed.is_empty(): return _fail(_failed,{"quarantined":true,"publication_uncertain":true})
	if not _acquired or _waiting: return _fail("Browser profile is closed or another I/O operation is pending")
	if not _dirty: return {"ok":true,"generation":_generation,"unchanged":true}
	# An interrupted first publication must never strand a manifest-less
	# database row. Later prepares also remain private until the Store's CAS.
	if not _files.has("current.cypm"):
		return _fail("Browser profile publication requires a current manifest")
	for name: String in _files:
		if name.ends_with(".tmp"):
			return _fail("Browser profile publication still contains staged files")
	if not bool(_bridge.begin(_session)): return _fail("Browser profile lost its exclusive storage owner")
	var transfer_started := Time.get_ticks_usec()
	for name: String in _deleted:
		if not bool(_bridge.remove(_session,name)): return _fail("Browser profile deletion staging failed")
	for name: String in _changed:
		if not bool(_bridge.stage(_session,name,Marshalls.raw_to_base64(_files[name]))):
			return _fail("Browser profile staging failed")
		_metrics.bridge_sent_bytes += _files[name].size()
	_metrics.bridge_send_us += Time.get_ticks_usec()-transfer_started
	_sequence += 1
	_bridge.commit(_session,_sequence)
	var committed: Dictionary = await _wait(_sequence)
	if not committed.get("ok",false):
		_failed = str(committed.get("error","Browser transaction failed"))
		committed["quarantined"] = true
		return committed
	_generation = int(committed.generation)
	_dirty = false
	_changed.clear()
	_deleted.clear()
	_metrics.indexeddb_commits += 1
	_metrics.indexeddb_bytes += int(committed.bytes)
	_metrics.transaction_ms += float(committed.get("transaction_ms",0.0))
	return committed


func telemetry() -> Dictionary:
	var result := _metrics.duplicate()
	result.merge({"schema":1,"storage_owner_id":get_instance_id(),"profile_directory":_root,
		"acquired":_acquired,"web_indexeddb":true,"storage_generation":_generation,
		"pending_durable_publication":_dirty,"scope":"browser staged bytes and atomic IndexedDB transactions; not physical device I/O"})
	return result
