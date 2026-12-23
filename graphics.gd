extends RefCounted

# Preferences are ceilings. Only the runtime values change during a race.
const QUALITY := ["Auto", "Low", "Medium", "High", "Ultra"]
const CLARITY := ["Auto", "65%", "80%", "100%"]
const RATE := [30, 60, 90, 120]
const KEYS := ["detail", "clarity", "frame_limit", "adaptive", "counter"]
const COUNTS := [5, 4, 4, 2, 2]
const PIXEL_BUDGET := [0, 950000, 1550000, 2550000, 3900000]
const SCALES := [1.0, 0.65, 0.80, 1.0]
var choices: Array[int] = [0, 0, 1, 1, 0]
var save_path := "user://graphics.cfg"
var gpu := RenderingServer.get_video_adapter_name().strip_edges()
var cpu := OS.get_processor_name().strip_edges()
var refresh := DisplayServer.screen_get_refresh_rate()
var suggested := 3
var target := 60
var detail := 3
var scale := 1.0
var measured := 0
var _steps: Array[Vector2] = []
var _index := 0
var _frames := 0
var _elapsed := 0.0
var _warmup := 0.0
var _slow := 0
var _steady := 0
var _recover_after := 14


func _init() -> void:
	if OS.has_feature("android"):
		cpu = _android_chip()
		suggested = recommend(gpu)


func _android_chip() -> String:
	# Godot 4.3 returns an empty processor name on Android. Read only the
	# public SoC model property, once at setup. It may be absent or blocked.
	var output := []
	if OS.execute("/system/bin/getprop", ["ro.soc.model"], output) == 0 and not output.is_empty():
		var model := str(output[0]).strip_edges()
		if model.to_lower() not in ["", "unknown"]:
			return model
	return ""


static func recommend(adapter: String) -> int:
	var name := adapter.to_lower().replace("(tm)", "").replace(" ", "").replace("-", "")
	for family in ["adreno", "malig", "immortalisg", "xclipse"]:
		var start := name.find(family)
		if start < 0:
			continue
		var digits := name.substr(start + family.length(), 3)
		var model := digits.to_int() if digits.is_valid_int() else digits.left(2).to_int()
		match family:
			"adreno":
				return 3 if model >= 730 else (2 if model >= 640 else 1)
			"malig", "immortalisg":
				return 3 if model >= 715 else (2 if model >= 68 and model != 71 else 1)
			"xclipse":
				return 3 if model >= 920 else 2
	return 1


func load_settings() -> void:
	var config := ConfigFile.new()
	if save_path.is_empty() or config.load(save_path) != OK:
		return
	for i in KEYS.size():
		var value = config.get_value("graphics", KEYS[i], choices[i])
		if value is int and value >= 0 and value < COUNTS[i]:
			choices[i] = value


func save() -> void:
	var config := ConfigFile.new()
	for i in KEYS.size():
		config.set_value("graphics", KEYS[i], choices[i])
	if not save_path.is_empty() and config.save(save_path) != OK:
		push_warning("Could not save graphics settings.")


func preset() -> int:
	return suggested if choices[0] == 0 else choices[0]


func limit() -> int:
	var requested: int = RATE[choices[2]]
	return mini(requested, roundi(refresh)) if refresh >= 30 else requested


func begin(pixels: Vector2) -> void:
	target = limit()
	detail = preset()
	scale = SCALES[choices[1]]
	if choices[1] == 0:
		scale = clampf(sqrt(PIXEL_BUDGET[detail] / maxf(pixels.x * pixels.y, 1.0)), 0.5, 1.0)
	# Reduce the number of shaded pixels first, then shadows, MSAA and view
	# distance. Only change settings between sampling windows.
	_steps.clear()
	var resolution := scale
	for tier in range(detail, 0, -1):
		_steps.append(Vector2(tier, resolution))
		if resolution > 0.55:
			resolution = maxf(0.5, resolution - 0.12)
			_steps.append(Vector2(tier, resolution))
	if resolution > 0.51:
		_steps.append(Vector2(1, 0.5))
	_index = 0
	_recover_after = 14
	measured = 0
	reset_sample(2.0)


func reset_sample(delay := 1.0) -> void:
	_frames = 0
	_elapsed = 0
	_slow = 0
	_steady = 0
	_warmup = delay


# Use real frame intervals. Physics delta can be clamped during a slowdown.
func sample(dt: float) -> bool:
	if dt <= 0 or dt > 1.0:
		reset_sample()
		return false
	if _warmup > 0:
		_warmup -= dt
		return false
	_frames += 1
	_elapsed += dt
	if _elapsed < 1.0:
		return false
	var fps := _frames / _elapsed
	measured = roundi(fps)
	_frames = 0
	_elapsed = 0.0
	if choices[3] == 0:
		return false
	_slow = _slow + 1 if fps < target * 0.92 else 0
	_steady = _steady + 1 if fps >= target * 0.98 else 0
	if _slow >= 2 and _index + 1 < _steps.size():
		_index += 1
	elif _steady >= _recover_after and _index > 0:
		_index -= 1
		_recover_after = mini(60, _recover_after * 2)
	else:
		return false
	detail = int(_steps[_index].x)
	scale = _steps[_index].y
	reset_sample()
	return true
