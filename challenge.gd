extends RefCounted

enum { GP, COMEBACK, KNOCKOUT, RUSH, DEFENCE, APEX }
const TITLES := ["Grand Prix","Comeback","Knockout","Rush","Defence","Apex"]
const TASKS := ["Race five rivals on any circuit.", "Start sixth. One lap to fight through the field.",
	"Last place drops out every 17 seconds.", "Six cars. One banked lap. Hold gas, lift to slow.",
	"Start on pole. Lead as much of the lap as possible.", "Solo run. Thread the gates before the clock runs out."]
const VENUES := ["7 CIRCUITS", "RED BULL RING", "SUZUKA", "CAPE RIDGE","MONZA","INTERLAGOS"]
const TRACKS := [-1,5,4,7,0,2]
const MEDALS := ["NO MEDAL","BRONZE","SILVER","GOLD"]
const LEVELS := 5
const GATES := 12
var level := 1
var hits := 0
var passed := 0
var led := 0.0
var furthest := 0.0
var unlocked := false
var mode := GP
var survived := 0
var medal := 0
var best := 0
var save_path := "user://challenges.cfg"


func mission() -> bool:
	return mode in [COMEBACK,KNOCKOUT,DEFENCE,APEX]


func key(stage: int) -> String:
	return TITLES[mode] if stage == 1 else "%s_%d" % [TITLES[mode],stage]


func available(file: ConfigFile) -> int:
	for stage in range(1,LEVELS):
		if not file.get_value("medals",key(stage),0):
			return stage
	return LEVELS


func cut() -> float:
	return 18.0-level


func deadline() -> float:
	return 78.5-0.5*level if mode == COMEBACK else 124.0-6*level


func width() -> float:
	return 6.8-0.65*level


func criteria() -> String:
	match mode:
		COMEBACK: return "Top 4   /   Top 2   /   Clean win in %.1f s" % deadline()
		KNOCKOUT: return "Survive 2   /   Survive 4   /   Clean win"
		DEFENCE: return "Lead %d%%   /   %d%%   /   %d%% + clean win" % [20+level*5,45+level*5,70+level*5]
		APEX: return "%d gates   /   %d gates   /   All 12 clean   •   %.0f s limit" % [5+level,8+(level+1)/2,deadline()]
	return ""


func reset() -> void:
	hits = 0
	passed = 0
	led = 0
	furthest = 0
	unlocked = false
	survived = 0
	medal = 0
	best = 0
	if mission() and not save_path.is_empty():
		var file := ConfigFile.new()
		if file.load(save_path) == OK:
			best = clampi(file.get_value("medals", key(level), 0),0,3)


func grade(place: int, clean: bool, seconds: float) -> int:
	if mode == APEX:
		if seconds > deadline():
			return 0
		if clean and hits == GATES:
			return 3
		return 2 if hits >= 8+(level+1)/2 else int(hits >= 5+level)
	if mode == DEFENCE:
		if place == 1 and clean and led >= 70+level*5:
			return 3
		return 2 if led >= 45+level*5 else int(led >= 20+level*5)
	if mode == COMEBACK:
		if place == 1 and clean and seconds <= deadline():
			return 3
		return 2 if place <= 2 else int(place <= 4)
	if survived == 5 and clean:
		return 3
	return 2 if survived >= 4 else int(survived >= 2)


func award(place: int, clean: bool, seconds: float) -> void:
	medal = grade(place,clean,seconds)
	if medal <= best:
		return
	unlocked = best == 0 and level < LEVELS
	best = medal
	if not save_path.is_empty():
		var file := ConfigFile.new()
		file.load(save_path)
		file.set_value("medals", key(level),best)
		if file.save(save_path) != OK:
			push_warning("Could not save medal")
