extends Node2D
# POINTER QUEST - Aventura adreselor (Godot 4.x, GDScript)
# Totul este desenat din cod, nu sunt necesare imagini.

const T := 16
const MW := 40
const MH := 26
const VW := 320
const VH := 208

var HOUSES := [
	{"k": "A", "x": 5, "y": 16, "wall": Color("e8c27a"), "roof": Color("b8452f")},
	{"k": "B", "x": 29, "y": 3, "wall": Color("b9d6e8"), "roof": Color("3b6fd6")},
	{"k": "C", "x": 29, "y": 16, "wall": Color("e8b9c9"), "roof": Color("7a2f9e")},
]
var MIRA := Vector2(270, 222)
var PLAYER_COL := {"skin": Color("f1c27d"), "hat": Color("2e8b57"), "shirt": Color("3b6fd6"), "pants": Color("5a3b22"), "long": false}
var MIRA_COL := {"skin": Color("f1c27d"), "hat": Color("e0528a"), "shirt": Color("a64ad6"), "pants": Color("7a2f9e"), "long": true}
var PAL := {"r": Color("e03a3a"), "g": Color("4caf50"), "b": Color("6b4423"), "w": Color.WHITE, "c": Color("5de0f5"), "C": Color("2aa0c8"), "y": Color("ffd23f"), "k": Color("111111")}
var SPR := {
	"apple": ["....bg..", "..rrbrr.", ".rrrrrrr", ".rwrrrrr", ".rwrrrrr", ".rrrrrrr", "..rrrrr.", "...rr..."],
	"diamond": ["..cccc..", ".cwwccC.", "cwcccccC", "cccccccC", ".ccccCC.", "..cCCC..", "...CC...", "........"],
	"star": ["...yy...", "...yy...", "yyyyyyyy", ".yyyyyy.", "..yyyy..", ".yyyyyy.", ".yy..yy.", "yy....yy"],
	"frog": ["..ww.ww.", ".wkw.wkw", "gggggggg", "gggggggg", "grrrrrrg", "gggggggg", ".gg..gg.", "gg....gg"],
}
var OBJ := ["", "Misiunea 1: Mergi la casa cu adresa B.", "Misiunea 2: Întoarce-te la Mira, lângă fântână.", "Misiunea 3: Urmează indicația de pe bilețel și găsește casa C.", "Întoarce-te la Mira.", "Misiunea 4: Mergi la casa C și apasă E înăuntru.", "Vorbește din nou cu Mira.", "Ai descoperit pointerul!"]
var PIPS := [0, 0, 1, 2, 3, 3, 4, 4]

# --- stare ---
var kind := PackedByteArray()   # 0 iarba, 1 drum
var solid := PackedByteArray()  # 1 = blocat
var trees: Array = []
var flowers: Array = []
var pos := Vector2(312, 262)
var facing := 0                 # 0 jos, 1 sus, 2 stanga, 3 dreapta
var anim := 0.0
var moving := false
var time := 0.0
var step := 1
var note := false
var shown := 0
var state := "title"            # title / play / end
var inside := ""
var dlg_lines: Array = []
var dlg_i := 0
var dlg_name := ""
var dlg_cb := Callable()
var toast_t := 0.0
var pad := {"up": false, "down": false, "left": false, "right": false}
var cam: Camera2D
var obj_label: Label
var pips_label: Label
var dlg_panel: Panel
var dlg_label: Label
var hint_label: Label
var toast_label: Label
var title_box: ColorRect
var end_box: ColorRect
var title_btn: Label

func hs(x: int, y: int) -> int:
	var n: int = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
	return ((n ^ (n >> 16)) & 0xFFFFFFFF) % 100

