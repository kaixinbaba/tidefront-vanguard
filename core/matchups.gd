extends RefCounted
## A pair-specific base value is directional. A missing cell inherits the armor formula.
const MAX_BASE = 800
const SHEETS = ["blue_attack_png", "red_attack_png", "blue_react_png", "red_react_png"]
const STYLES = ["pulse", "arc", "rush", "wave"]
const LIMITS = {"formation": [1, 5], "phase_ms": [600, 3200], "impact_pct": [35, 72]}
const DEFAULTS = {"formation": 3, "phase_ms": 1220, "impact_pct": 56, "motion": "pulse"}


static func inherited(source: Dictionary, target: Dictionary) -> float:
	# Preserve the legacy multiplication order, including its rounding at half points.
	return source.power * (float(source.vs[target.armor]) / 100.0)


static func base(source: Dictionary, target_id: String, target: Dictionary) -> float:
	if source.has("matchups") and source.matchups.has(target_id):
		return float(source.matchups[target_id])
	return inherited(source, target)


static func value_ok(value) -> bool:
	return (
		(typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT)
		and is_finite(value)
		and value >= 0
		and value <= MAX_BASE
		and absf(value * 100 - roundf(value * 100)) < 0.0000001
		and (value == 0 or value >= 0.01)
	)


static func label(value) -> String:
	return str(int(value)) if value == int(value) else String.num(float(value), 2)


static func validate(row: Dictionary, roster: Dictionary) -> String:
	if row.has("matchups"):
		var cells = row.matchups
		if not cells is Dictionary or cells.size() > roster.size():
			return "请检查逐兵种伤害表"
		for unit in cells:
			if not unit is String or not roster.has(unit):
				return "伤害表引用的兵种不存在"
			if not value_ok(cells[unit]):
				return "伤害需要 0 至 800 之间的数，最多两位小数"
	if not row.get("motion", DEFAULTS.motion) in STYLES:
		return "未知的演出效果"
	return ""
