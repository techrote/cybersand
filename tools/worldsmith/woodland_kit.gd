extends "kit.gd"
## Woodland: cut from the owner's Tempest Spires R02 and Sable Orchard R02, which share bark, moss
## and stone. Two pieces are grown here, for what neither map has: a curtain of hanging roots and
## a creeping root that thins out as it goes.
const TAR := 46 | 3 << 16
const BARK := 46 | 37 << 16
const SILVER := 46 | 11 << 16
const MOSS := 97 | 22 << 16
const DRY := 97 | 24 << 16
const LEAF := 72 | 35 << 16
const GLOW := 72 | 28 << 16


func run() -> void:
	await begin()
	var from := OS.get_environment("WORLDSMITH_SOURCES")
	var bare := ["play","background","lights","effects"]
	if await open(Document.read_path(from+"/temp/x/setup-Tempest_Spires_R02.json"),"Tempest Spires R02"):
		keep(take("Buttress trunk",[[1010,352],[1146,352],[1150,470],[935,665],[1118,830],[1196,948],[1110,962],[1030,1023],[950,905],[838,976],[690,942],[690,925],[890,845],[758,690],[766,600],[1018,450]],bare),"Woodland",["trunk","root","tree"],{"origin":[200,560],
			"sockets":[["bough",330,2,"up","decor"]]})
		keep(take("Spreading crown",[[298,250],[380,160],[690,92],[1010,92],[1270,160],[1300,168],[1550,205],[1590,240],[1700,280],[1706,312],[1540,324],[1420,320],[1124,362],[1124,392],[1010,392],[760,342],[298,332]],bare),"Woodland",["canopy","branch","tree"],{"origin":[790,290],"sockets":[["trunk",790,290,"down","decor"]]})
		keep(take("Leaning trunk",[[120,20],[200,20],[500,80],[500,100],[335,170],[330,240],[205,460],[366,660],[366,745],[335,760],[82,806],[82,790],[250,690],[70,500],[80,400],[0,300],[0,270],[120,375],[235,240],[238,150],[150,70]],bare),"Woodland",["trunk","root","tree"])
		keep(take("Canopy shelf",[534,446,292,62],bare),"Woodland",["canopy","leaves"])
		keep(take("Long canopy",[282,38,520,58],bare),"Woodland",["canopy","leaves"])
		keep(take("Fern bank",[448,764,392,160],bare,["scripted:%d" % TAR,"scripted:%d" % BARK,"scripted:%d" % SILVER]),"Woodland",["fern","undergrowth"])
		keep(take("Upland ferns",[[1172,806],[1232,735],[1332,735],[1356,800],[1346,858],[1240,862],[1172,832]],bare),"Woodland",["fern","undergrowth"])
		var stone := ["background","lights","scripted","effects"]
		keep(take("Mossy crag",[[0,590],[150,600],[430,720],[420,775],[372,806],[275,764],[310,866],[250,862],[120,860],[0,800]],stone),"Woodland",["rock","moss","ground"],{"sockets":[["seam",0,60,"left","edge"]]})
		keep(take("Rock lobe",[[1184,850],[1215,838],[1262,850],[1330,800],[1338,985],[1250,998],[1212,985]],stone),"Woodland",["rock","moss","ground"])
		keep(take("Stone shoulder",[[1310,800],[1380,748],[1500,735],[1510,850],[1540,920],[1420,958],[1330,955]],stone),"Woodland",["rock","moss","ground"])
		keep(take("High crag",[[1590,690],[1690,660],[1770,566],[2047,500],[2047,830],[1800,900],[1640,905],[1620,800],[1660,745],[1610,735]],stone),"Woodland",["rock","moss","ground"],{"sockets":[["seam",456,60,"right","edge"]]})
	if await open(Document.read_path(from+"/sable/x/setup-Sable_Orchard_R02.json"),"Sable Orchard R02"):
		var bark := ["scripted:%d" % TAR,"scripted:%d" % BARK,"scripted:%d" % (81 | 55 << 16),"scripted:%d" % (83 | 56 << 16)]
		var pod := "scripted:%d" % GLOW
		keep(take("Orchard arch",[[0,60],[260,190],[300,60],[430,0],[1000,0],[1000,10],[500,140],[345,235],[350,350],[505,720],[510,850],[780,885],[780,910],[520,900],[440,985],[420,1012],[270,930],[0,960],[0,930],[270,900],[320,800],[320,650],[240,420],[244,322],[240,262],[192,229],[0,122]],bare,[pod]),"Woodland",["arch","trunk","branch","tree"],{"origin":[380,900]})
		keep(take("Sprig",[356,150,150,78],bare,bark+[pod,"scripted:%d" % (63 | 123 << 16)]),"Woodland",["epiphyte","leaves"])
		keep(take("Trailing sprig",[1286,266,112,96],bare,bark+[pod,"scripted:%d" % LEAF]),"Woodland",["epiphyte","leaves"])
		keep(take("Broadleaf",[1396,658,146,126],bare,bark),"Woodland",["leaves","undergrowth"])
		keep(take("Rosewort",[1830,500,218,290],bare,bark),"Woodland",["leaves","undergrowth"])
		keep(take("Lantern pod",[522,80,76,286],bare,bark+["scripted:%d" % LEAF,"scripted:%d" % MOSS,"scripted:%d" % (97 | 38 << 16),"scripted:%d" % (63 | 123 << 16)]),"Woodland",["seedpod","light"],{
			"lights":[Lights.fresh("panel",Vector2(40,140)).merged({"name":"Pod","spread":360.0,"reach":210.0,"length":64.0,"width":40.0,"strength":0.85,"soft":1.0,"falloff":1.0,"colour":"ffb765"},true)]})
		keep(take("Small pod",[816,96,46,174],bare,bark+["scripted:%d" % LEAF,"scripted:%d" % MOSS,"scripted:%d" % (97 | 38 << 16),"scripted:%d" % (63 | 123 << 16)]),"Woodland",["seedpod","light"],{
			"lights":[Lights.fresh("panel",Vector2(20,90)).merged({"name":"Small pod","spread":360.0,"reach":150.0,"length":36.0,"width":24.0,"strength":0.7,"soft":1.0,"falloff":1.0,"colour":"ffc98a"},true)]})
		keep(take("Litter ferns",[556,772,294,112],bare,bark),"Woodland",["fern","undergrowth"])
	keep(curtain(),"Woodland",["root","curtain","fits"],{"note":"Hang it from a bough. The middle repeats, so it can be as wide as the bough."})
	keep(creeper(),"Woodland",["root","ground","fits"],{"note":"Real wood on Play, thick where it starts. Each further length is thinner."})
	end()


