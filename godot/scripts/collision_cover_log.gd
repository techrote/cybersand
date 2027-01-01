extends RefCounted
## Which terrain tiles an installed collider set changed, for readers that keep a picture of it. The physics owner
## notes a tile after the solver has it, never before. Readers only ask; nothing they do reaches the owner.
const MOST := 4096
var serial := 0
var _from := 0
var _ids := []


func note(id: int) -> void:
	serial += 1
	if _ids.size() >= MOST:
		_ids.clear()
		_from = serial-1
	_ids.append(id)


## Everything changed at once, as when a World is replaced or retired.
func all() -> void:
	serial += 1
	_ids.clear()
	_from = serial


## The tiles noted after `seen`, each once. Null when the reader has missed too much and must look at them all.
func since(seen: int) -> Variant:
	if seen < _from or seen > serial: return null
	var found := {}
	for i: int in range(seen-_from,_ids.size()): found[_ids[i]] = true
	return found.keys()