func fill_path(x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			kind[y * MW + x] = 1

func _ready() -> void:
	kind.resize(MW * MH)
	solid.resize(MW * MH)
	fill_path(19, 7, 20, 21)
	fill_path(19, 7, 34, 8)
	fill_path(5, 20, 34, 21)
	for h in HOUSES:
		for y in range(h.y, h.y + 4):
			for x in range(h.x, h.x + 6):
				solid[y * MW + x] = 1
	for y in range(12, 14):
		for x in range(23, 25):
			solid[y * MW + x] = 1
	for y in MH:
		for x in MW:
			if kind[y * MW + x] == 1 or solid[y * MW + x] == 1:
				continue
			var near_house := false
			for h in HOUSES:
				if x >= h.x - 1 and x <= h.x + 6 and y >= h.y - 1 and y <= h.y + 4:
					near_house = true
			var edge := x == 0 or y == 0 or x == MW - 1 or y == MH - 1
			var clear := (absi(x - 17) < 4 and absi(y - 14) < 4) or (absi(x - 23) < 3 and absi(y - 12) < 4)
			if edge or (not near_house and not clear and hs(x, y) < 15):
				solid[y * MW + x] = 1
				trees.append(Vector2i(x, y))
			elif hs(x + 99, y + 7) < 12:
				flowers.append(Vector2i(x, y))
	cam = Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MW * T
	cam.limit_bottom = MH * T
	add_child(cam)
	_build_ui()
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK and int(cf.get_value("s", "step", 0)) in range(1, 7):
		title_btn.text = "Apasă E pentru a CONTINUA aventura"
	_refresh_ui()

# ---------------- UI ----------------
func _mk_label(parent: Node, p: Vector2, s: Vector2, fs: int) -> Label:
	var l := Label.new()
	l.position = p
	l.size = s
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _screen(parent: Node, lines: Array) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.06, 0.1, 0.07, 0.96)
	r.size = Vector2(VW, VH)
	parent.add_child(r)
	var y := 14.0
	for ln in lines:
		var l := _mk_label(r, Vector2(14, y), Vector2(VW - 28, 40), ln[1])
		l.text = ln[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", ln[2])
		y += ln[3]
	return r

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	obj_label = _mk_label(ui, Vector2(4, 2), Vector2(228, 24), 8)
	pips_label = _mk_label(ui, Vector2(4, 22), Vector2(100, 12), 8)
	pips_label.add_theme_color_override("font_color", Color("f5c542"))
	hint_label = _mk_label(ui, Vector2(60, 134), Vector2(200, 12), 8)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label = _mk_label(ui, Vector2(60, 40), Vector2(200, 12), 9)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", Color("f5c542"))
	dlg_panel = Panel.new()
	dlg_panel.position = Vector2(6, 148)
	dlg_panel.size = Vector2(308, 54)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.09, 0.06, 0.95)
	sb.border_color = Color("f5c542")
	sb.set_border_width_all(2)
	dlg_panel.add_theme_stylebox_override("panel", sb)
	dlg_panel.visible = false
	ui.add_child(dlg_panel)
	dlg_label = _mk_label(dlg_panel, Vector2(6, 3), Vector2(296, 48), 9)
	var gold := Color("f5c542")
	title_box = _screen(ui, [["POINTER QUEST", 20, gold, 24], ["Aventura adreselor", 10, Color.WHITE, 22],
		["Bine ai venit în Satul Adreselor! În acest sat, fiecare casă are o adresă și fiecare casă poate păstra lucruri diferite. Explorează satul și descoperă cum poți găsi un obiect folosind doar adresa locului în care se află!", 8, Color.WHITE, 62],
		["W A S D sau săgeți: mișcare  ·  E: interacțiune", 8, Color("bbbbbb"), 22]])
	title_btn = _mk_label(title_box, Vector2(14, 170), Vector2(VW - 28, 14), 9)
	title_btn.text = "Apasă E pentru a începe"
	title_btn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_btn.add_theme_color_override("font_color", gold)
	end_box = _screen(ui, [["FELICITĂRI! AI DESCOPERIT CE ESTE UN POINTER!", 14, gold, 40], ["ADRESA C  →  Casa C  →  broscuța", 10, Color.WHITE, 22],
		["Un pointer este o variabilă specială care păstrează adresa de memorie a unei alte variabile sau a unui obiect. Cu ajutorul acelei adrese, putem găsi și accesa informația aflată acolo.", 8, Color.WHITE, 56],
		["Apasă E pentru a juca din nou", 9, gold, 20]])
	end_box.visible = false
	if DisplayServer.is_touchscreen_available():
		var defs := {"up": Vector2(28, 140), "left": Vector2(6, 160), "right": Vector2(50, 160), "down": Vector2(28, 180)}
		var syms := {"up": "▲", "left": "◀", "right": "▶", "down": "▼"}
		for k in defs:
			var b := Button.new()
			b.text = syms[k]
			b.position = defs[k]
			b.size = Vector2(22, 22)
			b.add_theme_font_size_override("font_size", 8)
			b.button_down.connect(func(): pad[k] = true)
			b.button_up.connect(func(): pad[k] = false)
			ui.add_child(b)
		var eb := Button.new()
		eb.text = "E"
		eb.position = Vector2(286, 164)
		eb.size = Vector2(28, 28)
		eb.button_down.connect(press_e)
		ui.add_child(eb)

