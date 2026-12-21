extends RefCounted

# Every row is [quadrant, stimulus, rule, optional argument].
# The last two trials are independent. Identical stimuli isolate one change.
const TRIALS := {
	"randomQuadrant": [[0,"A7",""],[3,"A7",""],[1,"K4",""],[2,"K4",""]],
	"flip": [[1,"R4",""],[1,"R4","flip","flip-h"],[3,"G7","flip","flip-v"],
		[0,"E5","flip","rotate-180"],[2,"K4","flip","flip-h"]],
	"inverse": [[0,"A7",""],[0,"A7","inverse"],[3,"E7",""],[3,"E7","inverse"],
		[1,"K4","inverse"],[2,"G4","inverse"]],
	"garbage": [[0,"M4",""],[1,"@#$","hold"],[3,"E2",""],[2,"!?%","hold"],
		[0,"I5",""],[1,"#@!","hold"]],
	"double": [[0,"K4",""],[0,"KA","double"],[3,"A4",""],[3,"74","double"],
		[1,"ER","double"],[2,"83","double"]],
	"reroll": [[0,"A7","roll","K7"],[3,"G5","roll","G4"],[2,"M8","roll","M7"],
		[1,"R3","roll","E3"]],
	"fade": [[0,"A7","fade",1.35],[3,"M3","fade",1.15],
		[1,"G4","fade",1.0],[2,"I8","fade",1.0]],
	"shift": [[0,"A7",""],[0,"A7","shift",1],[3,"K4","shift",0],
		[2,"I5","shift",0],[1,"R8","shift",1]],
	"split": [[0,"A4",""],[0,"A4","split"],[1,"K7",""],[1,"K7","split"],
		[1,"E8","split"],[0,"R3","split"]],
	"common": [[0,"A3 A4 A7","common",0],[3,"A3 E4 I7","common",0],
		[0,"G2 A4 K8","common",1],[2,"K5 R8 G3","common",0],
		[1,"A7 G3 E5","common",1],[3,"E2 O5 I4","common",0]],
}

var key := ""
var index := 0
var age := 0.0
var retry := false
var delay := 0.0
var changed := false

func begin(id: String) -> void:
	key = id
	index = 0
	reset_trial()


func reset_trial() -> void:
	age = 0.0
	retry = false
	delay = 0.0
	changed = false


func row() -> Array:
	return TRIALS[key][index]


func guided() -> bool:
	return retry or index < TRIALS[key].size() - 2


func advance() -> bool:
	index += 1
	reset_trial()
	return index == TRIALS[key].size()


func item() -> Dictionary:
	var step := row()
	var q: int = step[0]
	var rule: String = step[2]
	var text: String = step[3] if changed else step[1]
	if rule == "hold":
		return {"type":"garbage", "text":text, "active_mods":{}}
	var pos := int(q >= 2)
	if rule in ["shift", "common"]:
		pos = step[3]
	var answer := 2 if text[pos] in "AEIO2468" else 1
	if rule == "inverse":
		answer = 3 - answer
	return {
		"type":"letter", "display":text, "letter":text[0], "digit":text[1],
		"answer_top":answer, "answer_bottom":answer, "active_mods":{},
		"isRed":rule == "inverse", "is_common":rule == "common",
		"is_split":rule == "split", "shift_mark":pos if rule == "shift" else -1,
	}


func marks() -> Array:
	var step := row()
	match step[2]:
		"common": return [step[3], step[3]+3, step[3]+6]
		"shift": return [step[3]]
		"double", "roll", "fade": return [int(step[0] >= 2)]
	return []
