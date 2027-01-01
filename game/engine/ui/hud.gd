class_name Hud extends CanvasLayer
## Everything drawn over the world: bars, hotbar, messages, goals, and the bag, pause and death screens.

const INK := Color("f4efe2")
const SOFT := Color("b9b6a8")
const GOOD := Color("8fd16a")
const BAD := Color("ff8a6b")
const GOLD := Color("ffce5c")
const PANEL := Color(0.07, 0.10, 0.12, 0.78)

var game: Game
var menu := "" ## "", "bag", "pause" or "dead"
var icons := {}
var craft_buttons := {}
var bag_buttons := {}
var root := Control.new()
var screens := {}
var wake_button: Button
var resume_button: Button
var quit_button: Button
var level_buttons: Array[Button] = []
var _wet := ColorRect.new()
var _red := ColorRect.new()
var _black := ColorRect.new()
var _play := Control.new()
var _bars := {}
var _slots: Array[Dictionary] = []
var _prompt: Label
var _holding: Label
var _clock: Label
var _warmth: Label
var _messages := VBoxContainer.new()
var _goals := VBoxContainer.new()
var _pack_box: PanelContainer
var _pack_text: Label
var _pack_arrow := Polygon2D.new()
var _load_box := ColorRect.new()
var _load_text: Label
var _death_text: Label
var _grid: GridContainer
var _about_name: Label
var _about: Label
var _eat_button: Button
var _cards := {}
var _chosen := ""
var _shown := ""

func setup(g: Game) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	for r: Array in [[_wet, Color(0.02, 0.30, 0.36, 0.28)], [_red, Color(0.8, 0.05, 0.02, 0.0)]]:
		_full(r[0], root)
		r[0].color = r[1]
	_wet.visible = false
	_full(_play, root)
	_make_play()
	_make_bag()
	_make_pause()
	_make_death()
	_black.color = Color(0, 0, 0, 0)
	_full(_black, root)
	_load_box.color = Color("10242b")
	_full(_load_box, root)
	var v := _center(_load_box)
	v.add_child(_label("Dino Space Game", 44, GOLD))
	_load_text = _label("", 22)
	v.add_child(_load_text)
	for l: Label in v.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	open("")
	_make_icons()

# ---------------------------------------------------------------- building blocks

func _full(c: Control, parent: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)

func _box(color: Color, edge := Color(1, 1, 1, 0.10), pad := 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(9)
	s.set_border_width_all(1)
	s.border_color = edge
	s.set_content_margin_all(pad)
	return s

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", _box(PANEL))
	for s: Array in [["normal", "28454c"], ["hover", "366069"], ["pressed", "1d3238"], ["disabled", "1a2528"]]:
		t.set_stylebox(s[0], "Button", _box(Color(s[1]), Color(1, 1, 1, 0.16), 8.0))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("7d8585"))
	return t

func _label(text: String, size := 17, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Text straight on top of the world needs an outline to stay readable.
func _outlined(l: Label) -> Label:
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.06, 0.85))
	return l

func _wrapped(text: String, width: float, size := 15, color := SOFT) -> Label:
	var l := _label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