func _refresh_ui() -> void:
	obj_label.text = OBJ[step]
	pips_label.text = "●".repeat(PIPS[step]) + "○".repeat(4 - PIPS[step])

func toast(t: String) -> void:
	toast_label.text = t
	toast_t = 2.2

# ---------------- poveste ----------------
func set_step(n: int) -> void:
	step = n
	note = n >= 3
	if PIPS[n] > shown:
		shown = PIPS[n]
		if n < 7:
			toast("★ Misiune îndeplinită! %d/4" % shown)
	_refresh_ui()
	save_game()

func save_game() -> void:
	var cf := ConfigFile.new()
	cf.set_value("s", "step", step)
	cf.set_value("s", "x", pos.x)
	cf.set_value("s", "y", pos.y)
	cf.save("user://save.cfg")

func say(who: String, lines: Array, cb: Callable = Callable()) -> void:
	dlg_name = who
	dlg_lines = lines
	dlg_i = 0
	dlg_cb = cb
	_show_dlg()

func _show_dlg() -> void:
	dlg_panel.visible = true
	dlg_label.text = (dlg_name + ": " if dlg_name != "" else "") + dlg_lines[dlg_i] + "   [E]"

func advance() -> void:
	dlg_i += 1
	if dlg_i >= dlg_lines.size():
		var cb := dlg_cb
		dlg_lines = []
		dlg_panel.visible = false
		if cb.is_valid():
			cb.call()
	else:
		_show_dlg()

func talk_mira() -> void:
	var m := "Mira"
	match step:
		1:
			say(m, ["Salut, explorator! În sat, fiecare casă are o adresă scrisă pe un indicator.", "Explorează drumurile și caută casa cu adresa B!"])
		2:
			say(m, ["Am găsit un bilețel misterios. Pe el scrie doar o literă: C. Oare ce înseamnă?", "Poftim, ia-l! Pe el scrie: „ADRESA C”.", "Bilețelul nu este obiectul pe care îl căutăm. El doar ne spune unde să mergem!"], func(): set_step(3))
		3:
			say(m, ["Ce scrie pe bilețelul tău? Apasă Q ca să-l citești și vezi unde te trimite!"])
		4:
			say(m, ["Hai să încercăm ceva! Dacă schimbăm obiectul din casa C, oare se schimbă și adresa casei?", "Mergi la casa C, intră și apasă E."], func(): set_step(5))
		5:
			say(m, ["Mergi la casa C și apasă E înăuntru. Bilețelul îți amintește adresa!"])
		6:
			say(m, ["Bilețelul arată tot spre casa C, chiar dacă obiectul din interior s-a schimbat.", "Ai reușit să descoperi secretul! În informatică, un astfel de bilețel care păstrează adresa unui loc ne amintește de un POINTER!"], finale)
		_:
			finale()

func read_note() -> void:
	if note and dlg_lines.is_empty() and state == "play":
		say("Bilețel", ["ADRESA C", "Bilețelul nu este obiectul. El păstrează doar adresa: ne arată unde să mergem."])

func enter_house(k: String) -> void:
	inside = k
	var nm: String = {"A": "un măr", "B": "un diamant", "C": "o broscuță" if step >= 6 else "o stea"}[k]
	if k == "B" and step == 1:
		say("", ["Înăuntru descoperi un diamant!", "Bravo! Ai găsit diamantul. Casa B este locul în care se află diamantul. Fiecare obiect se află într-un anumit loc."], func(): set_step(2))
	elif k == "C" and step == 3:
		say("", ["Înăuntru descoperi o stea!", "Ai reușit! Bilețelul nu era steaua. El doar te-a ajutat să găsești casa în care se afla steaua."], func(): set_step(4))
	elif k == "C" and step == 5:
		say("", ["În casa C se află încă steaua. Apasă E ca să schimbi obiectul din casă!"])
	else:
		say("", ["Casa %s: aici se află %s." % [k, nm]])

