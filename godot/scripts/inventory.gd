extends Node
# What the player owns. `hotbar` is the six equipped slots (an empty string means
# empty); `stored` is the inventory (the glass orb). The orb and hotbar both read
# this and are told when it changes.

signal changed

const HOTBAR_SLOTS := 6
const CAPACITY := 24

# Item definitions: id -> {"name", "top", "bottom"} (the glass colours of its gem), "price" (stars).
const ITEMS := {
	"lantern": {"name": "Lantern", "top": Color8(200, 255, 205), "bottom": Color8(60, 170, 255), "price": 100},
	"racket": {"name": "Racket", "top": Color8(200, 250, 255), "bottom": Color8(70, 205, 130), "price": 500},
	"gravity_gun": {"name": "Gravity gun", "top": Color8(200, 235, 255), "bottom": Color8(40, 140, 255), "price": 1000},
}

var wallet: Node   # (set by inventory_ui.gd) what you own is saved in it

var hotbar: Array = []
var stored: Array = []


func _init() -> void:
	hotbar.resize(HOTBAR_SLOTS)
	hotbar.fill("")
	stored = []


func info(id: String) -> Dictionary:
	return ITEMS.get(id, {})


# Do you own one (in the hotbar or in the inventory)?
func has_item(id: String) -> bool:
	return hotbar.has(id) or stored.has(id)


# A new item goes to the first empty hotbar slot (so it's equipped at once), or else the
# inventory. Returns "hotbar", "inventory", or "full".
func add_item(id: String) -> String:
	var slot := hotbar.find("")
	if slot != -1:
		hotbar[slot] = id
		changed.emit()
		return "hotbar"
	if stored.size() < CAPACITY:
		stored.append(id)
		changed.emit()
		return "inventory"
	return "full"


# What you own is saved with the wallet, so it's still there next time.
func load_saved() -> void:
	if wallet == null:
		return
	var saved_hotbar: Array = wallet.get_value("hotbar", [])
	var saved_stored: Array = wallet.get_value("stored", [])
	for i in HOTBAR_SLOTS:
		var id: String = str(saved_hotbar[i]) if i < saved_hotbar.size() else ""
		hotbar[i] = id if ITEMS.has(id) else ""
	stored = []
	for id in saved_stored:
		if ITEMS.has(str(id)) and stored.size() < CAPACITY:
			stored.append(str(id))
	changed.emit()
	changed.connect(_save)


func _save() -> void:
	if wallet:
		wallet.set_value("hotbar", hotbar.duplicate())
		wallet.set_value("stored", stored.duplicate())


# Moves an inventory item into the first empty hotbar slot. False if it's full.
func move_to_hotbar(index: int) -> bool:
	if index < 0 or index >= stored.size():
		return false
	var slot := hotbar.find("")
	if slot == -1:
		return false
	hotbar[slot] = stored[index]
	stored.remove_at(index)
	changed.emit()
	return true


# Puts a hotbar item back in the inventory. False if the inventory is full.
func put_away(slot: int) -> bool:
	if slot < 0 or slot >= HOTBAR_SLOTS or hotbar[slot] == "":
		return false
	if stored.size() >= CAPACITY:
		return false
	stored.append(hotbar[slot])
	hotbar[slot] = ""
	changed.emit()
	return true
