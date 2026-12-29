extends RefCounted

## Timed cuts for authored collapses. A charge is an ordinary live cut that
## nobody aims. Each one ends in exactly one of three ways, decided by what the
## cut reported and never by the clock:
##   fired    the cut went through
##   cleared  there was nothing left to cut there, so it is not a success
##   dud      the site refused it too often, or for good
## A refusal that may pass (a turn still closing, no room for another piece) is
## tried again later, a fixed number of times. One charge is tried per turn.
enum {WAITING,FIRED,CLEARED,DUD}
const RETRY_TURNS := 20
const TRIES := 6
var rows: Array = []

func _init(count: int = 0) -> void:
	for i: int in count: rows.append({"state":WAITING,"tries":0,"after":0,"reason":""})


## The first waiting charge that is due and may be tried this turn, or -1.
func due(turn: int, ready: Callable) -> int:
	for i: int in rows.size():
		if rows[i].state == WAITING and turn >= int(rows[i].after) and ready.call(i): return i
	return -1


func settle(index: int, turn: int, result: Dictionary) -> int:
	var row: Dictionary = rows[index]
	row.tries += 1
	row.reason = str(result.get("reason",""))
	if result.get("accepted",false): row.state = FIRED
	elif row.reason == "nothing_to_cut": row.state = CLEARED
	elif row.reason == "too_thick" or result.get("requires_world_replacement",false) or row.tries >= TRIES: row.state = DUD
	else: row.after = turn+RETRY_TURNS
	row.turn = turn
	return row.state


func count(state: int) -> int:
	return rows.filter(func(row: Dictionary) -> bool: return row.state == state).size()


## Hold the next try off without spending one, for a refusal known in advance.
func wait(index: int, turn: int) -> void:
	rows[index].after = turn+1
