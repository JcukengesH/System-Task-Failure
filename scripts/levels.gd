class_name Levels
extends RefCounted
# Каталог данных новой уровневой прогрессии: цели, таймеры, пороги
# модификаторов, восстановление. Единственный источник правды по этим
# числам (аналог Meta для старой меты). Числа и правила — из
# docs/level_balance.md (утверждён 28.11.2026).
# Файл этапа 1 рефакторинга; интегрирован в забег на этапе 2 (SessionRules/
# TaskGen/SessionPresentation читают только этот каталог).
# Заменил SessionPresentation.MOD_FLASH_NAMES и TaskGen.MOD_THRESHOLDS
# (имена модов ниже — тот же контракт ключей, что mods в генераторе).

# Цель Boot: 25 очков, без таймера, проигрыш невозможен (level_balance.md §1, doc).
const BOOT_TARGET := 25

# Первый играбельный уровень: индекс 0 — Boot (обучение, в забег не входит;
# level_balance.md §1). Единая точка отсчёта для MetaStore.first_uncleared_level
# и SessionRules.FIRST_PLAYABLE_LEVEL.
const FIRST_PLAYABLE := 1


# Уровни прогрессии; индекс элемента = номер уровня (0 = Boot).
# Поля: id — машинный идентификатор; title — баннерное имя;
# target — очков до победы; time_limit — секунд, 0.0 = без таймера (только Boot);
# no_lose — ошибки не фатальны и не вычитают время (только Boot, §1 doc);
# unlocks — пост-победный экран-заглушка (§6 п.5, этап 4б);
# mods — {ключ мода: порог включения в очках}.
# Ключи модов — контракт для TaskGen, ровно эти имена.
# Пороги L2–L4 — черновик (level_balance.md §6a п.1): L2 — 33%/66% от цели,
# L3 и L4 — равные трети (25%/50%/75%), округление вверх. Утвердить после прогонов.
const LEVELS: Array[Dictionary] = [
	{
		"id": "boot", "title": "BOOT", "target": BOOT_TARGET, "time_limit": 0.0,
		# Обучение: модификаторов нет, проигрыш невозможен (§1, doc).
		"no_lose": true,
		"mods": {},
	},
	{
		"id": "l1", "title": "MAIN SYSTEM", "target": 100, "time_limit": 100.0,
		# Таймер 28.11 (3-я партия): замер владельца 81 с чистого прохода + ~25% буфер.
		# Пороги doc: 33 и 66 очков = 33%/66% цели (level_balance.md §1).
		"mods": {"randomQuadrant": 33, "flip": 66},
	},
	{
		"id": "l2", "title": "FILE SYSTEM", "target": 160, "time_limit": 220.0,
		# Таймер 28.11 (3-я партия): замер 180 с + ~22% буфер.
		# Черновик 33%/66% от цели (в документе порогов нет).
		# unlocks — пост-победный экран (§6 п.5: показ сразу после победы,
		# затем пункт главного меню навсегда).
		"unlocks": "LOG.TXT",
		"mods": {"inverse": 53, "garbage": 106},
	},
	{
		"id": "l3", "title": "EXECUTABLES", "target": 210, "time_limit": 310.0,
		# Таймер 28.11 (3-я партия): замер 250 с + ~24% буфер.
		# Черновик равные трети 25%/50%/75% от цели.
		"unlocks": "SYSTEM CHECK",
		"mods": {"double": 53, "reroll": 105, "fade": 158},
	},
	{
		"id": "l4", "title": "SYSTEM TASK", "target": 300, "time_limit": 400.0,
		# Таймер 28.11 (3-я партия): замер 320 с + ~25% буфер.
		# Черновик равные трети 25%/50%/75% от цели.
		"unlocks": "STRESS TEST",
		"mods": {"shift": 75, "split": 150, "common": 225},
	},
]

# Баннерные имена модификаторов — вспыхивают на весь экран при включении
# (тот же приём, что старые MOD_FLASH_NAMES в session_presentation.gd).
const MOD_NAMES_RU := {
	"randomQuadrant": "ПОРЯДОК-",
	"flip": "ПЕРЕВОРОТ+",
	"inverse": "ИНВЕРСИЯ+",
	"garbage": "ПОМЕХИ+",
	"double": "ДУБЛЬ+",
	"reroll": "РЕРОЛ+",
	"fade": "ЗАТУХАНИЕ+",
	"shift": "СМЕЩЕНИЕ+",
	"split": "РАЗДЕЛЕНИЕ+",
	"common": "ОБЩЕЕ+",
}

