extends RefCounted

# Simplified sprint rules. Time penalties affect classification, never grip.
const RETURN_WINDOW := 5.0
const TRACK_PENALTY := 5
const PASS_PENALTY := 10
const MAJOR_IMPACT := 12.0 # Closing speed normal to the contact, m/s.
const YELLOW_LENGTH := 125.0
const Route = preload("res://monza_route.gd")

var strikes := 0
var penalty := 0
var invalid := false
var outside := false
var yellow := false
var blue := false
var white := false
var green := 0.0
var incident := 0.0
var incident_at := 0.0
var message := ""
var notice := 0.0
var give_back := 0
var remaining := 0.0
var _tracked := 0
var _last_ahead := 0
var _on_track := 0.0
var _pass_reason := ""


func caution_at(distance: float, length: float) -> bool:
	var ahead := wrapf(incident_at - distance, -length * 0.5, length * 0.5)
	return incident > 0 and ahead >= -12 and ahead <= YELLOW_LENGTH


func hazard(distance: float) -> void:
	incident_at = distance
	incident = 3.0


func _announce(text: String) -> void:
	message = text
	notice = 3.2


# Check the inside edge of both axles against the outside edge of the white
# paint. Keeping any tyre on the line is legal, even when riding the kerb.
func beyond_line(lane: float, heading: float, tangent: Vector3) -> bool:
	if absf(lane) <= Route.HALF_WIDTH:
		return false
	var right := Vector2(-tangent.z, tangent.x).normalized()
	var forward := Vector2(sin(heading), -cos(heading))
	var yaw := forward.dot(right)
	var width := absf(forward.cross(right)) * 0.99
	var front := absf(lane + RaceCar.FRONT_ARM * yaw)
	var rear := absf(lane - RaceCar.REAR_ARM * yaw)
	return minf(front, rear) - width > Route.HALF_WIDTH


# Bits identify individual cars, so losing an unrelated place cannot clear
# a pass. Use unwrapped race progress to distinguish passes from lapping.
func observe(dt: float, off: bool, caution: bool, ahead: int, behind: int) -> void:
	notice = maxf(0, notice - dt)
	green = maxf(0, green - dt)
	if yellow and not caution:
		green = 2.0
	yellow = caution
	if off:
		if not outside:
			outside = true
			strikes += 1
			if strikes >= 4:
				penalty += TRACK_PENALTY
				_announce("TRACK LIMITS   +5 s")
			elif strikes == 3:
				_announce("FINAL TRACK LIMITS WARNING")
			else:
				_announce("TRACK LIMITS   %d / 3" % strikes)
		invalid = true
		_on_track = 0.0
	elif outside:
		_on_track += dt
		if _on_track >= 0.35:
			outside = false
	if give_back != 0:
		give_back &= ~ahead
		remaining -= dt
		if give_back == 0:
			_announce("POSITION RETURNED")
		elif remaining <= 0:
			apply_pending()
	if outside or yellow or _tracked != 0:
		var passed := (_tracked | _last_ahead) & behind
		if passed != 0:
			if give_back == 0:
				remaining = RETURN_WINDOW
				_pass_reason = "YELLOW FLAG PASS" if yellow else "OFF-TRACK PASS"
			give_back |= passed
			invalid = true
		_tracked = ahead if outside or yellow else 0
	_last_ahead = ahead


func apply_pending() -> void:
	if give_back:
		penalty += PASS_PENALTY
		give_back = 0
		remaining = 0
		_announce(_pass_reason + "   +10 s")


func new_lap() -> void:
	invalid = outside or give_back != 0
