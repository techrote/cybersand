extends RefCounted

## The Moon Is Overdue. Add to a fresh Meridian panorama once, before
## installation. These are ordinary editable STRATA rectangles, behind Play.
## No UI callbacks or run state are needed when the document is reopened.
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const MeridianSky = preload("res://scripts/depth/workbench_meridian_sky.gd")

const INKS := {
	"#": MeridianSky.INK, "b": MeridianSky.SEA, "t": MeridianSky.MIST, "i": MeridianSky.ICE,
	"w": MeridianSky.LIGHT, "c": MeridianSky.CREAM, "g": MeridianSky.AMBER, "o": MeridianSky.COPPER,
	"p": MeridianSky.PINK, "r": 43, "m": MeridianSky.MULBERRY, "h": MeridianSky.CORAL,
}
const LETTER := [
	"####################",
	"#bwccccccccccccccwb#",
	"#cbwwwwwwwwwwwwwbbc#",
	"#ccbbwwwwwwwwwbbccc#",
	"#ccccbbwwwwwbbccccc#",
	"#ccccccbbrrbccccccc#",
	"#cccccccghrrccccccc#",
	"#cccccctrhrrtcccccc#",
	"#ccccctccrrcctccccc#",
	"#cccttccccccccttccc#",
	"#cttccccccccccccttc#",
	"#tcccccccccccccccct#",
	"####################"
]
const CRESCENT := [
	"..ccc...",
	".cgg....",
	"cgg...g.",
	"cgg.....",
	"cggo...c",
	".cggggg.",
	"..cccg.."
]


static func decorate(doc: Dictionary) -> void:
	var bg: Array = Layers.plane(doc,"background").rectangles
	var fx: Array = Layers.plane(doc,"effects").rectangles
	_postmaster(bg,fx)
	_exchange(fx)
	_paper_ferry(fx)
	_pier(fx)
	_toothache(fx)
	_sorting_office(fx)
	_frozen_mail(fx)
	_recipient(bg,fx)


# One native rectangle per horizontal colour run. Dots leave the existing
# scene in place. A motif can be moved, enlarged or reused on another plane.
static func _stamp(plane: Array, x: int, y: int, scale: int, rows: Array) -> void:
	for line: int in rows.size():
		var row: String = rows[line]
		var left := 0
		while left < row.length():
			var right := left+1
			while right < row.length() and row[right] == row[left]: right += 1
			if row[left] != ".":
				MeridianSky._r(plane,x+left*scale,y+line*scale,(right-left)*scale,scale,INKS[row[left]])
			left = right


# Beacon Field. The gull flies across the sun in a peaked navy cap,
# with a wax-sealed letter dangling from the very end of its bill.
static func _postmaster(bg: Array, fx: Array) -> void:
	for dash: Array in [[207,122,57],[244,129,27],[194,117,16],[258,110,48],[273,141,56]]:
		MeridianSky._r(bg,dash[0],dash[1],dash[2],2,MeridianSky.LIGHT)
	_stamp(fx,272,81,3,[
		"........#####",
		".........#www####",
		"..........##wwwww###...........########",
		".........#wwwwwwwwww##.......##bbbbbbbb##",
		"..........##wwwwwwwwww##....#ttttbbbbgbbb#",
		"...........#iiwwwwwwwwww#....#bbb##bgcgb#",
		"............##iiwwwwwwwww#...#ggggggggggg##",
		".............#wiiiwwwwwwww#..###############",
		"..............##iiwwwttwwww##wwwwwwwww#",
		"................##iitwwwwwww#wwwwww##ww#",
		"..................##iiwwwwwwwwwwwww##ww#",
		"....#####...........##iwwwwwwwwwppwwwww######",
		".....#www#############wwwwwwwwwwppwwwgggggggg##",
		"......##wiittiiwwwwwwwwwwwwwwwwwwwwww#oooooooog#",
		"..######iitttiwwwwwwwwwwwwwwwwwwwwwwww#########",
		"...##wiiitt###wwwwwwwwwwwwwwwwwwwwwii#.......#",
		".....######...##iiwwwwwwwwwwwwwwwii##........#",
		"...........####o##iiiiiiiiiiiiiii##",
		"..........#gggg##.###############",
		"...........####"
	])
	_stamp(fx,389,132,2,LETTER)
	MeridianSky._glint(fx,438,128,4,MeridianSky.CREAM)


