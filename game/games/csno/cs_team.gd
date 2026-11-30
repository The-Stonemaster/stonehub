class_name CSTeam
extends RefCounted
## Die beiden Seiten in CS:NO.

const T := 0
const CT := 1
const NAMES := ["Terroristen", "Anti-Terror"]
const SHORT := ["T", "CT"]
const COLORS := [Color8(236, 178, 72), Color8(108, 168, 236)]


static func other(team: int) -> int:
	return 1 - team


static func color(team: int) -> Color:
	return COLORS[clampi(team, 0, 1)]
