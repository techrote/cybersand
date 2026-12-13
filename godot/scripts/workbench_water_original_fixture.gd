extends RefCounted

# Exact authored input from Claude #922. This reads a start recipe only; the
# existing Workbench supplies the selected policy, native owner and Load path.
const ID := "claude-922-original"
const SOURCE := "27d41d8b8512bab6220be3e6ae707499a44ba84c"
const SOURCE_PATH := "native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt"
const PATH := "res://fixtures/water_fidelity/water-silly-adv2-canvas.txt"
const SHA256 := "10124fe9a7fac8e483554e2b7d1afc35e0466a10d121ca0014c08948a723f276"
const EXTENT := Vector2i(1280,1024)
const STAMPS := 1530

static func read_start() -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(PATH)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if hash.finish().hex_encode() != SHA256:
		push_error("The original Claude Water canvas differs from its authenticated source.")
		return {}
	var lines := bytes.get_string_from_utf8().strip_edges().split("\n",false)
	if lines.size() != STAMPS+1 or lines[0] != "1280 1024": return {}
	var edits: Array = []
	for index: int in range(1,lines.size()):
		var words := lines[index].split(" ",false)
		if words.size() != 5: return {}
		var stamp: Array = []
		for word: String in words:
			if not word.is_valid_int(): return {}
			stamp.append(int(word))
		edits.append(stamp)
	return {"extent":EXTENT,"edits":edits}