func _button(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE # so Space and Tab stay game keys
	b.pressed.connect(act)
	return b

func _picture(size: float) -> TextureRect:
	var p := TextureRect.new()
	p.custom_minimum_size = Vector2(size, size)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _center(parent: Control) -> VBoxContainer:
	var c := CenterContainer.new()
	_full(c, parent)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	c.add_child(v)
	return v

func _pin(c: Control, preset: Control.LayoutPreset, grow_x: Control.GrowDirection, grow_y: Control.GrowDirection, offset: Vector2) -> void:
	_play.add_child(c)
	c.set_anchors_preset(preset)
	c.grow_horizontal = grow_x
	c.grow_vertical = grow_y
	c.offset_left = offset.x
	c.offset_right = offset.x
	c.offset_top = offset.y
	c.offset_bottom = offset.y

func _screen(id: String, dim: float) -> VBoxContainer:
	var back := ColorRect.new()
	back.color = Color(0.02, 0.04, 0.05, dim)
	_full(back, root)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := _center(back)
	screens[id] = back
	return v

# ---------------------------------------------------------------- while playing

func _make_play() -> void:
	var dot := Control.new()
	_full(dot, _play)
	dot.draw.connect(func() -> void:
		var c := dot.size * 0.5
		dot.draw_circle(c, 4.0, Color(0, 0, 0, 0.45))
		dot.draw_circle(c, 2.5, Color(1, 1, 1, 0.9)))
	dot.resized.connect(dot.queue_redraw)
	_prompt = _outlined(_label("", 20))
	_pin(_prompt, Control.PRESET_CENTER, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_END, Vector2(0, 34))

	var top := PanelContainer.new()
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	_clock = _label("Day 1   08:00", 18)
	_warmth = _label("", 15, SOFT)
	tv.add_child(_clock)
	tv.add_child(_warmth)
	top.add_child(tv)
	_pin(top, Control.PRESET_TOP_LEFT, Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_END, Vector2(16, 16))

	var gp := PanelContainer.new()
	_goals.add_theme_constant_override("separation", 3)
	gp.add_child(_goals)
	_pin(gp, Control.PRESET_TOP_RIGHT, Control.GROW_DIRECTION_BEGIN, Control.GROW_DIRECTION_END, Vector2(-16, 16))

	_pack_box = PanelContainer.new()
	var ph := HBoxContainer.new()
	var spot := Control.new()
	spot.custom_minimum_size = Vector2(26, 26)
	_pack_arrow.polygon = PackedVector2Array([Vector2(0, -12), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)])
	_pack_arrow.color = GOLD
	_pack_arrow.position = Vector2(13, 13)
	spot.add_child(_pack_arrow)
	ph.add_child(spot)
	_pack_text = _label("", 18)
	ph.add_child(_pack_text)
	_pack_box.add_child(ph)
	_pin(_pack_box, Control.PRESET_CENTER_TOP, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_END, Vector2(0, 16))

	var bp := PanelContainer.new()
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 5)
	bp.add_child(bv)
	for b: Array in [["health", "Health", "d8503f"], ["stamina", "Stamina", "e0b53c"], ["food", "Food", "c9803a"], ["water", "Water", "3f9fd0"]]:
		var row := HBoxContainer.new()
		var l := _label(b[1], 15)
		l.custom_minimum_size.x = 66
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(170, 18)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.12), 0.0))
		bar.add_theme_stylebox_override("fill", _box(Color(b[2]), Color(1, 1, 1, 0.15), 0.0))
		row.add_child(bar)
		var n := _label("100", 15)
		n.custom_minimum_size.x = 30
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(n)
		bv.add_child(row)
		_bars[b[0]] = [bar, n]
	_pin(bp, Control.PRESET_BOTTOM_LEFT, Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN, Vector2(16, -16))

	_messages.add_theme_constant_override("separation", 2)
	_messages.alignment = BoxContainer.ALIGNMENT_END
	_pin(_messages, Control.PRESET_BOTTOM_LEFT, Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN, Vector2(20, -160))

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	_holding = _outlined(_label("", 16))
	_holding.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(_holding)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	hv.add_child(hb)
	for i in Player.HOTBAR.size():
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(76, 76)
		var pic := _picture(56)
		p.add_child(pic)
		var key := _outlined(_label(str(i + 1), 14, SOFT))
		key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		p.add_child(key)
		var n := _outlined(_label("", 15))
		n.size_flags_horizontal = Control.SIZE_SHRINK_END
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		p.add_child(n)
		hb.add_child(p)
		_slots.append({"box": p, "pic": pic, "count": n})
	_pin(hv, Control.PRESET_CENTER_BOTTOM, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN, Vector2(0, -16))
	goals_changed()

func goals_changed() -> void:
	for c in _goals.get_children():
		_goals.remove_child(c)
		c.queue_free()
	var next: Dictionary = {}
	for g: Dictionary in Db.goals:
		if not game.done.has(g.id):
			next = g
			break
	_goals.get_parent().visible = not next.is_empty()
	_goals.add_child(_label("First steps", 18, GOLD))
	for g: Dictionary in Db.goals:
		var row := HBoxContainer.new()
		var ok: bool = game.done.has(g.id)
		var tick := Control.new()
		tick.custom_minimum_size = Vector2(18, 18)
		tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tick.draw.connect(func() -> void:
			tick.draw_rect(Rect2(2, 2, 14, 14), GOOD if ok else SOFT, false, 1.5)
			if ok:
				tick.draw_polyline(PackedVector2Array([Vector2(5, 9), Vector2(8, 13), Vector2(14, 4)]), GOOD, 2.5))
		row.add_child(tick)
		row.add_child(_label(g.name, 16, GOOD if ok else (INK if g == next else SOFT)))
		_goals.add_child(row)
		if g == next:
			var how := _wrapped(g.how, 270, 15, Color("d8d3c2"))
			var m := MarginContainer.new()
			m.add_theme_constant_override("margin_left", 22)
			m.add_child(how)
			_goals.add_child(m)
	(_goals.get_parent() as Control).reset_size.call_deferred()

