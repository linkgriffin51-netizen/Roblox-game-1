extends RefCounted
# What the shop sells. For now: body colours for your buddy. Gray is what you start with.

const PRICE := 15
const DEFAULT_ID := "gray"

# core = the bright middle of the glass, edge = the deep rim.
const COLORS := [
	{"id": "gray", "name": "Gray", "price": 0, "core": Color(0.66, 0.69, 0.74), "edge": Color(0.16, 0.17, 0.22)},
	{"id": "blue", "name": "Blue", "price": PRICE, "core": Color(0.12, 0.6, 1.0), "edge": Color(0.0, 0.04, 0.5)},
	{"id": "green", "name": "Green", "price": PRICE, "core": Color(0.35, 1.0, 0.4), "edge": Color(0.0, 0.3, 0.08)},
	{"id": "orange", "name": "Orange", "price": PRICE, "core": Color(1.0, 0.62, 0.12), "edge": Color(0.55, 0.12, 0.0)},
]


static func get_color(id: String) -> Dictionary:
	for c in COLORS:
		if c["id"] == id:
			return c
	return COLORS[0]


static func owns(wallet: Node, id: String) -> bool:
	return id == DEFAULT_ID or wallet.has_flag("own_color_" + id)


static func equipped(wallet: Node) -> String:
	var id: String = wallet.get_value("body_color", DEFAULT_ID)
	return id if owns(wallet, id) else DEFAULT_ID


static func apply(player: Node, wallet: Node) -> void:
	var c := get_color(equipped(wallet))
	player.set_body_color(c["core"], c["edge"])
