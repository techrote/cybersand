extends "res://tests/test_foundry3.gd"
## Multiply by repeated addition. Every arithmetic step needs a physical return.
const PRODUCT := [
	# Slot 0 loads R2 with 2. Either delivery selects slot 1.
	Vector3i(266,365,1),Vector3i(266,425,0),Vector3i(266,465,1),
	Vector3i(266,585,1),Vector3i(266,625,1),Vector3i(266,1001,0),
	# Slot 1 adds 3 to R3. Either delivery selects slot 2.
	Vector3i(344,365,1),Vector3i(344,425,1),Vector3i(344,505,0),
	Vector3i(344,585,0),Vector3i(344,625,0),Vector3i(344,1001,1),
	# Slot 2 decrements R2. Repeat at 1 until the result is zero.
	Vector3i(422,465,0),Vector3i(422,585,1),Vector3i(422,625,0),
	Vector3i(422,1081,1),Vector3i(422,865,1)
]


func _initialize() -> void:
	if not install(2,false,"foundry3"):
		quit(1)
		return
	for edit: Vector3i in PRODUCT:
		world.emit_disc(edit.x,edit.y,2,16*edit.z)
	var issued := []
	var stock := ""
	var old := 0
	var returns := 0
	for t in range(1,31001):
		advance(1)
		var live := int(level(767,1036)>=240)+2*int(level(1351,1384)>=240) \
				+4*int(level(1735,1384)>=240)+8*int(level(898,1546)>=240)
		var edge := live & ~old
		old=live
		if edge & 1:
			require(issued.size()==returns,"No issue before previous delivery")
			issued.append(issue())
			print("PRODUCT ",t," WR ",issued.back()," RAM=",mem()," stock=",stock)
		if edge & 2: stock+="O"
		if edge & 4: stock+="B"
		if edge & 8: returns+=1
	print("PRODUCT 31000 PC=",pc()," RAM=",mem()," stock=",stock," returns=",returns)
	require(issued==[[0,0,2,3,2,0],[1,0,3,0,3,1],[2,2,1,1,1,0],
			[1,3,3,0,6,0],[2,1,1,1,0,1]],"Read-modify-write loop")
	require(returns==5 and stock=="OBOOB","Two iterations and five press receipts")
	require(pc()==3 and mem()==[0,0,0,6] and level(599,924)==0,"2 x 3 retained in R3 at HALT")
	print("PRODUCT errors ",errors)
	quit(1 if errors else 0)
