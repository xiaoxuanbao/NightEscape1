extends Node

signal stats_changed

const MAX_HEALTH := 20.0
const MAX_HUNGER := 20.0
const MAX_OXYGEN := 100.0

var health := MAX_HEALTH
var hunger := MAX_HUNGER
var oxygen := MAX_OXYGEN
var damage_clock := 0.0
var regen_clock := 0.0

func tick(delta: float, breathable: bool) -> void:
	hunger = maxf(0.0, hunger - delta * 0.004)
	if breathable:
		oxygen = minf(MAX_OXYGEN, oxygen + delta * 2.5)
	else:
		oxygen = maxf(0.0, oxygen - delta * 5.0)

	damage_clock += delta
	if oxygen <= 0.0:
		if damage_clock >= 0.75:
			apply_damage(1.0)
			damage_clock = 0.0
	elif hunger <= 0.0:
		if damage_clock >= 2.5:
			apply_damage(1.0)
			damage_clock = 0.0
	else:
		damage_clock = 0.0

	if hunger >= 18.0 and health < MAX_HEALTH:
		regen_clock += delta
		if regen_clock >= 3.0:
			health = minf(MAX_HEALTH, health + 1.0)
			regen_clock = 0.0
	else:
		regen_clock = 0.0
	stats_changed.emit()

func apply_damage(amount: float) -> void:
	health = maxf(0.0, health - maxf(0.0, amount))
	stats_changed.emit()

func eat(amount: float = 6.0) -> void:
	hunger = minf(MAX_HUNGER, hunger + maxf(0.0, amount))
	stats_changed.emit()

func restore_oxygen(amount: float = 25.0) -> void:
	oxygen = minf(MAX_OXYGEN, oxygen + maxf(0.0, amount))
	stats_changed.emit()

func to_data() -> Dictionary:
	return {"health": health, "hunger": hunger, "oxygen": oxygen}

func load_data(data: Dictionary) -> void:
	health = clampf(float(data.get("health", MAX_HEALTH)), 0.0, MAX_HEALTH)
	hunger = clampf(float(data.get("hunger", MAX_HUNGER)), 0.0, MAX_HUNGER)
	oxygen = clampf(float(data.get("oxygen", MAX_OXYGEN)), 0.0, MAX_OXYGEN)
	damage_clock = 0.0
	regen_clock = 0.0
	stats_changed.emit()
