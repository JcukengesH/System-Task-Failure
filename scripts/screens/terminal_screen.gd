class_name TerminalScreen
extends Control

# Названия уровней катсцены берут из Levels (играбельные, без Boot):
# единый источник правды — каталог, а не экран (см. levels.gd).
static func level_names() -> PackedStringArray:
	return Levels.playable_titles()
var _vbox: VBoxContainer
var _lines: VBoxContainer
var _sections: BoxContainer
var _font: Font
var _cursor_on: bool = true
var _cursor_timer: Timer
var _cursor_rect: ColorRect
var _cursor_lbl: Label
var _plate_rect: ColorRect
var _plate_lbl: Label
var _plate_w: float = 0.0
var _cursor_cell: float = 0.0
var _cursor_text_w: float = 0.0
var _cursor_h: float = 0.0

# Учитываем скругление ЭЛТ и место для курсора за последним знаком.
const PAGE_AREA := Vector2(0.90, 0.90)
const PANEL_AREA := Vector2(0.72, 0.52)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 4)
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vbox)
	_lines = _vbox
	_vbox.minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)

	# Мигающий «курсор» меню (~0.45 с — стандарт терминальной частоты).
	_cursor_timer = Timer.new()
	_cursor_timer.wait_time = 0.45
	_cursor_timer.autostart = true
	_cursor_timer.timeout.connect(_on_cursor_blink)
	add_child(_cursor_timer)


func _process(_delta: float) -> void:
	# Первый кадр после show: rect'ы лейблов ещё нулевые — плашка и курсор
	# доезжают до строки, как только layout их посчитает.
	if _plate_rect != null and _plate_rect.visible:
		_position_plate()
	if _cursor_rect != null and _cursor_rect.visible:
		_position_cursor()


# Экраны с меню переопределяют: перекрашивают строку с курсором.
func _on_cursor_blink() -> void:
	_cursor_on = not _cursor_on


# Инверсная видеопара для выбранного пункта (VGA-стиль): белая плашка,
# чёрный текст. Плашка — отдельный нод под строками: stylebox-маргины
# давали плашку уже, чем её прямоугольник, и курсор «выезжал» за край.
# cursor = true резервирует справа ячейку под блочный курсор set_cursor_at.
# off_color — обычный цвет неактивных строк.
func set_inverted(lbl: Label, on: bool,
		off_color: Color = Color(0.7, 0.7, 0.7), cursor: bool = false) -> void:
	# Плашка должна быть по ширине текста, а не на всю строку VBox.
	lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lbl.remove_theme_stylebox_override("normal")
	if on:
		lbl.add_theme_color_override("font_color", Color.BLACK)
		_update_plate(lbl, cursor)
	else:
		lbl.add_theme_color_override("font_color", off_color)
		# Снять плашку может только её строка — иначе цикл _update_selection
		# гасил бы её «невыбранными» строками, идущими после выбранной.
		if _plate_lbl == lbl:
			_plate_lbl = null
			if _plate_rect != null and is_instance_valid(_plate_rect):
				_plate_rect.visible = false


func _update_plate(lbl: Label, cursor: bool) -> void:
	if _plate_rect == null or not is_instance_valid(_plate_rect):
		_plate_rect = ColorRect.new()
		_plate_rect.name = "SelectionPlate"
		_plate_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_plate_rect.visible = false
		add_child(_plate_rect)
		# Под контейнером с текстом, над чёрным фоном.
		move_child(_plate_rect, 1)
	_plate_lbl = lbl
	var fs: int = lbl.get_theme_font_size("font_size")
	var font: Font = lbl.get_theme_font("font")
	if font == null:
		font = ThemeDB.fallback_font
	var w: float = font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0
	if cursor:
		w += 2.0 + font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_plate_w = w
	_plate_rect.visible = true
	_plate_rect.color = Color.WHITE
	_position_plate()


# Плашка/курсор «едут» за строкой: в первый кадр после add_line rect лейбла
# ещё нулевой, поэтому позиция пересчитывается каждый кадр (_process).
func _position_plate() -> void:
	if _plate_lbl == null or not is_instance_valid(_plate_lbl):
		return
	var r: Rect2 = _plate_lbl.get_global_rect()
	if r.size.x <= 0.0:
		return
	_plate_rect.size = Vector2(_plate_w * _vbox.scale.x, r.size.y)
	_plate_rect.global_position = Vector2(r.position.x - 4.0 * _vbox.scale.x, r.position.y)


