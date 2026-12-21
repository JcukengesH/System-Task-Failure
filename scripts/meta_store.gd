class_name MetaStore
extends RefCounted
const _STATS_FIELDS := ["runs", "errors", "score_best"]

const SAVE_VERSION := 3
var data: Dictionary = default_data()


# Свежее состояние «чистого листа»: вложенные структуры создаются заново,
# поэтому reset()/load_from_cfg() не делят объекты с прежними snapshot().
static func default_data() -> Dictionary:
	var cleared: Array[bool] = []
	for i in Levels.LEVELS.size():
		cleared.append(false)
	return {
		"boot_done": false,
		"levels_cleared": cleared,
		"stats": {},
		"processed": 0,
		"modules": {},
		"lessons": {},
	}


# Глубокая копия для экранов (apply_meta нигде не пишущий).
func snapshot() -> Dictionary:
	return data.duplicate(true)


# Полный сброс прогресса: только секция [meta] (модули, Boot, уровни,
# статистика). Настройки/биндинги — вне ответственности MetaStore.
func reset() -> void:
	data = default_data()


# ---------- Прогрессия уровней ----------

# Флаг пройденного обучения Boot (гейт главного меню, этап 4б): POST-экран
# после него ведёт сразу в меню, без тьюториала L0 (level_balance.md §1).
func is_boot_done() -> bool:
	return bool(data["boot_done"])


# Отметить обучение пройденным (SessionRules.end_game, победа на уровне 0).
func complete_boot() -> void:
	data["boot_done"] = true


# Разблокированные пост-победные экраны (порядок каталога) — пункты меню.
# Логика «навсегда» (§6 п.5): состояние выводится из levels_cleared, своих
# флагов в сохранении нет — сброс прогресса убирает пункты автоматически.
func unlocked_screens() -> PackedStringArray:
	var out := PackedStringArray()
	var cleared: Array = data["levels_cleared"]
	for i in range(Levels.FIRST_PLAYABLE, cleared.size()):
		if bool(cleared[i]):
			var unlock: String = Levels.unlocks_for(i)
			if unlock != "":
				out.append(unlock)
	return out



# Первый непройденный играбельный уровень — старт нового забега из меню.
# Все пройдены (или каталог корёжен) — возвращаем первый играбельный.
# Boot (индекс 0) здесь сознательно пропущен: его флаг boot_done становится
# гейтом меню только на этапе 4б, до этого обучение не входит в забег.
func first_uncleared_level() -> int:
	var cleared: Array = data["levels_cleared"]
	for i in range(Levels.FIRST_PLAYABLE, maxi(Levels.FIRST_PLAYABLE, cleared.size())):
		if not bool(cleared[i]):
			return i
	return Levels.FIRST_PLAYABLE


# Отметить уровень пройденным (вызывает SessionRules.end_game при
# reason=="level_complete"). Индекс 0 = Boot — на этапе 4б вместо него будет
# set-флаг boot_done; метод годится для любых индексов каталога.
func mark_cleared(level: int) -> void:
	var cleared: Array = data["levels_cleared"]
	if level < 0 or level >= cleared.size():
		push_warning("MetaStore.mark_cleared: уровень %d вне 0..%d" % [level, cleared.size() - 1])
		return
	cleared[level] = true


# Итог фактического забега в статистику уровня (будущий log.txt):
# runs+1, суммы ошибок/байтов, рекорд очков. Значения клампятся — запись идёт
# и из данных, которые могли прийти мусором из старого конфига.
func record_level_run(level: int, score: int, errors: int) -> void:
	if level < 0 or level >= Levels.LEVELS.size():
		push_warning("MetaStore.record_level_run: уровень %d вне 0..%d" % [level, Levels.LEVELS.size() - 1])
		return
	var stats: Dictionary = data["stats"] as Dictionary
	if stats == null:
		stats = {}
		data["stats"] = stats
	var key: String = str(level)
	var raw: Variant = stats.get(key, null)
	var entry: Dictionary = raw as Dictionary if raw is Dictionary else _default_stats_entry()
	entry["runs"] = _coerce_int(entry.get("runs", 0)) + 1
	entry["errors"] = _coerce_int(entry.get("errors", 0)) + maxi(0, errors)
	entry["score_best"] = maxi(_coerce_int(entry.get("score_best", 0)), maxi(0, score))
	stats[key] = entry


static func _default_stats_entry() -> Dictionary:
	return {"runs": 0, "errors": 0, "score_best": 0}


# ---------- Сериализация секции [meta] (формат v3) ----------