# Краткие правила модов для будущего log.txt. Формулировки —
# level_balance.md §1a и старая страница 2 HELP (help_screen.gd).
const MOD_DESCRIPTIONS := {
	"randomQuadrant": "Задание появляется в случайном углу поля.",
	"flip": "Знак перевёрнут — на правильный ответ не влияет.",
	"inverse": "Жирный символ инвертирует ответ: 1<->2. На одном символе исключён с СМЕЩЕНИЕ+.",
	"garbage": "В задании мусор «@ # $ %» — НИЧЕГО не нажимай, пережди.",
	"double": "Дублирует судимый знак: сверху буква+буква, снизу цифра+цифра. Судится знак на его обычном месте.",
	"reroll": "На части символов (шанс) раз в 1–1,75 с буква или цифра заменяется другой; ответ — по содержимому на момент нажатия; сразу после смены засчитывается и предыдущий знак.",
	"fade": "Часть символов (шанс) плавно гаснет за 1,5–2,5 с; отвечать можно по памяти, пока слот активен.",
	"shift": "На части символов (шанс) красным делается ровно один знак — ответ по выделенному, без инверсии. Исключён с ИНВЕРСИЯ+.",
	"split": "Буква и цифра разнесены по разным квадрантам: набор согласован (гласная+чётная или согласная+нечётная), отвечать можно по любой части — кнопка одна.",
	"common": "Три символа в квадранте; набор валиден, когда ровно один признак однороден, а второй различается хотя бы в одном символе. Ответ — по однородному признаку.",
}


# ---------- Шансы применения модов (переезжают в этот каталог) ----------

# Шанс подкинуть случайный угол при включённом ПОРЯДОК-
# (потребитель: SessionRules._random_quadrant_next).
const RANDOM_QUAD_CHANCE := 0.3
# Частота эффекта переворота к буквам при включённом ПЕРЕВОРОТ+
# (потребитель: SessionPresentation.show_item, ветка flip).
const LETTERS_FX_CHANCE := 0.25
# Шанс вставить мусорный символ при включённом ПОМЕХИ+
# (потребитель: TaskGen.generate_level_item).
const GARBAGE_CHANCE := 0.15
# Шанс «красного» знака (ИНВЕРСИЯ+) на символе
# (потребитель: TaskGen.generate_level_item). Спец-моды L4 с 3-й партии
# тоже вероятностные — см. SHIFT/SPLIT/COMMON_CHANCE ниже (§6a п.9).
const RED_CHANCE := 0.2
# Шанс удвоить судимый знак при активном ДУБЛЬ+ — черновик (в §1a doc частота
# не задана: «символ может быть»; утвердить прогонами, level_balance.md §6a п.8).
const DOUBLE_CHANCE := 0.5
# Полное затухание символа, сек (level_balance.md §1a, doc).
const FADE_DURATION := 1.5
# Шанс ЗАГАДАТЬ затухание на символ при активном ЗАТУХАНИЕ+ (решение
# владельца 28.11, 3-я партия: раньше гас каждый символ после порога —
# «слишком часто»). Бросок в TaskGen.generate_level_item (поле is_fade),
# читает SessionPresentation.show_item. Символ под РЕРОЛ+ не затухает
# (гард в генераторе, приоритет реролла). Черновик 0.35 — утвердить
# прогонами, level_balance.md §6a п.8.
const FADE_CHANCE := 0.35
# Период замены буквы/цифры в РЕРОЛ+, сек (level_balance.md §1a).
const REROLL_PERIOD := 1.0
# Шанс ЗАГАДАТЬ реролл на символ при активном РЕРОЛ+ (решение владельца
# 28.11, вторая партия: мод как прочие — не на каждом символе). Бросок в
# TaskGen.generate_level_item (поле is_reroll), читает SessionRules.
# Черновик 0.25 (порядок RED_CHANCE/GARBAGE_CHANCE) — утвердить прогонами,
# level_balance.md §6a.
const REROLL_CHANCE := 0.25
# «Местное время койота» РЕРОЛ+, сек (решение владельца 28.11): ещё столько
# времени после смены знака принимается ответ по ПРЕДЫДУЩему знаку.
const REROLL_COYOTE := 0.3
# Шанс каждого спец-мода L4 на символ (решение владельца 28.11, 3-я партия:
# СМЕЩЕНИЕ+ срабатывало на каждом символе от порога — теперь мод как прочие,
# бросок у каждого свой, consumers в TaskGen._l4_special; при совпадении
# нескольких выпавших — равномерный выбор одного, «ровно один спец на
# символ» сохранён). Черновики (порядок RED/GARBAGE_CHANCE) — утвердить
# прогонами, level_balance.md §6a п.9.
const SHIFT_CHANCE := 0.25
const SPLIT_CHANCE := 0.2
const COMMON_CHANCE := 0.2