func swap_object() -> void:
	set_step(6)
	say("", ["Privește! În casa C se află acum o broscuță. Dar casa are în continuare aceeași adresă: C!"])

func finale() -> void:
	set_step(7)
	state = "end"
	end_box.visible = true

func new_game() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	step = 1
	note = false
	shown = 0
	pos = Vector2(312, 262)
	inside = ""
	dlg_lines = []
	dlg_panel.visible = false
	end_box.visible = false
	state = "play"
	_refresh_ui()

# ---------------- input ----------------
func feet() -> Vector2:
	return pos

func door_of(h) -> Vector2:
	return Vector2((h.x + 3) * T, (h.y + 4) * T + 8)

func near_house():
	for h in HOUSES:
		if feet().distance_to(door_of(h)) < 28:
			return h
	return null

func near_mira() -> bool:
	return feet().distance_to(MIRA) < 30

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_E, KEY_ENTER, KEY_SPACE]:
			press_e()
		elif event.keycode == KEY_Q:
			read_note()

func press_e() -> void:
	if state == "title":
		var cf := ConfigFile.new()
		if cf.load("user://save.cfg") == OK and int(cf.get_value("s", "step", 0)) in range(1, 7):
			step = int(cf.get_value("s", "step"))
			note = step >= 3
			shown = PIPS[step]
			pos = Vector2(cf.get_value("s", "x", 312.0), cf.get_value("s", "y", 262.0))
		title_box.visible = false
		state = "play"
		_refresh_ui()
		return
	if state == "end":
		new_game()
		return
	if not dlg_lines.is_empty():
		advance()
		return
	if inside != "":
		if inside == "C" and step == 5:
			swap_object()
		else:
			inside = ""
		return
	if near_mira():
		talk_mira()
	else:
		var h = near_house()
		if h != null:
			enter_house(h.k)

# ---------------- fizica ----------------
func blocked(x: float, y: float) -> bool:
	for d in [Vector2(-4, -5), Vector2(4, -5), Vector2(-4, 0), Vector2(4, 0)]:
		var tx := int(floor((x + d.x) / T))
		var ty := int(floor((y + d.y) / T))
		if tx < 0 or ty < 0 or tx >= MW or ty >= MH or solid[ty * MW + tx] == 1:
			return true
	return absf(x - MIRA.x) < 9 and absf(y - MIRA.y) < 6

func _process(delta: float) -> void:
	time += delta
	moving = false
	if state == "play" and dlg_lines.is_empty() and inside == "":
		var dx := int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or pad["right"]) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or pad["left"])
		var dy := int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or pad["down"]) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or pad["up"])
		if dx != 0 or dy != 0:
			var v := Vector2(dx, dy).normalized() * 72.0 * delta
			if not blocked(pos.x + v.x, pos.y):
				pos.x += v.x
			if not blocked(pos.x, pos.y + v.y):
				pos.y += v.y
			if absi(dx) >= absi(dy) and dx != 0:
				facing = 2 if dx < 0 else 3
			else:
				facing = 1 if dy < 0 else 0
			anim += delta
			moving = true
	cam.position = pos
	var tx := ""
	if state == "play" and dlg_lines.is_empty():
		if inside != "":
			tx = "E: schimbă obiectul" if (inside == "C" and step == 5) else "E: ieși din casă"
		elif near_mira():
			tx = "E: vorbește cu Mira"
		else:
			var h = near_house()
			if h != null:
				tx = "E: intră în casa " + h.k
	hint_label.text = tx
	inventory_hint()
	toast_t = maxf(0.0, toast_t - delta)
	toast_label.visible = toast_t > 0.0
	queue_redraw()

func inventory_hint() -> void:
	if note and state == "play":
		pips_label.text = "●".repeat(PIPS[step]) + "○".repeat(4 - PIPS[step]) + "   📜 Q = bilețel"

# ---------------- desen ----------------
func R(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)

