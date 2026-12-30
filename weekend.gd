extends RefCounted

const SETS := 3
const REFILL := 600 # Seconds per use. Each compound has its own clock.
const TYRES := ["Soft", "Medium", "Hard", "Wet"]
const RINGS := [Color("#ff4053"), Color("#ffd145"), Color("#ecf1fb"), Color("#419eff")]
const WEATHER := ["Clear", "Cloudy", "Hot", "Rain"]
const COLOURS := ["Papaya", "Aqua", "Gold", "Azure", "Crimson", "Violet", "Pearl", "Lime", "Midnight navy"]
const RAIN := 3
# Game probabilities by circuit, not live weather.
const RAIN_CHANCE := [20, 12, 32, 15, 30, 24, 40]
# Rows are weather, columns are compounds. 1.0 is the original dry grip.
const GRIP := [
	[1.105, 1.055, 1.00, 0.84],
	[1.08, 1.035, 0.98, 0.88],
	[0.99, 1.055, 1.08, 0.78],
	[0.63, 0.60, 0.56, 0.94]
]
var save_path := "user://garage.cfg"
var paint := 8
var tyre := 1
var forecast := 0
var _roll := randf()
var _full_at: Array[int] = [0, 0, 0, 0]


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if save_path.is_empty() or cfg.load(save_path) != OK:
		return
	paint = clampi(int(cfg.get_value("car", "paint", 8)), 0, COLOURS.size() - 1)
	if paint == 0 and not cfg.has_section_key("car","palette"):
		paint = 8 # Migrate the previous default only.
	tyre = clampi(int(cfg.get_value("car", "tyre", 1)), 0, TYRES.size() - 1)
	var now := int(Time.get_unix_time_from_system())
	for i in TYRES.size():
		_full_at[i] = clampi(int(cfg.get_value("refill", TYRES[i], 0)), 0, now + SETS * REFILL)


func save() -> void:
	if save_path.is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("car","palette",2)
	cfg.set_value("car", "paint", paint)
	cfg.set_value("car", "tyre", tyre)
	for i in TYRES.size():
		cfg.set_value("refill", TYRES[i], _full_at[i])
	if cfg.save(save_path) != OK:
		push_warning("Garage could not be saved.")


func predict(track: int, reroll := false) -> void:
	if reroll:
		_roll = randf()
	# Keep the forecast stable while browsing the menu and restarting.
	if _roll * 100 < RAIN_CHANCE[track]:
		forecast = RAIN
	elif _roll < 0.58:
		forecast = 1
	elif _roll > 0.85:
		forecast = 2
	else:
		forecast = 0


func recommended() -> int:
	return GRIP[forecast].find(GRIP[forecast].max())


func traction() -> float:
	return GRIP[forecast][tyre]


func available(index: int, now: int) -> int:
	var debt := clampi(_full_at[index] - now, 0, SETS * REFILL)
	return SETS - ceili(float(debt) / REFILL)


func next_use(index: int, now: int) -> int:
	var debt := clampi(_full_at[index] - now, 0, SETS * REFILL)
	return 0 if debt == 0 else 1 + (debt - 1) % REFILL


func ready() -> bool:
	return available(tyre, int(Time.get_unix_time_from_system())) > 0


func consume(now: int) -> bool:
	if available(tyre, now) == 0:
		return false
	_full_at[tyre] = maxi(now, _full_at[tyre]) + REFILL
	save()
	return true