# ---------- Доступ ----------

# Уровень по индексу (0 = Boot). При выходе за границы — {} + предупреждение.
static func level(i: int) -> Dictionary:
	if i < 0 or i >= LEVELS.size():
		push_warning("Levels.level: индекс %d вне диапазона 0..%d" % [i, LEVELS.size() - 1])
		return {}
	return LEVELS[i]


# Цель уровня в очках (0 при некорректном индексе).
static func target(i: int) -> int:
	return int(level(i).get("target", 0))


# Названия играбельных уровней (без Boot, порядок каталога) — витрина
# катсцен и подсказок. PackedStringArray: сборка без конкатенаций (§10.5).
static func playable_titles() -> PackedStringArray:
	var out := PackedStringArray()
	for i in range(1, LEVELS.size()):
		out.append(String(LEVELS[i].get("title", "L%d" % i)))
	return out


# Лимит уровня в секундах; 0.0 = без таймера (только Boot).
static func time_limit(i: int) -> float:
	return float(level(i).get("time_limit", 0.0))


# Ошибки уровня не фатальны и не вычитают время (обучение Boot, §1).
static func no_lose(i: int) -> bool:
	return bool(level(i).get("no_lose", false))


# Пост-победный экран уровня («LOG.TXT»/«SYSTEM CHECK»/«STRESS TEST»),
# "" — экран не полагается. Значение = пункт меню; действие — то же в нижнем
# регистре (main_menu._confirm to_lower, контракт _on_menu_action).
static func unlocks_for(i: int) -> String:
	return String(level(i).get("unlocks", ""))


# Пороги модов уровня: {ключ мода: очки}. НАКОПИТЕЛЬНО (решение владельца
# 28.11, level_balance.md §1a): на уровне i действуют моды всех пройденных
# уровней со старта (порог 0) плюс свои — с каталожными порогами. Пустой
# словарь при некорректном индексе.
static func mods(i: int) -> Dictionary:
	if i < 0 or i >= LEVELS.size():
		push_warning("Levels.mods: индекс %d вне диапазона 0..%d" % [i, LEVELS.size() - 1])
		return {}
	var out := {}
	# Boot (0) модов не имеет; перебираем уровни FIRST_PLAYABLE..i.
	for j in range(FIRST_PLAYABLE, i + 1):
		var thresholds: Dictionary = level(j).get("mods", {}) as Dictionary
		for key in thresholds:
			# Наследованный порог — 0 (с старта); свои пороги последнего
			# уровня не затираются (ключ в каталоге уникален, перезапись —
			# только страховка от будущего дубля).
			out[key] = 0 if j < i else int(thresholds[key])
	return out


# Frozen for the duration of a run. Missing modules have no effect.
const REPAIR_SPAN := 400
const CORE_SPAN := 900
const BASE_INTEGRITY := 30
const MIN_FACTOR := {
	"randomQuadrant": 0.5, "flip": 0.5, "inverse": 0.4,
	"double": 0.5, "shift": 0.6, "split": 0.6, "common": 0.6,
}

static func recovery_profile(processed: int, modules: Dictionary) -> Dictionary:
	var core := clampf(float(processed) / CORE_SPAN, 0.0, 1.0)
	var profile := {"integrity": BASE_INTEGRITY + floori(core * (100 - BASE_INTEGRITY))}
	for key in MOD_NAMES_RU:
		var ratio := clampf(float(modules.get(key, 0)) / REPAIR_SPAN, 0.0, 1.0)
		match key:
			"garbage": profile[key] = lerpf(0.75, 0.45, ratio)
			"fade": profile[key] = lerpf(FADE_DURATION, 2.5, ratio)
			"reroll":
				profile[key] = lerpf(REROLL_PERIOD, 1.75, ratio)
				profile["grace"] = lerpf(REROLL_COYOTE, 0.50, ratio)
			_: profile[key] = lerpf(1.0, float(MIN_FACTOR[key]), ratio)
	return profile


static func damage(item: Dictionary) -> int:
	# A compound fault costs less, without stacking discounts.
	if item.get("type") == "garbage":
		return 25
	for flag in ["isRed", "flipped", "is_double", "is_reroll", "is_fade", "is_common", "is_split"]:
		if item.get(flag, false):
			return 20
	return 20 if int(item.get("shift_mark", -1)) >= 0 else 35