# The parcels are suspended beside the two hoppers, below the viaduct,
# so the marks remain visible even when Fieldwork frames the outlets.
static func _exchange(fx: Array) -> void:
	for pair: Array in [[1370,-1],[1674,1]]:
		var centre: int = pair[0]
		var side: int = pair[1]
		var hook := centre+side*85
		MeridianSky._r(fx,hook-1,248,3,56,MeridianSky.INK)
		MeridianSky._r(fx,hook,253,1,36,MeridianSky.CREAM)
		_parcel(fx,hook,284,2,side < 0)
		_parcel(fx,centre,50,1,side < 0)


static func _parcel(fx: Array, x: int, y: int, s: int, gold: bool) -> void:
	var face := MeridianSky.AMBER if gold else MeridianSky.MULBERRY
	var shade := MeridianSky.COPPER if gold else 43
	_stamp(fx,x-8*s,y,s,[
		"..####....####",
		".#wwcc#..#ccww#",
		".#c..#c##c#..c#",
		"..####cccc####"
	])
	y += 4*s
	MeridianSky._r(fx,x-11*s,y,22*s,5*s,MeridianSky.INK)
	MeridianSky._r(fx,x-10*s,y+4*s,20*s,12*s,MeridianSky.INK)
	MeridianSky._r(fx,x-10*s,y+s,20*s,3*s,face)
	MeridianSky._r(fx,x-10*s,y+s,17*s,s,MeridianSky.LIGHT)
	MeridianSky._r(fx,x-9*s,y+5*s,18*s,10*s,shade)
	MeridianSky._r(fx,x-9*s,y+5*s,16*s,9*s,face)
	MeridianSky._r(fx,x-2*s,y,4*s,15*s,MeridianSky.CREAM)
	MeridianSky._r(fx,x-5*s,y+3*s,10*s,9*s,MeridianSky.INK)
	if gold:
		_stamp(fx,x-4*s,y+4*s,s,CRESCENT)
	else:
		_stamp(fx,x-4*s,y+4*s,s,["hh....hh",".hh..hh.","..hhhh..","...hh...","..hhhh..",".hh..hh.","hh....hh"])


# A duck takes the origami express along the top of Highwater Arcade.
static func _paper_ferry(fx: Array) -> void:
	_stamp(fx,2412,158,2,[
		".....................####",
		"...................##cggg#",
		"..................#cgggggg#",
		"..................#ggggg#g#",
		"..................#gggggggo###",
		"...........##......#gggggoooo#",
		"...........#g######ggggggg###",
		"...........#gcggggggggggg#",
		"............#gooooooggggg#",
		".............#gggggggggg#",
		"..............##########",
		"..................##",
		"................##ww##",
		"..............##wwwwii##",
		"##..........##wwwwwwiiii##..........##",
		".#ww###...##wwwwwwwwiiiiii##...###ww#",
		"..#wwww###wwwwwwwwwwiiiiiiii###wwww#",
		"...#wwwwww####wwwwwwiiii####wwwwww#",
		"....#wwwwwwwww##########wwwwwwwww#",
		".....#iiiiiiiiiiiiiibttttttttttt#",
		"......#tttttttttttttbbbbbbbbbbb#",
		".......########################"
	])
	for glint: Vector2i in [Vector2i(2398,198),Vector2i(2504,189),Vector2i(2517,192)]:
		MeridianSky._glint(fx,glint.x,glint.y,3,MeridianSky.CREAM)


