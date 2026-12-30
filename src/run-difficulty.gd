extends RefCounted

enum Tier { ORIGINAL, SEQUEL, TRILOGY, RELOADED, DIRECTOR_CUT, FINAL_CUT }

const CAMPAIGN_WAVES: int = 10
const NAMES: Array[String] = [
	"The Original", "The Sequel", "The Trilogy", "Reloaded", "Director’s Cut", "Final Cut",
]
const REQUIRED_WINNERS: Array[int] = [0, 1, 2, 2, 3, 3]
const HEALTH_PERCENT: Array[int] = [0, 10, 15, 25, 35, 50]
const SPEED_PERCENT: Array[int] = [0, 5, 10, 12, 15, 20]
const COUNT_PERCENT: Array[int] = [0, 5, 10, 15, 20, 25]
const DAMAGE_PERCENT: Array[int] = [0, 0, 5, 10, 15, 20]

static func is_valid(tier: int) -> bool:
	return tier >= 0 and tier < NAMES.size()