# Ширина моноширинной ячейки в размере шрифта лейбла.
func _cell_width(lbl: Label) -> float:
	return _local_cell_width(lbl) * _vbox.scale.x


func _local_cell_width(lbl: Label) -> float:
	var fs: int = lbl.get_theme_font_size("font_size")
	var font: Font = lbl.get_theme_font("font")
	if font == null:
		font = ThemeDB.fallback_font
	return font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


# Блочный курсор — отдельный нод поверх конца выбранной строки. Раньше
# «█» вставлялся в текст: глиф был меньше плашки выделения, а при мигании
# строка дёргалась (фидбек). Теперь текст не меняется, блок рисуется
# точного размера в ячейку шрифта и по высоте совпадает с плашкой.
func set_cursor_at(lbl: Label, on: bool) -> void:
	if _cursor_rect == null or not is_instance_valid(_cursor_rect):
		_cursor_rect = ColorRect.new()
		_cursor_rect.name = "BlockCursor"
		_cursor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cursor_rect.visible = false
		add_child(_cursor_rect)
	if not on or lbl == null or not is_instance_valid(lbl) or not lbl.visible:
		# Скрыть может только та строка, которой курсор сейчас принадлежит:
		# иначе цикл _update_selection прячет блок «невыбранными» строками.
		if _cursor_lbl == lbl:
			_cursor_lbl = null
			_cursor_rect.visible = false
		return
	_cursor_lbl = lbl
	var fs: int = lbl.get_theme_font_size("font_size")
	var font: Font = lbl.get_theme_font("font")
	if font == null:
		font = ThemeDB.fallback_font
	_cursor_cell = font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_cursor_text_w = font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_cursor_h = font.get_height(fs)
	_cursor_rect.visible = true
	# На плашке выделения курсор чёрный, на голом фоне — цветом текста.
	if _plate_lbl == lbl:
		_cursor_rect.color = Color.BLACK
	else:
		_cursor_rect.color = lbl.get_theme_color("font_color")
	_position_cursor()


func _position_cursor() -> void:
	if _cursor_lbl == null or not is_instance_valid(_cursor_lbl):
		return
	var r: Rect2 = _cursor_lbl.get_global_rect()
	if r.size.x <= 0.0 and _cursor_text_w > 0.0:
		return
	_cursor_rect.size = Vector2(_cursor_cell, _cursor_h) * _vbox.scale
	# Текст без stylebox-маргинов начинается ровно с границы лейбла.
	_cursor_rect.global_position = Vector2(
		r.position.x + (_cursor_text_w + 1.0) * _vbox.scale.x,
		r.position.y + (r.size.y - _cursor_rect.size.y) * 0.5)


func set_terminal_font(font: Font) -> void:
	_font = font


func add_line(text: String, color: Color = Color.WHITE, font_size: int = 20) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", font_size)
	if _font:
		lbl.add_theme_font_override("font", _font)
	_lines.add_child(lbl)
	return lbl


func clear_all() -> void:
	_lines = _vbox
	_sections = null
	_plate_lbl = null
	_cursor_lbl = null
	if _plate_rect:
		_plate_rect.hide()
	if _cursor_rect:
		_cursor_rect.hide()
	for c in _vbox.get_children():
		c.queue_free()


func type_lines(lines: Array, delay: float = 0.12) -> void:
	for line in lines:
		if not is_inside_tree():
			return
		var text: String
		var color: Color = Color.WHITE
		var fs: int = 20
		if typeof(line) == TYPE_DICTIONARY:
			text = str(line.get("text", ""))
			color = line.get("color", Color.WHITE)
			fs = line.get("size", 20)
		else:
			text = str(line)
		add_line(text, color, fs)
		await get_tree().create_timer(delay).timeout


func clear_animated(delay: float = 0.04) -> void:
	# Курсорная мигалка не должна заглянуть в освобождаемые строки.
	if _cursor_timer:
		_cursor_timer.stop()
	if _cursor_rect != null and is_instance_valid(_cursor_rect):
		_cursor_rect.visible = false
	_cursor_lbl = null
	if _plate_rect != null and is_instance_valid(_plate_rect):
		_plate_rect.visible = false
	_plate_lbl = null
	var kids := _vbox.find_children("*", "Label", true, false)
	for c in kids:
		if not is_inside_tree():
			return
		if is_instance_valid(c):
			c.queue_free()
		await get_tree().create_timer(delay).timeout
	# Остались в дереве — возобновляем мигание (для экранов, что чистятся
	# и перестраиваются, а не умирают; у мёртвых экранах _exit_tree уже стопнул).
	if is_inside_tree() and _cursor_timer:
		_cursor_timer.start()