## Strands of root, each its own walk down, thinning and now and then dripping moss. A strand
## keeps to its own third of the piece, so the middle can repeat without a cut.
func curtain() -> Dictionary:
	var size := Vector2i(210,150)
	var cells := PackedInt32Array()
	cells.resize(size.x*size.y)
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	for third: int in 3:
		for strand: int in 15:
			var x := third*70+dice.randf_range(6,64)
			var length := int(lerpf(34,146,pow(dice.randf(),0.75))*(0.7+0.3*sin(strand*1.7)))
			var width := dice.randf_range(1.4,4.2)
			var lean := dice.randf_range(-0.10,0.10)
			var phase := dice.randf()*TAU
			for y: int in length:
				var t := float(y)/length
				var w := maxf(0.5,width*(1.0-t*0.8))
				var at := x+lean*y+sin(phase+y*0.055)*2.6*t+sin(phase*2.0+y*0.17)*0.8
				for dx: int in range(floori(at-w*0.5),floori(at+w*0.5)+1):
					var px := clampi(dx,third*70+1,third*70+68)
					var edge := dx == floori(at-w*0.5)
					cells[y*size.x+px] = BARK if not edge and w > 1.3 else TAR
				if w > 2.4 and y%9 < 5: cells[y*size.x+clampi(floori(at),third*70+1,third*70+68)] = SILVER
				# Moss gathers where a strand swells, and hangs at the tip.
				if (y > length-9 or sin(phase+y*0.11) > 0.93) and dice.randf() < 0.62:
					for side: int in [-1,0,1]:
						var py := mini(size.y-1,y+dice.randi_range(0,2))
						cells[py*size.x+clampi(floori(at)+side*dice.randi_range(1,2),third*70+1,third*70+68)] = [MOSS,DRY,LEAF][dice.randi_range(0,2)]
	var asset := Assembly.fresh("Root curtain",size)
	asset.rear.scripted = {"cells":Capture.Foundry.pack(cells,size),"carve":[],"depth":0.0,"opacity":1.0}
	asset.origin = [105,0]
	asset.fit = {"axis":"x","from":70,"to":140,"least":1,"most":8}
	asset.provenance = {"map":"Grown for Worldsmith","seed":41}
	return asset


func creeper() -> Dictionary:
	var size := Vector2i(150,26)
	var cells := PackedInt32Array()
	cells.resize(size.x*size.y)
	for x: int in size.x:
		# The run that repeats is level at both ends, so lengths meet; the start and the tip are free.
		var wave := 1.6*sin((x-50)*TAU/50.0)
		var top := 4.0+wave+(maxf(0.0,(20.0-x)/20.0)*-3.0)
		var thick := 15.0+maxf(0.0,(34.0-x)*0.16)
		if x >= 100: thick = lerpf(8.0,0.6,pow((x-100)/50.0,0.8))
		for y: int in range(maxi(0,roundi(top)),mini(size.y,roundi(top+thick))):
			var deep := (y-top)/thick
			cells[y*size.x+x] = MOSS if y < top+2.0+sin(x*0.9) and x < 112 else SILVER if absf(deep-0.42-0.06*sin(x*TAU/25.0)) < 0.05 else BARK if deep < 0.66 else TAR
	var asset := Assembly.fresh("Creeping root",size)
	asset.play = {"cells":Capture.Foundry.pack(cells,size),"carve":[]}
	asset.origin = [0,12]
	asset.sockets = [{"id":"trunk","at":[0,10],"facing":"left","kind":"decor"}]
	asset.fit = {"axis":"x","from":50,"to":100,"least":1,"most":4,"step":2,"edge":"far"}
	asset.provenance = {"map":"Grown for Worldsmith"}
	return asset
