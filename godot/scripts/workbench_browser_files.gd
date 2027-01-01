extends Node

# Browser transport preserves the exact accepted desktop file formats. Scratch
# input stays outside IDBFS so an unrelated user:// flush cannot enumerate a
# temporary file immediately before validation deletes it.
const Setup = preload("res://scripts/workbench_setup.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Strata = preload("res://scripts/depth/workbench_layer_document.gd")
const Transfer = preload("res://scripts/web_file_transfer.gd")
const LIMIT := 32 * 1024 * 1024


static func read_bytes(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > LIMIT:
		return {"error":"Authored start is empty or exceeds the 32 MiB import capacity."}
	var staged := Transfer.stage_bytes(bytes, ".cybersand")
	if staged.has("error"): return staged
	var result := _read_path(staged.path)
	DirAccess.remove_absolute(staged.path)
	return result


static func _read_path(path: String) -> Dictionary:
	var result := Strata.read_path(path)
	if result.has("error") or result.get("layered", false): return result
	result = Baseline.read_path(path)
	if result.has("error") or result.get("flattened", false): return result
	result = Generated.read_path(path)
	if result.has("error") or result.get("generated", false): return result
	return Setup.read_path(path)

# Start receipts deliberately observe the IDBFS row that the engine wrote.
# A sync request alone cannot establish even browser-level persistence. This
# reader never creates a store or edits one and keeps one bounded check alive.
const READBACK := """
(() => {
  if (window.CyberSandStartReceipt) return;
  let pending;
  const cancel = id => {
    if (!pending || pending.id !== id) return;
    clearTimeout(pending.retry);
    clearTimeout(pending.deadline);
    pending.done = null;
    pending = null;
  };
  const watch = (id, path, sha, done) => {
    if (pending) cancel(pending.id);
    const current = pending = {id, done};
    const finish = ok => {
      if (pending !== current) return;
      const answer = current.done;
      cancel(id);
      answer(id, ok);
    };
    let delay = 75;
    const read = () => {
      if (pending !== current) return;
      try {
        const request = indexedDB.open('/userfs');
        request.onupgradeneeded = () => request.transaction.abort();
        request.onerror = request.onblocked = () => finish(false);
        request.onsuccess = () => {
          const db = request.result;
          try {
            if (pending !== current) return;
            const tx = db.transaction('FILE_DATA', 'readonly');
            const get = tx.objectStore('FILE_DATA').get(path);
            tx.onabort = () => finish(false);
            tx.oncomplete = async () => {
              if (pending !== current) return;
              try {
                const bytes = get.result?.contents;
                if (bytes && bytes.byteLength <= 32*1024*1024) {
                  const hash = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
                  const actual = Array.from(hash, n=>n.toString(16).padStart(2,'0')).join('');
                  if (actual === sha) { finish(true); return; }
                }
                if (pending !== current) return;
                delay = Math.min(delay*2, 1500);
                current.retry = setTimeout(read, delay);
              } catch (_) { finish(false); }
            };
          } catch (_) { finish(false); }
          finally { db.close(); }
        };
      } catch (_) { finish(false); }
    };
    current.deadline = setTimeout(()=>finish(false), 10000);
    current.retry = setTimeout(read, delay);
  };
  window.CyberSandStartReceipt = {watch, cancel};
})();
"""
const NODE_NAME := "BrowserStartFiles"
const TRANSIENT := "This tab only · download a copy"
var _wb: Control
var _status: Label
var _observer: JavaScriptObject
var _callback: JavaScriptObject
var _receipt_id := ""
var _revision := 0
var _label := ""
var _offer: Dictionary = {}
var _confirm: ConfirmationDialog


static func mount(workbench: Control, row: Control) -> void:
	var files := new()
	files.name = NODE_NAME
	files._wb = workbench
	workbench.add_child(files)
	files._mount(row)


func _mount(row: Control) -> void:
	var download: Button = _wb._button(row,"Download start…",_download)
	download.tooltip_text = "Save this authored start and request a .cybersand backup. Check browser downloads. Live simulation is excluded."
	var picker: Button = _wb._button(row,"Import start…",_choose)
	picker.tooltip_text = "Open a .cybersand or .json start up to 32 MiB. A valid file pauses play for review. Keeps the original saved start."
	_status = Label.new()
	_status.name = "BrowserStartStatus"
	_status.mouse_filter = Control.MOUSE_FILTER_PASS
	_status.text = "Browser storage · keep backups" if OS.is_userfs_persistent() else TRANSIENT
	_status.tooltip_text = "Storage belongs to this browser profile and origin. Clearing site data can remove saves. Download start for a separate copy."
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.custom_minimum_size.x = 270
	row.add_child(_status)
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Import authored start"
	_confirm.ok_button_text = "Replace and open"
	_confirm.exclusive = true
	_confirm.dialog_autowrap = true
	_confirm.confirmed.connect(_accept)
	_confirm.canceled.connect(func() -> void: _offer.clear())
	add_child(_confirm)
	JavaScriptBridge.eval(READBACK,true)
	_observer = JavaScriptBridge.get_interface("CyberSandStartReceipt")
	_callback = JavaScriptBridge.create_callback(_read_back)


func _exit_tree() -> void:
	if _observer != null and not _receipt_id.is_empty(): _observer.cancel(_receipt_id)
	_callback = null


static func saved(workbench: Control, path: String) -> void:
	var files := workbench.get_node_or_null(NODE_NAME)
	if not OS.is_userfs_persistent():
		workbench.message = TRANSIENT + ". " + workbench.message
		return
	var platform := Transfer.Platform.ensure(workbench.get_tree())
	if platform == null or platform.flush_user_storage()!=OK or files == null:
		workbench.message = "Storage unconfirmed. Download a copy. " + workbench.message
		return
	files._verify(path)


func _verify(path: String) -> void:
	_revision += 1
	_receipt_id = "%d-%d" % [get_instance_id(),_revision]
	_label = _wb._name.text
	_status.text = "Checking browser save…"
	_status.tooltip_text = "Waiting for the browser to return the exact bytes of " + _label + "."
	var digest := FileAccess.get_sha256(path)
	if digest.length()!=64 or _observer == null:
		_read_back([_receipt_id,false])
		return
	_observer.watch(_receipt_id,ProjectSettings.globalize_path(path),digest,_callback)


func _read_back(args: Array) -> void:
	if args.size()!=2 or str(args[0])!=_receipt_id: return
	_receipt_id = ""
	_status.text = ("Verified · " + _label) if args[1] else "Unconfirmed · download a copy"
	_status.tooltip_text = ("Browser storage returned the exact authored start " + _label + ". Clearing site data can remove it. Keep a download." if args[1]
		else "Could not verify " + _label + " in browser storage. Download a copy before closing or reloading.")


func _download() -> void:
	if not _wb.save_setup(): return
	var label: String = _wb._name.text
	var error := Transfer.download_file(self,Setup._path(label),label+".cybersand")
	if error!=OK:
		_wb.refuse("Could not download the authored start. " + error_string(error))
		return
	_wb.message = "Download requested for " + label + ".cybersand. Check browser downloads for your authored start."


func _can_open() -> bool:
	var draft: String = _wb.course_draft_block_reason()
	if not draft.is_empty(): return _wb.refuse(draft)
	if not _wb.pixel_flight.pending.is_empty() or not _wb.pixel_flight._save_name.is_empty():
		return _wb.refuse("Finish the aircraft transaction before importing.")
	return _wb._editable_authored_world()


func _choose() -> void:
	if not _can_open(): return
	var error := Transfer.request(self,".cybersand,.json",LIMIT,_selected,_wb.refuse)
	if error!=OK:
		_wb.refuse("Could not open the browser file picker. " + error_string(error))
		return
	_wb.message = "Select an authored start. Your map stays open until you confirm replacement."


func _selected(filename: String, bytes: PackedByteArray) -> void:
	if not _can_open(): return
	var result := read_bytes(bytes)
	if result.has("error"):
		_wb.refuse("Import refused. " + str(result.error))
		return
	if not _wb.host.paused and not _wb.toggle_pause(): return
	_offer = {"result":result,"stamp":_wb.yard._stamp(),"base":import_base(filename)}
	var size := Setup.extent_of(result.setup)
	_confirm.dialog_text = "Open %s (%d × %d, %d actors)? This replaces unsaved edits and live motion. Your existing files stay intact." % [
		filename.get_file().left(64),size.x,size.y,result.setup.actors.size()]
	_confirm.popup_centered_clamped(Vector2i(510,200),0.9)


static func import_base(filename: String) -> String:
	var base := filename.get_file().get_basename().left(32)
	return ("import-" + base) if not Setup._path(base).is_empty() else "import-start"


func _accept() -> void:
	if _offer.is_empty(): return
	var offer := _offer
	_offer = {}
	if not _can_open(): return
	if not _wb.host.paused or offer.stamp!=_wb.yard._stamp():
		_wb.refuse("The map changed. Select the file again.")
		return
	var result: Dictionary = offer.result
	var previous: String = _wb._name.text
	var next: String = _wb.unused_start_name(offer.base)
	_wb._name.text = next
	var accepted := false
	if result.get("layered",false):
		accepted = _wb.ensure_strata().load_document(result,true,"",next)
	elif result.get("flattened",false):
		accepted = _wb.apply(result.setup,false,0,false,false,{},result.baseline)
	elif result.get("generated",false):
		_wb._generated_dialog.open_saved(result.setup,result.generation)
		return
	else:
		accepted = _wb.apply(result.setup)
	if not _wb._authored_load_feedback(accepted):
		_wb._name.text = previous
