extends "kit.gd"
## Industry: cut from the owner's own Hush Vault R18, Silt Crown R20 and Catenary Basilica R07.
## WORLDSMITH_SOURCES is the folder they are unpacked in.


func run() -> void:
	await begin()
	var from := OS.get_environment("WORLDSMITH_SOURCES")
	if await open(Document.read_path(from+"/hush/x/setup-HushVault-v18.json"),"Hush Vault R18"):
		keep(take("Inspection carrier",[1250,364,130,92]),"Industry",["hoist","repair","breakable"],{"note":"A carrier on one tie with a spare beside it. Cut the tie and it drops to the ledge. Link the spare in Structures and it stays.",
			"sockets":[["header left",8,7,"left","edge"],["header right",119,7,"right","edge"]],"clearance":[[26,61,76,14]],"protect":[[0,85,4,4]]})
		keep(take("Drop test bay",[436,640,218,222]),"Industry",["weight","breakable","test"],{"note":"A weight over a slab. The slab breaks under it once the tie is cut, unless it is made to take more.",
			"sockets":[["wall left",0,110,"left","edge"],["wall right",217,110,"right","edge"]]})
		keep(take("Shutter damper",[1112,640,316,252]),"Industry",["springs","shutter","breakable"],{"sockets":[["wall left",0,120,"left","edge"],["wall right",315,120,"right","edge"]]})
		keep(take("Twin gate",[1030,478,122,142]),"Industry",["gate","breakable"],{"sockets":[["sill left",0,141,"down","edge"],["sill right",121,141,"down","edge"]]})
		keep(take("Quench furnace",[660,518,146,82],["lights"]),"Industry",["lava","water","reaction"],{"note":"Water on a plate above Lava. Take the plate away.",
			"lights":[Lights.fresh("panel",Vector2(72,66)).merged({"name":"Furnace glow","aim":270.0,"spread":170.0,"reach":130.0,"strength":1.1,"length":60.0,"colour":"ff8a3c"},true)]})
		keep(take("Algae tank",[262,334,136,118]),"Industry",["water","plant"])
		var deck := take("Railed deck",[1118,890,200,40],["lights","background"])
		var run_ := seam(deck,10,60)
		print("KIT seam ",run_)
		if not run_.is_empty(): deck.fit = {"axis":"x","from":run_[0],"to":run_[0]+run_[1],"least":1,"most":mini(64,(Assembly.SIDE-int(deck.size[0]))/int(run_[1]))}
		keep(deck,"Industry",["floor","rail","span","fits"],{"note":"A floor with a rail. Ends stay as they are; the run between posts repeats.",
			"sockets":[["end left",0,int(deck.size[1])-4,"left","edge"],["end right",int(deck.size[0])-1,int(deck.size[1])-4,"right","edge"]]})
	if await open(Document.read_path(from+"/silt/x/setup-Silt-Crown-v20.json"),"Silt Crown R20"):
		keep(take("Sluice hopper",[590,160,424,160]),"Industry",["sluice","water","gate"],{"note":"Water waits behind the striped gate. Break the gate and it runs out below.",
			"sockets":[["spout",197,159,"down","pipe"]]})
		keep(take("Settling basin",[788,480,250,212]),"Industry",["receiver","water","glass"],{"sockets":[["inlet",84,0,"up","pipe"]]})
	if await open(Document.read_path(from+"/cat/x/setup-Catenary_Basilica_R07.json"),"Catenary Basilica R07"):
		keep(take("Slung platform",[836,68,400,172]),"Industry",["platform","cable","breakable"],{"note":"A platform on two ties between hanging cables."})
		keep(take("Winding drum",[168,466,190,76]),"Industry",["drum","machinery"])
	end()