func person(p: Vector2, d: int, f: int, c: Dictionary) -> void:
	var o := p.x - 6.0
	var t := p.y - 15.0
	R(o + 1, p.y - 2, 10, 3, Color(0, 0, 0, 0.25))
	R(o + 3, t + 11 - (1 if f == 1 else 0), 3, 4, c.pants)
	R(o + 7, t + 11 - (1 if f == 2 else 0), 3, 4, c.pants)
	R(o + 2, t + 6, 8, 6, c.shirt)
	R(o, t + 7, 2, 4, c.skin)
	R(o + 10, t + 7, 2, 4, c.skin)
	R(o + 2, t, 8, 7, c.skin)
	R(o + 1, t - 1, 10, 3, c.hat)
	if d == 1:
		R(o + 2, t, 8, 6, c.hat)
	if c.long:
		R(o + 1, t + 2, 2, 7, c.hat)
		R(o + 9, t + 2, 2, 7, c.hat)
	var eye := Color("222222")
	if d == 0:
		R(o + 4, t + 4, 1, 2, eye)
		R(o + 7, t + 4, 1, 2, eye)
	elif d == 2:
		R(o + 3, t + 4, 1, 2, eye)
	elif d == 3:
		R(o + 8, t + 4, 1, 2, eye)

func sprite(name: String, p: Vector2, s: float) -> void:
	var rows: Array = SPR[name]
	for j in rows.size():
		for i in rows[j].length():
			var ch: String = rows[j][i]
			if ch != ".":
				R(p.x + i * s, p.y + j * s, s, s, PAL[ch])

func tree(x: int, y: int) -> void:
	var X := x * T
	var Y := y * T
	R(X + 1, Y + 12, 14, 4, Color(0, 0, 0, 0.2))
	R(X + 6, Y + 8, 4, 8, Color("6b4423"))
	R(X + 1, Y - 6, 14, 14, Color("2f7d32"))
	R(X - 1, Y - 2, 18, 8, Color("2f7d32"))
	R(X + 3, Y - 6, 8, 4, Color("43a047"))
	R(X + 9, Y + 3, 6, 4, Color("1f5f24"))

func house(h) -> void:
	var X: float = h.x * T
	var Y: float = h.y * T
	R(X + 3, Y + 62, 96, 5, Color(0, 0, 0, 0.2))
	R(X, Y + 22, 96, 42, h.wall)
	R(X - 4, Y, 104, 24, h.roof)
	R(X - 4, Y, 104, 3, Color(1, 1, 1, 0.2))
	R(X + 40, Y + 38, 16, 26, Color("5a3b22"))
	R(X + 52, Y + 50, 2, 2, Color("f5c542"))
	for wx in [8, 72]:
		R(X + wx, Y + 32, 16, 14, Color("5a3b22"))
		R(X + wx + 2, Y + 34, 12, 10, Color("9fd8ff"))
	R(X + 34, Y + 25, 28, 11, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(X + 34, Y + 35), h.k, HORIZONTAL_ALIGNMENT_CENTER, 28, 10, Color.BLACK)

