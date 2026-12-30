extends RefCounted

enum { GP, SPEED, CLEAN, RUSH }
const TITLES := ["Grand Prix","Speed Hunt","Clean Run","Neon Rush"]
const TASKS := ["Race five rivals on any circuit.","Spend 8 seconds at 230 km/h or faster in 35 seconds.",
	"Drive 1,600 clean metres in 48 seconds. Cuts reset distance.",
	"Hit 12 of 20 gates. Tilt or hold left or right. Auto gas, no brakes."]
const VENUES := ["7 CIRCUITS", "MONZA", "SPA", "VOLT CITY"]
const TRACKS := [-1, 0, 6, 7]
const LANES := [0,-3,-3,0,3,3,-3,0,3,-3,-3,3,0,-3,3,3,0,-3,3,0]
const TARGET := [0,8,1600,12]
const LIMIT := [0,35,48,0]
var mode := GP
var value := 0.0
var next := 0
var combo := 0
var score := 0
var feedback := ""
var flash := 0.0
var clean_start := 0.0
var lane := 0.0
var success := false
var personal_best := 0
var record := false
var save_path := "user://challenges.cfg"


static func gate_at(i: int) -> float:
	return 210.0 + i * 230.0


func reset() -> void:
	value = 0
	next = 0
	combo = 0
	score = 0
	feedback = ""
	flash = 0
	clean_start = 0
	lane = 0
	success = false
	record = false
	personal_best = 0
	if mode != GP and not save_path.is_empty():
		var file := ConfigFile.new()
		if file.load(save_path) == OK:
			personal_best = file.get_value("best",TITLES[mode],0)


func update(dt: float, seconds: float, progress: float, speed: float, offset: float, clean: bool, length: float) -> bool:
	flash = maxf(0,flash-dt)
	match mode:
		SPEED:
			if clean and speed * 3.6 >= 230:
				value += dt
		CLEAN:
			if not clean:
				clean_start = maxf(0,progress)
				feedback = "OFF TRACK    /    STREAK RESET"
				flash = 1.25
			value = maxf(0,progress-clean_start)
		RUSH:
			if next < LANES.size() and progress >= gate_at(next):
				if absf(offset-LANES[next]) <= 2.0:
					value += 1
					combo += 1
					var earned := 100 * mini(combo,5)
					score += earned
					feedback = "+%d     /     %d IN A ROW" % [earned,combo]
				else:
					combo = 0
					feedback = "MISSED"
				next += 1
				flash = 1.0
			if progress < length:
				return false
	if value + 0.00001 < TARGET[mode] and seconds + 0.00001 < LIMIT[mode]:
		return false
	success = value + 0.00001 >= TARGET[mode]
	if mode != RUSH:
		score = roundi(seconds*1000) if success else 0
	record = score > 0 and (personal_best == 0 or (score > personal_best if mode == RUSH else score < personal_best))
	if record:
		personal_best = score
		if not save_path.is_empty():
			var file := ConfigFile.new()
			file.load(save_path)
			file.set_value("best",TITLES[mode],score)
			if file.save(save_path) != OK:
				push_warning("Could not save personal best")
	return true