# «Мгновенная» версия clear_animated — для навигационных выходов экранов.
# Анимированная очистка создавала мёртвое окно 0.3..0.6 с, в котором экран
# съедал повторные нажатия (_locked), и игрок воспринимал это как «клавиша
# не сработала». По STYLE.md анимации дискретны: страницы переключаются сразу.
func clear_instant() -> void:
	if _cursor_timer:
		_cursor_timer.stop()
	clear_all()


func _exit_tree() -> void:
	# Экран уходит из дерева (queue_free у экрана) — гасим таймер, иначе
	# последний timeout может ударить по уже freed-лейблам (_update_selection).
	if _cursor_timer:
		_cursor_timer.stop()


# В POST и катсценах резервируем место под конечную страницу, чтобы при
# печати и стирании строк начало вывода оставалось неподвижным.
func reserve_page(columns: int, rows: int) -> void:
	_lines.custom_minimum_size = _text_size(Vector2i(columns, rows))


func _text_size(cells: Vector2i) -> Vector2:
	var font: Font = _font if _font else ThemeDB.fallback_font
	var cell := font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
	var step := cell.y + _vbox.get_theme_constant("separation")
	return Vector2(cell.x * cells.x, step * cells.y)


# На широком экране две части длинной страницы можно читать рядом.
# Выбираем вариант с более крупным текстом по размерам обеих частей.
func begin_sections(first := Vector2i.ZERO, second := Vector2i.ZERO) -> void:
	_sections = BoxContainer.new()
	_vbox.add_child(_sections)
	for cells: Vector2i in [first, second]:
		var section := VBoxContainer.new()
		section.custom_minimum_size = _text_size(cells)
		section.add_theme_constant_override("separation", _vbox.get_theme_constant("separation"))
		_sections.add_child(section)
	_lines = _sections.get_child(0) as VBoxContainer


func next_section() -> void:
	_lines = _sections.get_child(1) as VBoxContainer


func _arrange_sections() -> void:
	var a: Vector2 = _sections.get_child(0).get_combined_minimum_size()
	var b: Vector2 = _sections.get_child(1).get_combined_minimum_size()
	var vp := get_viewport_rect().size
	if minf(a.x, b.x) <= 0.0 or vp.y <= 0.0:
		return
	var gap := 48
	var line_gap := _vbox.get_theme_constant("separation")
	var across := minf(vp.x / (a.x + b.x + gap), vp.y / maxf(a.y, b.y))
	var down := minf(vp.x / maxf(a.x, b.x), vp.y / (a.y + b.y + line_gap))
	var vertical := down >= across
	if not _sections.has_theme_constant_override("separation") or _sections.vertical != vertical:
		_sections.vertical = vertical
		_sections.add_theme_constant_override("separation", line_gap if vertical else gap)


func _fit() -> void:
	if is_inside_tree():
		if _sections:
			_arrange_sections()
		_center_content(_vbox, PAGE_AREA)


# У диалога и F3 свой родитель. Пересчитываем размеры и при первом
# открытии скрытой панели, когда стали известны размеры кнопок.
static func fit_panel(panel: Control) -> void:
	var viewport := panel.get_viewport()
	var fit := func() -> void: _center_content(panel, PANEL_AREA)
	panel.minimum_size_changed.connect(fit)
	panel.visibility_changed.connect(fit)
	viewport.size_changed.connect(fit)
	panel.tree_exiting.connect(func() -> void: viewport.size_changed.disconnect(fit))
	fit.call()


static func _center_content(content: Control, area: Vector2) -> void:
	if not content.is_visible_in_tree():
		return
	var vp := content.get_viewport_rect().size
	var need := content.get_combined_minimum_size()
	if need.x <= 0.0 or need.y <= 0.0 or vp.x <= 0.0 or vp.y <= 0.0:
		return
	# Масштабируем весь блок от исходных метрик, включая интервалы и колонки.
	var ratios := vp * area / need
	content.size = need
	content.scale = Vector2.ONE * minf(ratios.x, ratios.y)
	content.position = ((vp - need * content.scale) * 0.5).round()
