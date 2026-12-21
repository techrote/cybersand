extends RefCounted
## A Playbook recipe. No map ID, script callbacks or special scoring
## survive installation. All the clues, tasks and vehicles belong to the file.
const Setup = preload("res://scripts/workbench_setup.gd")
const Wide = preload("res://scripts/workbench_wideworld.gd")

static func furnish(data: Dictionary) -> void:
	data.erase(Setup.FINISH_REGION)
	data.actors[1] = Setup.instance("pxf_wisp",2,Vector2(2690,157))
	data.edits.append_array([[2610,184,160,8,Wide.IRON],[2620,184,140,2,Wide.AMBER]])
	# A breakable toll arm at the foot of the viaduct. The first stamp
	# stops short of it. PAINT makes the clearance, never the course.
	data.edits.append_array([[598,270,6,50,Wide.AMBER],[586,260,30,10,Wide.BRICK],[592,263,18,4,Wide.LIGHT]])
	# The cloud has indigestion. A real suspended Water tank over the reef.
	data.edits.append_array([[3800,154,152,54,Wide.IRON],[3810,144,132,50,Setup.WATER],
		[3864,194,24,14,Wide.AMBER],[3806,208,58,3,Wide.CYAN],[3888,208,58,3,Wide.CYAN],
		[3818,120,116,5,Wide.SLATE],[3900,111,25,9,Wide.SLATE],[3835,108,43,12,Wide.SLATE]])
	for x: int in [3798,3930]:
		data.edits.append_array([[x,132,24,22,Setup.MARBLE],[x+6,143,9,11,Wide.NIGHT],[x+6,143,4,3,Wide.LIGHT]])
	# Cap the two shoulder gaps above the brass collar. Otherwise the
	# outer dust skips the plug long before a slow player can arrive.
	data.edits.append_array([[7620,277,48,5,Wide.GOLD],[7692,277,48,5,Wide.GOLD]])
	var tasks: Array = data[Setup.SURVEYS]
	tasks.append({"label":"Signal · Cloudburst","hint":"A suspicious cloud. Cut + run for a very local shower.",
		"gate":[3864,194,24,14],"region":[3800,208,152,92],"material":Setup.WATER,"change":120,"ink":0})
	tasks[1].label = "Ochre · Customs"
	tasks[1].hint = "Right-drag through the gold parcel's stopper. Watch for 500 Sand. Rust earns no stamps."
	tasks[1].gate = []
	tasks[2].hint = "Red label. Contents may include the remains of a previous postmaster."
	tasks[3].hint = "Cut + run to wash the stamp. Get at least 80 Water under the arch."
	tasks[4].hint = "Cut + run to floss the whale. Deliver 240 grains between the teeth."
	tasks[5].hint = "Light + run. Lose 200 Dust to burn the postage bill."
	tasks[6].hint = "Right-drag through the bottom of the tank. Watch for 80 Water between the crystals."
	tasks[6].gate = []
	tasks[7].hint = "Cut + run. Deliver 120 Dust. The moon has been waiting all night."
	data[Setup.ROUTE_EVENTS] = [
		_drive("The night post",1,[410,204,140,148],"GULL  /  Someone mailed the moon. Take #1, P to play, hold D into the mint box."),
		_drive("Toll evasion",1,[1050,226,75,112],"Take #1 again to see the viaduct. Erase the thin gold barrier with right-drag. P, then D."),
		_job("A parcel for the sky",tasks[1],"Two parcels. Find the crescent. Erase its tiny amber plug, then Watch. Rust is a decoy."),
		_job("Lick the stamp",tasks[3],"Wrong parcel size. We need the entire aqueduct to wet this stamp. Cut + run."),
		_drive("Air mail",2,[2510,30,290,79],"The duck refuses to fly. Take #2, P then hold W to punch the cloud stamp."),
		_drive("Sea mail",3,[3700,237,110,143],"The duck also refuses to swim. Take #3, P then hold W east under power."),
		_job("Forecast: indoors",tasks[8],"FORECAST  /  One cloud. Strong chance of a very localised incident. Cut + run."),
		_drive("Express wash",3,[4108,230,90,142],"Take #3 again. P then hold W through the downpour. Please keep all fins inside."),
		_job("Customs has teeth",tasks[4],"That is NOT a sorting office. Cut + run to floss the local leviathan."),
		_job("Shred after reading",tasks[5],"Invoice enclosed. The gull suggests a small, legally unremarkable fire. Light + run."),
		_job("Defrost the mailbox",tasks[6],"The keyhole froze. Bore down through the amber ice with right-drag, then Watch."),
		_job("Signed for by gravity",tasks[7],"Tip the stardust into orbit. Cut + run. If the moon is asleep, leave it with the sun.")
	]
	var replies := [
		"Permit expired. The barrier will accept a small bribe in the form of an eraser.",
		"Congratulations. You have been promoted to getaway driver.",
		"One crescent, lightly breaded.",
		"Stamp damp. Duck furious.",
		"Altitude achieved. Gull denies responsibility for the landing.",
		"Free boat wash ahead. This is a threat.",
		"Forecast updated to extremely accurate.",
		"Local wildlife requests a toothpick.",
		"Dentist's invoice forwarded to Cinder.",
		"Accounts payable now airborne.",
		"You have unlocked a mailbox. It contains one (1) sky.",
		"DELIVERED   /   The moon was home all along. It has signed with a small crater. Goodnight."
	]
	for i: int in replies.size(): data[Setup.ROUTE_EVENTS][i].reply = replies[i]

static func _drive(title: String, id: int, area: Array, clue: String) -> Dictionary:
	return {"label":title,"actor":id,"target":0,"region":area,"action":"pause","powered":true,"brief":clue}

static func _job(title: String, task: Dictionary, clue: String) -> Dictionary:
	return {"label":title,"actor":0,"target":0,"region":task.region.duplicate(),"action":"survey",
		"survey":task.label,"brief":clue}
