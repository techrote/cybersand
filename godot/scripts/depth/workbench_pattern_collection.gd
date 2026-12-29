extends RefCounted

# Sky dock · original material stamps. A dot preserves the destination.
# The decorative surface uses the same material palette shader as Workbench.
# These are native IDs, not RGB replacements or simulated light sources.
const INK := {
	".":0, "#":60, "n":129, "b":63, "u":128, # Empty, wet asphalt, solar, painted steel, polymer
	"i":62, "p":114,                        # Steel plate, aluminium
	"r":65, "c":53, "g":118,                # Rusted steel, copper, gold leaf
	"a":79, "h":125, "w":80                 # Neon amber, wax, LED white
}

# Truss and cable repeat along X, loft along both axes, stay along Y.
# Align a beacon's centre at cable X + 16, or a stay at hook X + 4.
const STAMPS := {
	"truss":["Rivet span",[
		"iippiiiiiiiippiiiippiiiiiiiippii",
		"bpgbbbbbbbbbbgpbbpgbbbbbbbbbbgpb",
		"ibn##########nbiibn##########nbi",
		"b#ib#.......#bn##nb#.......#bi#b",
		"b##ib#.....#bbn##nbb#.....#bi##b",
		"b#.#ib#...#bb#n##n#bb#...#bi#.#b",
		"b#..#ib#.#bb#.n##n.#bb#.#bi#..#b",
		"b#...#ib#bb#..n##n..#bb#bi#...#b",
		"b#...#ibb##...n##n...#ibb#....#b",
		"bbbbb#bppb#bbbbbbbbbb#bppb#bbbbb",
		"nnnnn#nggn#nnnnnnnnnn#nggn#nnnnn",
		"#######bb##############bb#######"
	]],
	"loft":["Night shift",[
		"################################",
		"#b#nnnnnnnnnnnnnb#nnnnnnnnnnnnb#",
		"#b#bbbbbbbbbbbbnb#bbbbbbbbbbbbb#",
		"#b#biiiiiiiiiibnb#bibiibbiibibb#",
		"#b#############nb#############b#",
		"#b##ccc#cc#ccc#nb##bbb#bb#bbn#b#",
		"#b##aaa#ga#ggg#nb##uun#nn#nnn#b#",
		"#b##ghh#hh#aaa#nb##unn#nn#nnn#b#",
		"#b##gaa#aa#aa##nb##nnn#nn#nnn#b#",
		"#b##ccr#gc#c###nb##nnn#nn#nnn#b#",
		"#b#############nb#############b#",
		"#b#iiiiiiiiiiiinb#iiiiiiiiiiiib#",
		"#b#############nb#############b#",
		"#b#bnnnnnnbbbgbnb#bbbnbnbnbnbbb#",
		"#b##############b#############b#",
		"################################"
	]],
	"beacon":["Amber watch",[
		"..########..",
		"..#igbbgi#..",
		"...##bb##...",
		"....#ib#....",
		"....#ib#....",
		"....#ib#....",
		"....#ib#....",
		"...######...",
		"...#pibb#...",
		"..#ggggcc#..",
		".#iibbbbnn#.",
		"############",
		".#caaaaagc#.",
		".#ghhhhaag#.",
		".#ahwwwhag#.",
		".#ahwwwhag#.",
		".#ghhhhaag#.",
		".#caaaaagc#.",
		"############",
		".#ipibbbbn#.",
		"..#ccggcc#..",
		"...######...",
		"....#ib#....",
		".....##....."
	]],
	"crest":["Winged freight",[
		"..........####..........",
		"........##hhhh##........",
		"......##hhggaagg##......",
		".....#hhggaaaaggcg#.....",
		"#####hggaaahhaggccg#####",
		"#pppp#ggaahhaaaggr#iiii#",
		".#iii##gghhaaaggc##bbb#.",
		"..####a##ggaagg##c####..",
		".#ggg#aaa##ag##crc#ggg#.",
		"..#aa#ahaag##ccrgc#ga#..",
		"...###ahhag##gcrgc###...",
		"...#i#ahhag##gcrgc#i#...",
		"....##ahhag##gcrgc##....",
		".....#gaahg##gcrgc#.....",
		"......#gaag##gcrc#......",
		".......##ag##gc##.......",
		".........#g##g#.........",
		"..........#gg#..........",
		"...........##...........",
		"...........##..........."
	]],
	"cable":["Slackline",[
		"ii#..........................#ii",
		"bg#..........................#gb",
		"bb#bbb....................bbb#bb",
		"##rr##bbbb............bbbb##rr##",
		"..##rr####bbbb#ip#bbbb####rr##..",
		"....##rrr.#####bb#####.rrr##....",
		"......###rrrrr#nb#rrrrr###......",
		".........##############........."
	]],
	"stay":["Steel clevis",[
		"#ib##bi#",
		"#ib##bi#",
		"#ib##bi#",
		"#ib##bi#",
		"#ib##bi#",
		"########",
		"#pibbbn#",
		"#bcggcb#",
		"#bnccnb#",
		"#bbnnnb#",
		"########",
		"#ib##bi#",
		"#ib##bi#",
		"#ib##bi#",
		"#ib##bi#",
		"#ib##bi#"
	]],
	"hook":["Crane tackle",[
		"....#ib##bi#....",
		"....#ib##bi#....",
		"....#ib##bi#....",
		"...##########...",
		"..#piiiiiiibb#..",
		".#ibg#bbbb#gbn#.",
		".#bbn######nbn#.",
		".#ggnnngggnnng#.",
		".#gnnngggnnngg#.",
		".#nnngggnnnggg#.",
		".#nngggnnngggn#.",
		".#ngggnnngggnn#.",
		"..############..",
		"....#ibbnbn#....",
		".....#icc#......",
		".....#ibb#......",
		".....#ibb#......",
		"....#pibb#......",
		"...#pibn#...#...",
		"..#pibn#...#i#..",
		"..#ibb#....#p#..",
		"..#ibb#...#ib#..",
		"..#pibb###ibb#..",
		"...#pibbbbbn#...",
		"....#piibbn#....",
		".....#ibbn#.....",
		"......####......",
		".......##......."
	]],
	"cargo":["Overnight express",[
		"..bb#ppb#bbbbbbbbbbbbbb#ppb#bb..",
		".ipp#ibn#bbbbbbbbbbbbbb#ibn#ppi.",
		"#iig#gcr################gcr#gii#",
		"#bbn#gcr#nnnnnnnnnnnnnn#gcr#nbb#",
		"###u#gcr#bbn#ubbn#ubbn##gcr#ubb#",
		"###u#gcr#bbn#ubbn#ubbn##gcr#ubb#",
		"###u#gcr#b##############gcr#ubb#",
		"###u#gcr#b#bbbggggbbb###gcr#ubb#",
		"###u#ppp#b#pp#ghhg#pp###ppp#ubb#",
		"###u#i#i#b#nn#gacg#nn###i#i#ubb#",
		"###u#bbb#b#bn#ggcg#nb###bbb#ubb#",
		"###u#gcr#b#nnn#gc#nnn###gcr#ubb#",
		"###u#gcr#b##############gcr#ubb#",
		"###u#gcr#bbn#ubbn#ubbn##gcr#ubb#",
		"###u#gcr#bbn#ubbn#ubbn##gcr#ubb#",
		"#bbn#gcr#bbn#ubbn#ubbn##gcr#nbb#",
		"#iig#gcr#nnnnnnnnnnnnnn#gcr#gii#",
		"#####ibb#bbbibbibbibbbb#ibb#####",
		".####bbn################bbn####.",
		"..############################.."
	]],
	"signal":["Outbound lanes",[
		"..iiiiiiiiiiiiiiiiiiii..",
		".#bbbbbbbbbbbbbbbbbbbb#.",
		"#ib#gcc####gaa#######bi#",
		"##b##aaa####gha######b##",
		"##b###aaa####gha#####b##",
		"#gb####aaa####gha####bg#",
		"#cb####aaa####gha####bc#",
		"##b###aaa####gha#####b##",
		"##b##aaa####gha######b##",
		"#ib#gcc####gaa#######bi#",
		".#bbbbbbbbbbbbbbbbbbbb#.",
		"..####################.."
	]],
	"wind":["Crosswind",[
		"..aa....###.............",
		".#gg#..#hhc####.........",
		"..ib..#ahhcgggr###......",
		"..ib.#bahhcaaghhhg###...",
		"..ib#.#ahhcaaghhhgaac##.",
		"..ib..#ghhcaaghhhgaacghh",
		"..ib#.#gccraaccccgaarghh",
		"..ib.#brrrr###rrrcaarc##",
		"..ib..#rr##...########..",
		"..ib...##...............",
		"..ib....................",
		"..ib....................",
		".#ib#...................",
		".#ib#...................",
		"#iibb#..................",
		"######.................."
	]]
}


static func list_assets() -> Array[Dictionary]:
	var assets: Array[Dictionary] = []
	for id: String in STAMPS:
		assets.append(get_asset(id))
	return assets


static func get_asset(id: String) -> Dictionary:
	if not STAMPS.has(id): return {}
	var stamp: Array = STAMPS[id]
	var rows: Array = stamp[1]
	var size := Vector2i(str(rows[0]).length(),rows.size())
	# Give each caller its own buffer for rotation, mirroring and recolouring.
	var ids := PackedInt32Array()
	ids.resize(size.x * size.y)
	for y: int in size.y:
		var row: String = rows[y]
		assert(row.length() == size.x)
		for x: int in size.x:
			ids[y * size.x + x] = INK[row[x]]
	return {"id":id,"title":stamp[0],"size":size,"ids":ids}