# Чтение из уже загруженного ConfigFile (вызывающий — settings_io.load_settings).
# Переносим уровни и статистику v2. Валюта и товары не конвертируются.
func load_from_cfg(cfg: ConfigFile) -> void:
	data = default_data()
	if _coerce_int(cfg.get_value("meta", "save_version", 0)) not in [2, SAVE_VERSION]:
		return
	data["boot_done"] = _coerce_bool(cfg.get_value("meta", "boot_done", false))
	var cleared: Array = data["levels_cleared"]
	for i in cleared.size():
		cleared[i] = _coerce_bool(cfg.get_value("meta", "cleared_%d" % i, false))
	data["processed"] = clampi(_coerce_int(cfg.get_value("meta", "processed", 0)), 0, 1000000000)
	var saved: Variant = cfg.get_value("meta", "modules", {})
	if saved is Dictionary:
		for key in Levels.MOD_NAMES_RU:
			if saved.has(key):
				data["modules"][key] = clampi(_coerce_int(saved[key]), 0, Levels.REPAIR_SPAN)
	var lessons: Variant = cfg.get_value("meta", "lessons", {})
	if lessons is Dictionary:
		for key in Levels.MOD_NAMES_RU:
			if _coerce_bool(lessons.get(key, false)):
				data["lessons"][key] = true
	data["stats"] = _read_stats(cfg.get_value("meta", "stats", {}))


# Запись секции [meta] в ConfigFile (вызывающий делает cfg.save).
# ВАЖНО: settings_io обязан вызвать cfg.erase_section("meta") до этого —
# иначе ключи старого формата переживут смену формата (cfg.load подгружает файл).
func save_to_cfg(cfg: ConfigFile) -> void:
	cfg.set_value("meta", "save_version", SAVE_VERSION)
	cfg.set_value("meta", "boot_done", bool(data["boot_done"]))
	var cleared: Array = data["levels_cleared"]
	for i in cleared.size():
		cfg.set_value("meta", "cleared_%d" % i, bool(cleared[i]))
	cfg.set_value("meta", "processed", data["processed"])
	cfg.set_value("meta", "lessons", data["lessons"].duplicate())
	cfg.set_value("meta", "modules", data["modules"].duplicate())
	cfg.set_value("meta", "stats", (data["stats"] as Dictionary).duplicate(true))


# Статистика из конфига: только известные индексы уровней, только целые
# неотрицательные значения; мусор и чужие ключи отбрасываются.
func _read_stats(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (raw is Dictionary):
		return out
	var src: Dictionary = raw as Dictionary
	for level in range(Levels.LEVELS.size()):
		var entry_raw: Variant = src.get(str(level), null)
		if not (entry_raw is Dictionary):
			continue
		var src_entry: Dictionary = entry_raw as Dictionary
		var entry: Dictionary = _default_stats_entry()
		for field: String in _STATS_FIELDS:
			entry[field] = maxi(0, _coerce_int(src_entry.get(field, 0)))
		out[str(level)] = entry
	return out


# Variant -> bool без рантайм-ошибки на строковом мусоре: bool("текст") в
# GDScript 4 — это «Nonexistent 'bool' constructor» (поймано v2-зондом). Строки
# трактуются белым списком: правка конфига руками не должна отмечать уровень
# пройденным из-за любого непустого значения («х», «да?», опечатки).
static func _coerce_bool(v: Variant) -> bool:
	match typeof(v):
		TYPE_BOOL:
			return v
		TYPE_INT:
			return v != 0
		TYPE_FLOAT:
			return v != 0.0
		TYPE_STRING:
			return String(v).to_lower() in ["true", "1", "yes"]
		_:
			return false


# Variant -> int без рантайм-ошибок на мусоре из правного вручную конфига
# (int({})/int([]) — это SCRIPT ERROR, поэтому по типам).
static func _coerce_int(v: Variant) -> int:
	match typeof(v):
		TYPE_INT:
			return v
		TYPE_FLOAT:
			return int(v)
		TYPE_BOOL:
			return 1 if v else 0
		TYPE_STRING:
			return int(v)  # "12" -> 12; "мусор" -> 0 (Godot не бросает)
		_:
			return 0


func profile() -> Dictionary:
	return Levels.recovery_profile(data["processed"], data["modules"])


func recover(level: int, score: int) -> void:
	if level < Levels.FIRST_PLAYABLE or level >= Levels.LEVELS.size():
		return
	var count := clampi(score, 0, Levels.target(level))
	data["processed"] = mini(1000000000, int(data["processed"]) + count)
	var modules: Dictionary = data["modules"]
	var gates := Levels.mods(level)
	for key in Levels.MOD_NAMES_RU:
		# Once discovered, all later answers count, including earlier
		# segments on a retry. Never credit answers before first discovery.
		var start := 0 if modules.has(key) else int(gates.get(key, count + 1))
		if count >= start:
			modules[key] = mini(Levels.REPAIR_SPAN, int(modules.get(key, 0)) + count - start)