func message(text: String) -> void:
	for l: Label in _messages.get_children():
		if l.get_meta("text") == text:
			l.set_meta("age", 0.0)
			return
	_line(text, text)

func gained(id: String, n: int) -> void:
	var who: String = Db.items[id].name
	for l: Label in _messages.get_children():
		if l.get_meta("text") == "gain " + id:
			n += int(l.get_meta("n"))
			l.set_meta("n", n)
			l.set_meta("age", 0.0)
			l.text = "+%d %s" % [n, who]
			return
	var l := _line("+%d %s" % [n, who], "gain " + id)
	l.set_meta("n", n)
	l.add_theme_color_override("font_color", GOLD)

func _line(text: String, key: String) -> Label:
	var l := _outlined(_label(text, 18))
	l.set_meta("text", key)
	l.set_meta("age", 0.0)
	_messages.add_child(l)
	if _messages.get_child_count() > 7:
		var first := _messages.get_child(0)
		_messages.remove_child(first)
		first.queue_free()
	return l

func flash() -> void:
	_red.color.a = 0.38

func blink() -> void:
	_black.color.a = 1.0
	create_tween().tween_property(_black, "color:a", 0.0, 1.6)

func wet(on: bool) -> void:
	_wet.visible = on

func loading(text: String) -> void:
	_load_box.visible = text != ""
	_load_text.text = text
	_mouse()

# ---------------------------------------------------------------- bag and crafting

func _make_bag() -> void:
	var v := _screen("bag", 0.45)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var left := PanelContainer.new()
	h.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)
	lv.add_child(_label("Your bag", 24, GOLD))
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.custom_minimum_size = Vector2(440, 330)
	lv.add_child(_grid)
	var about := PanelContainer.new()
	about.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.3)))
	about.custom_minimum_size.y = 118
	lv.add_child(about)
	var av := HBoxContainer.new()
	about.add_child(av)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	av.add_child(texts)
	_about_name = _label("", 18)
	_about = _wrapped("", 300)
	texts.add_child(_about_name)
	texts.add_child(_about)
	_eat_button = _button("Eat", func() -> void: game.player.eat(_chosen))
	_eat_button.custom_minimum_size.x = 80
	_eat_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	av.add_child(_eat_button)

	var right := PanelContainer.new()
	h.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	rv.add_child(_label("Make something", 24, GOLD))
	var cards := GridContainer.new()
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 10)
	rv.add_child(cards)
	for id: String in Db.recipes:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.3)))
		cards.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		cv.add_child(head)
		var pic := _picture(104)
		head.add_child(pic)
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", 1)
		head.add_child(hv)
		hv.add_child(_label(Db.items[id].name, 19))
		var costs := {}
		for part: String in Db.recipes[id]:
			costs[part] = _label("", 15)
			hv.add_child(costs[part])
		var text := _wrapped(Db.items[id].about, 250, 14)
		text.custom_minimum_size.y = 84
		cv.add_child(text)
		var b := _button("Make", func() -> void: game.craft(id))
		b.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		cv.add_child(b)
		craft_buttons[id] = b
		_cards[id] = {"pic": pic, "costs": costs}
	var hint := _outlined(_label("Tab or Esc closes this. The world keeps going while you look.", 16))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

func _fill_bag() -> void:
	var bag := game.player.bag
	var now := "%s|%s|%d" % [bag.items, _chosen, icons.size()]
	if now == _shown:
		return
	_shown = now
	if bag.count(_chosen) < 1:
		_chosen = ""
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	bag_buttons.clear()
	for id: String in Db.items: # always the same order
		if bag.count(id) < 1:
			continue
		var b := _button("", func() -> void: _chosen = id)
		b.custom_minimum_size = Vector2(106, 78)
		if id == _chosen:
			b.add_theme_stylebox_override("normal", _box(Color("366069"), GOLD, 8.0))
		var bv := VBoxContainer.new()
		_full(bv, b)
		bv.add_theme_constant_override("separation", 0)
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		var pic := _picture(46)
		pic.texture = icons.get(id)
		bv.add_child(pic)
		var l := _label("%s %d" % [Db.items[id].name, bag.count(id)], 12)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(l)
		_grid.add_child(b)
		bag_buttons[id] = b
	if _chosen != "":
		_about_name.text = Db.items[_chosen].name
		_about.text = Db.items[_chosen].about
	else:
		_about_name.text = "Empty" if bag.items.is_empty() else "Click something to read about it"
		_about.text = "Hit trees, and press E at bushes and loose stones." if bag.items.is_empty() else ""
	_eat_button.visible = _chosen != "" and Db.items[_chosen].has("food")
	for id: String in _cards:
		_cards[id].pic.texture = icons.get(id)
		for part: String in _cards[id].costs:
			var need := int(Db.recipes[id][part])
			var l: Label = _cards[id].costs[part]
			l.text = "%s  %d of %d" % [Db.items[part].name, mini(bag.count(part), need), need]
			l.add_theme_color_override("font_color", GOOD if bag.count(part) >= need else BAD)
		craft_buttons[id].disabled = not bag.can_craft(Db.recipes[id])