# Crescent pennant and signal flags, tied to the actual dock posts.
static func _pier(fx: Array) -> void:
	for x: int in [3221,3297]:
		var top := 187 if x == 3297 else 225
		MeridianSky._r(fx,x-2,top,5,302-top,MeridianSky.INK)
		MeridianSky._r(fx,x,top,1,302-top,MeridianSky.APRICOT)
		MeridianSky._oval(fx,x,top,4,4,MeridianSky.AMBER)
	MeridianSky._line(fx,3221,231,3259,239,2,MeridianSky.INK)
	MeridianSky._line(fx,3259,239,3297,231,2,MeridianSky.INK)
	for flag: Array in [[3236,234,MeridianSky.CORAL],[3259,239,MeridianSky.CREAM],[3282,234,MeridianSky.ICE]]:
		for i: int in 7:
			MeridianSky._r(fx,flag[0]-7+i,flag[1]+i*2,15-i*2,2,flag[2])
	for i: int in 15:
		var width := 51-2*(7-absi(7-i))
		MeridianSky._r(fx,3300,193+i*2,width,2,MeridianSky.INK)
		if i > 0 and i < 14: MeridianSky._r(fx,3300,193+i*2,width-4,2,MeridianSky.SEA)
	_stamp(fx,3307,197,3,CRESCENT)


# A dental emergency in the fossil beds.
static func _toothache(fx: Array) -> void:
	for bubble: Array in [[4841,228,4,4],[4834,216,7,6],[4836,174,46,34]]:
		MeridianSky._oval(fx,bubble[0],bubble[1],bubble[2],bubble[3],MeridianSky.INK)
		MeridianSky._oval(fx,bubble[0],bubble[1],bubble[2]-2,bubble[3]-2,MeridianSky.CREAM)
	_stamp(fx,4808,150,2,[
		"....#####....#####..........r",
		"..##wwwww####wwwww##.......rrr",
		".#wwwwwwwwwwwwwwwwww#......rrr",
		"#wwwiiiiwwwwwwwwwwwww#.....rrr",
		"#wwwwwwwwwwwwwwwwwwww#.....rrr",
		"#iwwwwwwwwwwwwwwwwwww#.....rrr",
		"#iwww##wwwwwwww##wwww#......r",
		"#iww#wwwwwwwwwwww#www#......r",
		"#iwwwwwwwwwwwwwwwwwww#",
		".#twww##wwwwww##wwww#.......r",
		".#iwww##wwwwww##wwww#......rrr",
		".#iwppwwwwwwwwwwppww#.......r",
		"..#tppwww####wwwppw#",
		"..#iwwww#wwww#wwwww#....b",
		"...#iwwwwwwwwwwwww#....bib",
		"...#iwwwwwwwwwwwww#...bwiib",
		"...#iwwww####wwwww#...bwiib",
		"...#iwww#....#wwww#....bbb",
		"....#iw#.....#www#",
		"....#t#.......#i#",
		".....#.........#"
	])


# Cinder Kilns offers express delivery by rocket mail.
static func _sorting_office(fx: Array) -> void:
	for trail: Array in [[5349,173,36],[5326,180,52],[5364,187,21]]:
		MeridianSky._r(fx,trail[0],trail[1],trail[2],2,MeridianSky.CORAL)
	_stamp(fx,5374,164,2,[
		".....rrroor",
		".......rooogo",
		"..rrrrooogggo",
		"....roogcccco",
		"....roogcccco",
		"rroooggccwcco",
		".rooggccwwwco",
		"..roooggcccco",
		"....roogcccco",
		".....rooggggo",
		"....rroooggoo",
		"...rrr..rroo"
	])
	_stamp(fx,5400,164,2,LETTER)
	_stamp(fx,5440,164,2,[
		"########",
		"#ggggggg##",
		"#ggggggggg#",
		"#ooooooooo#",
		"#ggggggg##",
		"#gggggg#",
		"#oooooo#",
		"#ggggg#",
		"#gggg#",
		"#ooo#",
		"####"
	])


