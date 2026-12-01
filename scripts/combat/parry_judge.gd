## parry_judge.gd
## THE parry rule, as one pure function (CLAUDE.md section 4.4).
## Given when parry was pressed and when the attack landed, it says whether
## that was a PERFECT parry, too EARLY, a LATE block, or a MISS.
## No nodes, no state: easy to unit test and to reuse on the network server.
##
## Times are in seconds on the same clock (the defender's local clock).
## "lead" = hit_time - press_time = how long BEFORE impact parry was pressed.
##   lead in [0, window]              → PERFECT
##   lead > window                    → EARLY (window ran out before the hit)
##   lead in [-late_grace, 0)         → LATE_BLOCK (pressed just after the hit)
##   otherwise / no press             → MISS
class_name ParryJudge
extends RefCounted

enum Result { EARLY, PERFECT, LATE_BLOCK, MISS }

## Labels for UI / logs.
const RESULT_NAMES: Array[String] = ["EARLY", "PERFECT", "LATE", "MISS"]

## Tiny tolerance so a press exactly `window` seconds before impact (e.g. 12
## physics ticks = 0.2000001 s) still counts, despite float rounding.
const EPSILON: float = 0.0005


## Judges one parry attempt.
##  press_time:  when parry was pressed; negative = never pressed
##  hit_time:    when the blade reached the defender
##  window:      perfect-parry window (weapon parry_window, e.g. 0.20)
##  late_grace:  late presses up to this long after the hit become a block
##  latency_allowance: network only (Milestone 10) — extra lateness forgiven
##                     for the PERFECT result, max ~ping/2 (capped at 0.06)
## Returns {"result": Result, "lead_ms": float}. lead_ms > 0 = before impact.
static func judge(press_time: float, hit_time: float, window: float, late_grace: float,
		latency_allowance: float = 0.0) -> Dictionary:
	if press_time < 0.0:
		return {"result": Result.MISS, "lead_ms": 0.0}
	var lead: float = hit_time - press_time
	var result: Result
	if lead >= -latency_allowance - EPSILON and lead <= window + EPSILON:
		result = Result.PERFECT
	elif lead > window:
		result = Result.EARLY
	elif lead >= -late_grace - EPSILON:
		result = Result.LATE_BLOCK
	else:
		result = Result.MISS
	return {"result": result, "lead_ms": lead * 1000.0}


## Human-readable line for the Training readout, e.g. "PERFECT  85 ms before impact".
static func describe(result: Result, lead_ms: float, window: float) -> String:
	match result:
		Result.PERFECT:
			return "PERFECT   %d ms before impact" % roundi(lead_ms)
		Result.EARLY:
			return "EARLY   by %d ms" % roundi(lead_ms - window * 1000.0)
		Result.LATE_BLOCK:
			return "LATE   %d ms after impact (blocked)" % roundi(-lead_ms)
		_:
			return "MISSED"