# ---------------------------------------------------------------- pause and death

func _make_pause() -> void:
	var v := _screen("pause", 0.55)
	var p := PanelContainer.new()
	v.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	p.add_child(h)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 290
	left.add_theme_constant_override("separation", 10)
	h.add_child(left)
	left.add_child(_label("Paused", 28, GOLD))
	resume_button = _button("Resume", func() -> void: open(""))
	quit_button = _button("Save and quit", func() -> void: game.save_and_quit())
	for b: Button in [resume_button, quit_button]:
		b.custom_minimum_size.y = 42
		left.add_child(b)
	left.add_child(_label("Mouse speed", 17))
	var slide := HSlider.new()
	slide.focus_mode = Control.FOCUS_NONE
	slide.min_value = 0.2
	slide.max_value = 3.0
	slide.step = 0.1
	slide.value = game.mouse_speed
	slide.custom_minimum_size.y = 24
	slide.value_changed.connect(func(x: float) -> void:
		game.mouse_speed = x
		game.save_settings())
	left.add_child(slide)
	left.add_child(_label("Graphics", 17))
	var row := HBoxContainer.new()
	left.add_child(row)
	for i in Game.GRAPHICS.size():
		var b := _button(Game.GRAPHICS[i], func() -> void:
			game.set_graphics(i)
			_mark_level())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		level_buttons.append(b)
	left.add_child(_wrapped("Pick Low if the game stutters. The game also saves by itself while you play.", 280))
	var right := VBoxContainer.new()
	h.add_child(right)
	right.add_child(_label("Keys", 28, GOLD))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 4)
	right.add_child(g)
	for k: Array in Keys.LIST:
		if k[3] == "":
			continue
		g.add_child(_label("W A S D" if k[0] == "ahead" else k[1], 16, GOLD))
		g.add_child(_label(k[3], 16))

func _mark_level() -> void:
	for i in level_buttons.size():
		if i == game.graphics:
			level_buttons[i].add_theme_stylebox_override("normal", _box(Color("3d6b3a"), GOOD, 8.0))
		else:
			level_buttons[i].remove_theme_stylebox_override("normal")

func _make_death() -> void:
	var v := _screen("dead", 0.6)
	v.add_child(_label("You died", 46, BAD))
	_death_text = _label("", 20)
	v.add_child(_death_text)
	v.add_child(_label("Your things are in a pack where you fell. An arrow shows the way back.", 18, SOFT))
	for l: Label in v.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wake_button = _button("Wake up", func() -> void: game.respawn())
	wake_button.custom_minimum_size = Vector2(200, 46)
	wake_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(wake_button)

func died(why: String) -> void:
	_death_text.text = why
	open("dead")

func open(which: String) -> void:
	menu = which
	for id: String in screens:
		screens[id].visible = id == which
	_play.visible = which == ""
	_shown = ""
	if which == "pause":
		_mark_level()
	if is_inside_tree():
		get_tree().paused = which == "pause"
	game.player.cooldown = 0.3 # the click that closed the menu is not a hit
	_mouse()

func _mouse() -> void:
	if game.automated:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if menu == "" and not _load_box.visible else Input.MOUSE_MODE_VISIBLE

