extends RefCounted

enum { GP, COMEBACK, KNOCKOUT, RUSH }
const TITLES := ["Grand Prix","Comeback","Knockout","Rush"]
const TASKS := ["Race five rivals on any circuit.", "Start sixth. One lap to fight through the field.",
	"Last place drops out every 17 seconds.", "Six cars. One banked lap. Hold gas, lift to slow."]
const VENUES := ["7 CIRCUITS", "RED BULL RING", "SUZUKA", "CAPE RIDGE"]
const TRACKS := [-1,5,4,7]
const MEDALS := ["NO MEDAL","BRONZE","SILVER","GOLD"]
const CUT := 17.0
const GOLD_TIME := 78.0
var mode := GP
var survived := 0
var medal := 0
var best := 0
var save_path := "user://challenges.cfg"


func mission() -> bool:
	return mode in [COMEBACK,KNOCKOUT]


func reset() -> void:
	survived = 0
	medal = 0
	best = 0
	if mission() and not save_path.is_empty():
		var file := ConfigFile.new()
		if file.load(save_path) == OK:
			best = clampi(file.get_value("medals", TITLES[mode], 0),0,3)


func grade(place: int, clean: bool, seconds: float) -> int:
	if mode == COMEBACK:
		if place == 1 and clean and seconds <= GOLD_TIME:
			return 3
		return 2 if place <= 2 else int(place <= 4)
	if survived == 5 and clean:
		return 3
	return 2 if survived >= 4 else int(survived >= 2)


func award(place: int, clean: bool, seconds: float) -> void:
	medal = grade(place,clean,seconds)
	if medal <= best:
		return
	best = medal
	if not save_path.is_empty():
		var file := ConfigFile.new()
		file.load(save_path)
		file.set_value("medals", TITLES[mode],best)
		if file.save(save_path) != OK:
			push_warning("Could not save medal")