func _draw() -> void:
	if inside != "":
		draw_interior()
		return
	var c := cam.get_screen_center_position() - Vector2(VW / 2.0, VH / 2.0)
	var x0 := maxi(0, int(c.x / T) - 1)
	var x1 := mini(MW - 1, int((c.x + VW) / T) + 1)
	var y0 := maxi(0, int(c.y / T) - 1)
	var y1 := mini(MH - 1, int((c.y + VH) / T) + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := kind[y * MW + x] == 1
			R(x * T, y * T, T, T, Color("dcc08a") if p else (Color("5fae4a") if (x + y) % 2 == 1 else Color("58a644")))
			var r := hs(x, y)
			R(x * T + r % 12, y * T + (r * 3) % 13, 2, 2, Color("c9a96f") if p else Color("4a9438"))
	for f in flowers:
		if f.x >= x0 and f.x <= x1 and f.y >= y0 and f.y <= y1:
			var col: Color = [Color("ff6b9d"), Color.WHITE, Color("ffd23f"), Color("b48cff")][hs(f.x, f.y) % 4]
			R(f.x * T + 5, f.y * T + 6, 3, 3, col)
			R(f.x * T + 10, f.y * T + 10, 3, 3, col)
	for h in HOUSES:
		house(h)
	var wx := 23 * T
	var wy := 12 * T
	R(wx, wy + 2, 32, 30, Color("8a8a8a"))
	R(wx + 5, wy + 8, 22, 14, Color("3b8fd6"))
	R(wx + 8, wy + 10, 8, 3, Color("7cc4ff"))
	R(wx + 2, wy - 8, 3, 14, Color("6b4423"))
	R(wx + 27, wy - 8, 3, 14, Color("6b4423"))
	R(wx - 2, wy - 14, 36, 5, Color("b8452f"))
	# obiecte ordonate dupa y (ca jucatorul sa treaca in spatele copacilor)
	var ents: Array = []
	for t in trees:
		if t.x >= x0 and t.x <= x1 and t.y >= y0 and t.y <= y1 + 1:
			ents.append([t.y * T + 16, 0, t])
	ents.append([MIRA.y, 1, null])
	ents.append([pos.y, 2, null])
	ents.sort_custom(func(a, b): return a[0] < b[0])
	for e in ents:
		if e[1] == 0:
			tree(e[2].x, e[2].y)
		elif e[1] == 1:
			var md := 2 if pos.x < MIRA.x else 3
			person(MIRA + Vector2(0, round(sin(time * 3.0))), md if feet().distance_to(MIRA) < 80 else 0, 0, MIRA_COL)
		else:
			person(pos, facing, (1 + int(anim * 8) % 2) if moving else 0, PLAYER_COL)
	# semnul de exclamare
	if state == "play" and step < 7:
		var bp := Vector2(MIRA.x, MIRA.y - 28)
		if step in [1, 3, 5]:
			var hh = HOUSES[1] if step == 1 else HOUSES[2]
			bp = Vector2((hh.x + 3) * T, hh.y * T - 14)
		bp.y += sin(time * 6.0) * 2.0
		R(bp.x - 3, bp.y - 1, 6, 10, Color.BLACK)
		R(bp.x - 3, bp.y + 10, 6, 4, Color.BLACK)
		R(bp.x - 2, bp.y, 4, 8, Color("ffd23f"))
		R(bp.x - 2, bp.y + 11, 4, 2, Color("ffd23f"))
	# harta mica
	var m := c + Vector2(VW - 84, 4)
	R(m.x, m.y, 80, 52, Color("3a7a30"))
	for y in MH:
		for x in MW:
			if kind[y * MW + x] == 1:
				R(m.x + x * 2, m.y + y * 2, 2, 2, Color("dcc08a"))
	for h in HOUSES:
		R(m.x + h.x * 2, m.y + h.y * 2, 12, 8, h.roof)
		draw_string(ThemeDB.fallback_font, Vector2(m.x + h.x * 2, m.y + h.y * 2 + 7), h.k, HORIZONTAL_ALIGNMENT_CENTER, 12, 7, Color.WHITE)
	R(m.x + MIRA.x / 8 - 1, m.y + MIRA.y / 8 - 1, 3, 3, Color("e0528a"))
	if int(time * 3.0) % 2 == 0:
		R(m.x + pos.x / 8 - 1, m.y + pos.y / 8 - 1, 3, 3, Color.WHITE)

func draw_interior() -> void:
	var o := cam.get_screen_center_position() - Vector2(VW / 2.0, VH / 2.0)
	R(o.x, o.y, VW, 96, Color("c9a37a"))
	R(o.x, o.y + 96, VW, VH - 96, Color("8b5a2b"))
	R(o.x, o.y + 92, VW, 5, Color("3a2a1c"))
	R(o.x + 30, o.y + 24, 40, 36, Color("5a3b22"))
	R(o.x + 33, o.y + 27, 34, 30, Color("9fd8ff"))
	R(o.x + 120, o.y + 14, 80, 26, Color.WHITE)
	draw_string(ThemeDB.fallback_font, o + Vector2(120, 33), "CASA " + inside, HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color.BLACK)
	R(o.x + 116, o.y + 150, 6, 30, Color("5a3b22"))
	R(o.x + 198, o.y + 150, 6, 30, Color("5a3b22"))
	R(o.x + 106, o.y + 132, 108, 22, Color("a06a3a"))
	R(o.x + 144, o.y + VH - 22, 32, 22, Color("5a3b22"))
	var nm := "apple" if inside == "A" else ("diamond" if inside == "B" else ("frog" if step >= 6 else "star"))
	sprite(nm, o + Vector2(128, 92 + sin(time * 3.0) * 2.0), 8.0)