func _input(e: InputEvent) -> void:
	if not game.started or menu == "dead" or _load_box.visible:
		return
	if e.is_action_pressed("bag"):
		if menu != "pause":
			open("" if menu == "bag" else "bag")
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("pause"):
		open("" if menu != "" else "pause")
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	_red.color.a = maxf(_red.color.a - dt * 0.8, 0.0)
	if not game.loaded:
		return
	if menu == "bag":
		_fill_bag()
	for l: Label in _messages.get_children():
		var age: float = l.get_meta("age") + dt
		l.set_meta("age", age)
		l.modulate.a = clampf((5.0 - age) * 1.5, 0.0, 1.0)
		if age > 5.0:
			_messages.remove_child(l)
			l.queue_free()
	if not _play.visible:
		return
	var p := game.player
	for k: String in _bars:
		var x: float = p.vitals.get(k)
		_bars[k][0].value = x
		_bars[k][1].text = str(ceili(x))
		_bars[k][1].add_theme_color_override("font_color", BAD if x < 25.0 else INK)
	for i in _slots.size():
		var id: String = Player.HOTBAR[i]
		var n := 1 if id == "hands" else p.bag.count(id)
		var s := _slots[i]
		s.pic.texture = icons.get(id)
		s.pic.modulate = Color.WHITE if n > 0 else Color(0.25, 0.27, 0.28, 0.55)
		s.count.text = str(n) if id != "hands" and n > 0 else ""
		var on := p.held == id
		if s.get("on") != on:
			s.on = on
			s.box.add_theme_stylebox_override("panel", _box(PANEL, GOLD if on else Color(1, 1, 1, 0.1), 7.0))
	_holding.text = {
		"hands": "Bare Hands     Left: hit, dig     Right: put ground back",
		"pick": "Stone Pick     Left: hit, dig     Right: put ground back",
		"spear": "Wooden Spear     Left: stab",
		"campfire": "Campfire     Left: place     Q: turn",
		"bed": "Leaf Bed     Left: place     Q: turn"}[p.held]
	_prompt.text = p.prompt() if game.started else ""
	var air := game.air(p.position)
	_clock.text = "Day %d   %02d:%02d" % [game.day, int(game.clock), int(fmod(game.clock, 1.0) * 60.0)]
	var fire := game.fire_near(p.position, 6.0)
	var feel := "Cold! Find a fire" if p.vitals.cold else ("Warm by the fire" if fire and air < 16.0 else ("Chilly" if air < 14.0 else "Warm"))
	_warmth.text = "%d\u00b0C   %s" % [roundi(air), feel]
	_warmth.add_theme_color_override("font_color", Color("8fc7ff") if p.vitals.cold else SOFT)
	_point_to_pack(p)

func _point_to_pack(p: Player) -> void:
	var best: Placed = null
	for t in game.placed:
		if t.kind == "pack" and (best == null or t.position.distance_to(p.position) < best.position.distance_to(p.position)):
			best = t
	_pack_box.visible = best != null
	if best:
		var d := best.position - p.position
		_pack_text.text = "Your pack: %d m" % roundi(d.length())
		var local := Basis(Vector3.UP, -p.yaw) * d
		_pack_arrow.rotation = atan2(local.x, -local.z)

# ---------------------------------------------------------------- icons, photographed from our own models

func _make_icons() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var views := {}
	var ids := Db.items.keys()
	ids.append("hands")
	for id: String in ids:
		var v := SubViewport.new()
		v.size = Vector2i(224, 224)
		v.own_world_3d = true
		v.transparent_bg = true
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		var m := MeshInstance3D.new()
		m.mesh = Models.item(id)
		if id == "pick" or id == "spear":
			m.rotation = Vector3(0, 0.9, 0) if id == "pick" else Vector3.ZERO
			m.basis = Basis(Vector3(1, 0, -1).normalized().cross(Vector3.UP), -0.75) * m.basis
		v.add_child(m)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.environment = Environment.new()
		cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		cam.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
		cam.environment.ambient_light_energy = 0.7
		v.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.9, 0.2, 0)
		sun.light_energy = 1.3
		v.add_child(sun)
		add_child(v)
		var dir := Vector3(0, 0.25, 1).normalized() if id == "hands" else Vector3(1, 1.0, 1).normalized()
		cam.look_at_from_position(dir * 10.0, Vector3.ZERO)
		var box := Rect2()
		var first := true
		for f in m.mesh.get_faces(): # fit the picture to the model exactly
			var q := cam.global_transform.affine_inverse() * (m.transform * f)
			box = Rect2(q.x, q.y, 0, 0) if first else box.expand(Vector2(q.x, q.y))
			first = false
		cam.size = maxf(box.size.x, box.size.y) * 1.08
		cam.position += cam.basis * Vector3(box.get_center().x, box.get_center().y, 0)
		views[id] = v
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for id: String in views:
		var im: Image = views[id].get_texture().get_image()
		im.generate_mipmaps()
		icons[id] = ImageTexture.create_from_image(im)
		views[id].queue_free()