# A snowbound pillar box, still accepting letters.
static func _frozen_mail(fx: Array) -> void:
	_stamp(fx,6462,139,3,[
		"....wwwwwww",
		"..wwwwwwwwwww",
		".wwwwwwwwwwwww",
		"wwiiiwwwwiiiwii",
		"##irriiiiirri##",
		".#irhrrrirrri#",
		".#rhrrrrirrrr#",
		".#rhrrrrrrrrr#",
		".#r#########r#",
		".#r#########r#",
		".#rhhhhhhhhhr#",
		".#rcccccccccr#",
		".#rcooooccccr#",
		".#rcccccooocr#",
		".#rcccccccccr#",
		".#rhrrrrrrrrr#",
		".#rhrrrrrrrrr#",
		".#rrrrrrrrrrr#",
		".#############",
		"#bbbwwwwbbbbbb#",
		"wwwwwwwwwwwwwww"
	])
	_stamp(fx,6476,166,1,LETTER)
	MeridianSky._glint(fx,6514,145,4,MeridianSky.ICE)
	MeridianSky._glint(fx,6455,165,2,MeridianSky.MINT)


# The moon has slept through its own delivery. Leave the moving orrery
# and its cable clear. The receipt fits alongside it in the district view.
static func _recipient(bg: Array, fx: Array) -> void:
	const X := 7896
	const Y := 296
	MeridianSky._oval(bg,X,Y,63,63,MeridianSky.PLUM)
	MeridianSky._oval(fx,X,Y,53,53,MeridianSky.INK)
	MeridianSky._oval(fx,X,Y,50,50,MeridianSky.COPPER)
	MeridianSky._oval(fx,X-2,Y-3,47,46,MeridianSky.AMBER)
	MeridianSky._oval(fx,X-6,Y-7,41,40,MeridianSky.GOLD)
	MeridianSky._oval(fx,X-9,Y-11,35,35,MeridianSky.CREAM)
	for crater: Array in [[-16,-32,7,5],[-28,-23,4,3],[9,-36,3,2],[-26,23,4,3],[31,16,6,4],[33,7,3,2]]:
		var cx: int = X+crater[0]
		var cy: int = Y+crater[1]
		MeridianSky._oval(fx,cx,cy+1,crater[2],crater[3],MeridianSky.LIGHT)
		MeridianSky._oval(fx,cx,cy,crater[2],crater[3],MeridianSky.APRICOT)
	for eye: int in [X-23,X+11]:
		_stamp(fx,eye-10,Y-9,2,[
			"#........#",
			"##......##",
			".########.",
			"...####..."
		])
		MeridianSky._oval(fx,eye,Y+4,7,3,MeridianSky.CORAL)
	_stamp(fx,X-12,Y+6,2,[
		"..###..",
		".#####.",
		"#bbbbb#",
		"#bbbbb#",
		"#bbbbb#",
		".#hhh#.",
		"..###.."
	])
	_stamp(fx,7840,251,2,["ggggg","...g.","..g..",".g...","ggggg"])
	_stamp(fx,7820,225,3,["ccccc","...c.","..c..",".c...","ccccc"])
	for star: Vector2i in [Vector2i(7861,237),Vector2i(7933,243),Vector2i(7951,261),Vector2i(7860,350)]:
		MeridianSky._glint(fx,star.x,star.y,4,MeridianSky.CREAM)
	_receipt(fx,7940,283)


static func _receipt(fx: Array, x: int, y: int) -> void:
	MeridianSky._r(fx,x,y,46,71,MeridianSky.INK)
	MeridianSky._r(fx,x+2,y+2,42,67,MeridianSky.CREAM)
	for i: int in 7:
		MeridianSky._r(fx,x+3+i*6,y,3,4,MeridianSky.INK)
	for i: int in 5:
		MeridianSky._r(fx,x+6,y+10+i*4,13+i%3*5,2,MeridianSky.SEA)
		MeridianSky._r(fx,x+33,y+10+i*4,7,2,MeridianSky.SEA)
	MeridianSky._r(fx,x+4,y+33,38,18,43)
	_stamp(fx,x+7,y+37,2,[
		"cccc..c...c.cccc",
		"c...c.c...c.c...",
		"c...c.c...c.ccc.",
		"c...c.c...c.c...",
		"cccc...ccc..cccc"
	])
	MeridianSky._r(fx,x+6,y+55,34,2,MeridianSky.SEA)
	MeridianSky._r(fx,x-6,y+62,48,10,MeridianSky.INK)
	MeridianSky._r(fx,x-4,y+64,44,6,MeridianSky.APRICOT)
	MeridianSky._r(fx,x-4,y+64,44,2,MeridianSky.LIGHT)
