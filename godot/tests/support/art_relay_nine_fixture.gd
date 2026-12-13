extends RefCounted
## Redacted deterministic interpretation of the owner's three-stage Relay Nine
## pattern. This is freshly authored test geometry, not a private model export.

static func block(x: int, y: int, width: int, height: int) -> Dictionary:
	return {"shape":"rectangle","x0":x,"y0":y,"x1":x+width-1,"y1":y+height-1,"material":58}

static func proposal(with_questions: bool = true) -> Dictionary:
	return {"schema":"cybersand-art-proposal-v1","title":"Relay Nine · deterministic research outpost",
		"summary":"A stepped three-level Hard Wall outpost. Native material geometry only; actor traversal and structural behavior remain unevaluated.",
		"assumptions":["All geometry is bounded to the selected region and uses Hard Wall (58)."],
		"unresolved":["Is the roof accent visually legible?","Actor traversal has not been evaluated."] if with_questions else [],
		"stages":[
			{"id":"foundation","title":"Bearing foundation","depends_on":[],"operations":[block(32,128,112,8)]},
			{"id":"piers","title":"Two support piers","depends_on":["foundation"],"operations":[block(40,80,8,48),block(128,80,8,48)]},
			{"id":"galleries","title":"Gallery and upper observatory","depends_on":["piers"],"operations":[block(32,72,112,8),block(56,32,8,40),block(112,32,8,40),block(48,24,80,8)]}
		]}
