extends Control
## Canvas-only touch layer. Coordinates are in the 480 × 854 viewport.

signal action_requested(id: String)
signal tank_requested(index: int)

const W := 480.0
const H := 854.0
const PANEL := Rect2(12, 574, 456, 267)
const HEADER := Rect2(12, 12, 456, 112)
const OFFLINE := Rect2(25, 518, 430, 47)
const HARVEST := Rect2(25, 695, 430, 50)
const AUDIO := Rect2(414, 21, 41, 38)
const TABS := ["PONDS", "ORDERS", "BREED / DEX", "LOG"]
const FOCUS := ["growth", "market", "glow", "balanced"]
const FOCUS_SHORT := ["−22% cycle", "+55% value", "Earlier colors", "Standard pace"]
const FOCUS_COST := ["Later morphs", "+20% cycle", "Smaller batch", "Standard yield"]
const INK := Color("#102b2b")
const DARK := Color("#102b2d")
const DEEP := Color("#0c2024")
const HAIR := Color("#39847a")
const PALE := Color("#eaffec")
const DIM := Color("#aacbca")
const AQUA := Color("#a5ffde")
const MINT := Color("#8cf5bf")
const GOLD := Color("#ffda91")
const APRICOT := Color("#f9ad83")
const ALERT := Color("#ffc0a6")

var _view: Dictionary = {}
var _selected := 0
var _screen := 0
var _page := 0
var _sound := true
var _styles := {}
var _head: Font
var _body: Font
var _mono: Font
var _notice := ""
var _notice_good := true
var _notice_t := 0.0
var _held := {}
var _last_touch := -1000000
var _display_cash := -1.0
var _hint_elapsed := 0.0

func _ready() -> void:
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 focus_mode = Control.FOCUS_NONE
 _head = _font("res://art/heading.ttf")
 _body = _font("res://art/body.ttf")
 _mono = _font("res://art/mono.ttf")
 set_process(false)

func _font(path: String) -> Font:
 if ResourceLoader.exists(path):
  return load(path) as Font
 return ThemeDB.fallback_font

func set_sound(enabled: bool) -> void:
 _sound = enabled
 queue_redraw()

func set_view(view: Dictionary, selected: int) -> void:
 # The simulation can mutate its dictionary on tick; consume an independent snapshot.
 _view = view.duplicate(true)
 _selected = clampi(selected, 0, 3)
 if _display_cash < 0:
  _display_cash = float(_view.get("cash", 0))
 set_process(_notice_t > 0.0 or _feed_highlight() or absf(_display_cash - float(_view.get("cash", 0))) > 0.2)
 queue_redraw()

func toast(text: String, good: bool = true) -> void:
 _notice = text
 _notice_good = good
 _notice_t = 3.2
 set_process(true)
 queue_redraw()

func _process(delta: float) -> void:
 _notice_t = maxf(0.0, _notice_t - delta)
 _hint_elapsed += delta
 var target := float(_view.get("cash", 0))
 _display_cash = lerpf(_display_cash, target, 1.0 - exp(-delta * 9.0))
 if absf(_display_cash - target) < .25:
  _display_cash = target
  if _notice_t <= 0.0 and not _feed_highlight():
   set_process(false)
 queue_redraw()

func blocks_point(p: Vector2) -> bool:
 return HEADER.has_point(p) or PANEL.grow(6.0).has_point(p) or (_offline_pending() and OFFLINE.has_point(p))

func cancel_touches() -> void:
 _held.clear()

func back() -> bool:
 cancel_touches()
 if _screen == 0:
  return false
 _screen = 0
 _page = 0
 if _feed_highlight():
  set_process(true)
 queue_redraw()
 return true

func _input(e: InputEvent) -> void:
 if e is InputEventScreenTouch:
  var touch := e as InputEventScreenTouch
  _last_touch = Time.get_ticks_msec()
  _press_release(touch.position, touch.index, touch.pressed, touch.canceled)
 elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and Time.get_ticks_msec() - _last_touch > 300:
  _press_release(e.position, -1, e.pressed, false)

func _press_release(p: Vector2, finger: int, down: bool, cancel: bool) -> void:
 if down:
  if not blocks_point(p):
   return
  _held[finger] = p
  get_viewport().set_input_as_handled()
 elif _held.has(finger):
  var origin: Vector2 = _held[finger]
  _held.erase(finger)
  get_viewport().set_input_as_handled()
  if not cancel and origin.distance_to(p) < 27.0 and blocks_point(p):
   _tap(p)

func _tap(p: Vector2) -> void:
 if AUDIO.has_point(p):
  action_requested.emit("sound")
  return
 if _offline_pending() and OFFLINE.has_point(p):
  _do("claim_offline")
  return
 for i in range(4):
  if _tank_rect(i).has_point(p):
   _screen = 0
   tank_requested.emit(i)
   queue_redraw()
   return
 for i in range(TABS.size()):
  if _tab_rect(i).has_point(p):
   _screen = i
   _page = 0
   queue_redraw()
   return
 match _screen:
  0:
   if HARVEST.has_point(p):
    _do(_farm_primary_id())
   elif bool(_tank().get("unlocked", false)):
    var actions := _farm_ids()
    for i in range(actions.size()):
     if _action_rect(i).has_point(p):
      _do(actions[i])
      return
  1:
   if Rect2(25, 748, 430, 45).has_point(p):
    _do("order")
  2:
   if _focus_mode():
    for i in range(FOCUS.size()):
     if _focus_rect(i).has_point(p):
      _do("focus_"+str(FOCUS[i]))
      queue_redraw()
      return
   var page_size := _dex_page_size()
   if _collection().size() > page_size:
    if Rect2(365, 625, 42, 42).has_point(p):
     _page = maxi(0, _page - 1)
    if Rect2(413, 625, 42, 42).has_point(p):
     _page = mini(int((_collection().size() - 1) / page_size), _page + 1)
    queue_redraw()
  _:
   if _actions().has("research") and Rect2(25, 748, 430, 45).has_point(p):
    _do("research")

func _do(id: String) -> void:
 var meta := _action(id)
 if meta.is_empty() or bool(meta.get("enabled", false)):
  action_requested.emit(id)
 else:
  var detail := str(meta.get("detail", "Not ready yet."))
  toast(detail if not detail.is_empty() else "Not ready yet.", false)

func _tank_rect(i: int) -> Rect2:
 return Rect2(25.0 + 109.0 * i, 584, 103, 44)

func _tab_rect(i: int) -> Rect2:
 return Rect2(25.0 + 109.0 * i, 801, 103, 32)

func _action_rect(i: int) -> Rect2:
 return Rect2(25.0 + 146.0 * i, 752, 138, 42)

func _focus_rect(i: int) -> Rect2:
 return Rect2(25.0+109.0*i, 668, 103, 45)

func _focus_mode() -> bool:
 return _actions().has("focus_growth")

func _dex_page_size() -> int:
 return 4 if _focus_mode() else 6

func _feed_highlight() -> bool:
 return _screen == 0 and bool(_tank().get("unlocked", false)) and int(_tank().get("stock",0)) <= 0 and bool(_action("feed").get("enabled",false))

func _farm_primary_id() -> String:
 if not bool(_tank().get("unlocked",false)): return "unlock"
 if _feed_highlight(): return "feed"
 return "harvest"

func _tank(i: int = -1) -> Dictionary:
 var tanks: Array = _view.get("tanks", [])
 var k := _selected if i == -1 else i
 if k >= 0 and k < tanks.size() and tanks[k] is Dictionary:
  return tanks[k]
 return {}

func _actions() -> Dictionary:
 return _view.get("actions", {})

func _action(id: String) -> Dictionary:
 var value: Variant = _actions().get(id, {})
 return value if value is Dictionary else {}

func _farm_ids() -> Array[String]:
 var last := "automate"
 if bool(_tank().get("auto", false)) and _actions().has("research"):
  last = "research"
 return ["feed", "upgrade", last]

func _offline_pending() -> bool:
 var o: Dictionary = _view.get("offline", {})
 return bool(o.get("pending", false))

func _collection() -> Array:
 var c: Variant = _view.get("collection", [])
 return c if c is Array else []

func _c(a: Color, opacity: float) -> Color:
 return Color(a.r, a.g, a.b, opacity)

func _tank_color(tank: Dictionary = {}) -> Color:
 var value: Variant = tank.get("color", MINT)
 if value is Color:
  return value
 return Color.from_string(str(value), MINT)

func _box(r: Rect2, bg: Color, stroke: Color = Color.TRANSPARENT, rad: int = 12, bw: int = 1) -> void:
 var key := Vector4i(bg.to_rgba32(), stroke.to_rgba32(), rad, bw)
 var s: StyleBoxFlat = _styles.get(key)
 if s == null:
  s = StyleBoxFlat.new()
  s.bg_color = bg
  s.border_color = stroke
  s.set_corner_radius_all(rad)
  s.set_border_width_all(bw)
  s.anti_aliasing_size = 0.85
  if _styles.size() > 256:
   _styles.clear()
  _styles[key] = s
 draw_style_box(s, r)

func _length(text: String, f: Font, px: int) -> float:
 return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

func _short(text: String, f: Font, px: int, max_w: float) -> String:
 if max_w <= 0.0 or _length(text, f, px) <= max_w:
  return text
 var n := text.length()
 while n > 1 and _length(text.left(n) + "…", f, px) > max_w:
  n -= 1
 return text.left(n) + "…"

func _txt(text: String, x: float, y: float, f: Font, px: int, color: Color = PALE, width: float = -1.0) -> void:
 draw_string(f, Vector2(x, y), _short(text, f, px, width), HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _mid(text: String, x: float, y: float, f: Font, px: int, color: Color = PALE, width: float = -1.0) -> void:
 var fitting := _short(text, f, px, width)
 _txt(fitting, x - _length(fitting, f, px) * .5, y, f, px, color)

func _right(text: String, x: float, y: float, f: Font, px: int, color: Color = PALE, width: float = -1.0) -> void:
 var fitting := _short(text, f, px, width)
 _txt(fitting, x - _length(fitting, f, px), y, f, px, color)

func _number(value: int) -> String:
 if value >= 1000000000: return "%.1fB" % (float(value) / 1e9)
 if value >= 1000000: return "%.1fM" % (float(value) / 1e6)
 if value >= 10000: return "%.1fK" % (float(value) / 1e3)
 if value >= 1000: return "%d,%03d" % [int(value / 1000), value % 1000]
 return str(value)

func _ep(text: String, max_chars: int = 1) -> String:
 var s := text.strip_edges()
 if s.length() <= max_chars: return s
 return s.left(max_chars)

func _pixel_shrimp(p: Vector2, s: float, fill: Color) -> void:
 # Original little shrimp passport stamp, not a 3D world asset.
 var grid := ["...xx...", "..xxxxx.", ".xXxxxxx", ".xxoxx..", "...xxx..", "....xx.x", ".....xx.", "........"]
 for y in range(grid.size()):
  var row: String = grid[y]
  for x in range(row.length()):
   var symbol := row[x]
   if symbol == ".": continue
   var color := fill
   if symbol == "X": color = fill.lightened(.42)
   if symbol == "o": color = INK
   draw_rect(Rect2(p + Vector2(x, y) * s, Vector2.ONE * (s + .12)), color)

func _coin(center: Vector2, radius: float) -> void:
 var shape := PackedVector2Array()
 for i in range(6):
  shape.append(center + Vector2.from_angle(PI / 6.0 + TAU * float(i) / 6.0) * radius)
 draw_colored_polygon(shape, GOLD)
 draw_line(center + Vector2(-1, -3), center + Vector2(1, 4), Color("#92613d"), 2.0, true)
 draw_line(center + Vector2(-3, 0), center + Vector2(4, -1), Color("#92613d"), 1.4, true)

func _audio_icon(center: Vector2) -> void:
 var poly := PackedVector2Array([center + Vector2(-8,-3), center+Vector2(-4,-3), center+Vector2(1,-8), center+Vector2(1,8), center+Vector2(-4,3), center+Vector2(-8,3)])
 draw_colored_polygon(poly, AQUA)
 if _sound:
  draw_arc(center, 7.0, -.77, .77, 12, AQUA, 1.5, true)
  draw_arc(center, 11.0, -.7, .7, 12, _c(AQUA,.68), 1.5, true)
 else:
  draw_line(center+Vector2(5,-3),center+Vector2(11,3),APRICOT,1.5,true)
  draw_line(center+Vector2(11,-3),center+Vector2(5,3),APRICOT,1.5,true)

func _bar(r: Rect2, value: float, color: Color) -> void:
 _box(r, Color("#264b4b"), Color.TRANSPARENT, 4, 0)
 var w := r.size.x * clampf(value, 0.0, 1.0)
 if w > 0.5:
  _box(Rect2(r.position, Vector2(w, r.size.y)), color, _c(PALE,.3), 4, 1)

func _draw() -> void:
 if _head == null:
  return
 _draw_head()
 _draw_frame()
 match _screen:
  0: _draw_farm()
  1: _draw_orders()
  2: _draw_dex()
  _: _draw_log()
 if _offline_pending(): _draw_offline()
 if _notice_t > 0.0:
  var alpha := minf(1.0, _notice_t * 4.0)
  var good_color := MINT if _notice_good else ALERT
  var y := 470.0 if _offline_pending() else 514.0
  _box(Rect2(36, y+3, 408, 43), _c(DEEP,.5*alpha), Color.TRANSPARENT, 13, 0)
  _box(Rect2(36, y, 408, 43), _c(Color("#152e30"),.99*alpha), _c(good_color,.61*alpha), 13)
  _mid(_notice, 240, y+27, _body, 13, _c(good_color,alpha), 382)

func _draw_head() -> void:
 _box(Rect2(HEADER.position+Vector2(-1,3),HEADER.size+Vector2(2,2)), _c(DEEP,.53), Color.TRANSPARENT, 16, 0)
 _box(HEADER, _c(DARK,.98), HAIR, 16)
 draw_line(Vector2(30, 112), Vector2(450,112), _c(MINT,.30), 1.0)
 _txt("K8O5 ARCADE  /  TIDEWORKS", 29, 34, _mono, 12, AQUA)
 _txt("SHRIMP SHIFT", 27, 79, _head, 49, PALE)
 _txt(str(_view.get("milestone","Idle shrimp farm")), 32, 101, _mono, 11, _c(AQUA,.86), 266)
 _pixel_shrimp(Vector2(259,48), 3.4, APRICOT)
 _box(Rect2(305, 66, 150, 36), Color("#354538"), _c(GOLD,.61), 9)
 _coin(Vector2(322,84), 9.0)
 _right(_number(roundi(maxf(0.0,_display_cash))), 443, 92, _head, 26, GOLD, 110)
 _box(AUDIO, Color("#1c4141"), _c(MINT,.42), 9)
 _audio_icon(AUDIO.get_center())

func _draw_frame() -> void:
 _box(Rect2(PANEL.position+Vector2(0,4),PANEL.size), _c(DEEP,.53), Color.TRANSPARENT, 17, 0)
 _box(PANEL, _c(DARK,.985), HAIR, 17)
 draw_line(Vector2(25, 633), Vector2(455,633), _c(MINT,.24), 1.0)
 for i in range(4):
  var t := _tank(i)
  var chosen := i == _selected
  var unlocked := bool(t.get("unlocked", false))
  var c := _tank_color(t) if unlocked else DIM
  var r := _tank_rect(i)
  _box(r, Color("#244743") if chosen else Color("#173638"), _c(c,.88 if chosen else .32), 9)
  if chosen:
   draw_rect(Rect2(r.position+Vector2(9,8),Vector2(3,27)), MINT)
  _txt("P%02d" % (i+1), r.position.x + 17, r.position.y + 17, _mono, 11, c)
  _txt(("LV " + str(int(t.get("level",1)))) if unlocked else "LOCKED", r.position.x+17, r.position.y+33, _mono, 11, PALE if unlocked else DIM)
  if unlocked:
   var p := r.position + Vector2(79,20)
   draw_rect(Rect2(p,Vector2(11,8)),_c(c,.86))
   draw_rect(Rect2(p+Vector2(2,-3),Vector2(4,5)),_c(c,.86))
 for i in range(TABS.size()):
  var r := _tab_rect(i)
  _box(r, MINT if i == _screen else Color("#1a3b3c"), _c(MINT,.55 if i == _screen else .20), 8)
  _mid(TABS[i], r.get_center().x, r.get_center().y+4, _mono, 12, INK if i == _screen else DIM)

func _draw_primary(r: Rect2, id: String, fallback: String, caption: String = "", title_override: String = "") -> void:
 var a := _action(id)
 var enabled := bool(a.get("enabled", false))
 var color := GOLD if id in ["unlock", "feed"] else MINT
 var label := str(a.get("label", fallback)).to_upper() if title_override.is_empty() else title_override
 var rim := .84 if enabled else .38
 if id == "feed" and enabled:
  rim = 0.73 + .24 * (sin(_hint_elapsed*4.4) * .5 + .5)
 _box(r, color if enabled else Color("#285652"), _c(color,rim), 11)
 draw_line(r.position+Vector2(10,4), r.position+Vector2(r.size.x-10,4), _c(Color.WHITE,.43 if enabled else .11), 1)
 if caption.is_empty():
  _mid(label, r.get_center().x, r.get_center().y+7, _head, 25, INK if enabled else AQUA, r.size.x-22)
 else:
  _mid(label, r.get_center().x, r.position.y+23, _head, 22, INK if enabled else AQUA, r.size.x-24)
  _mid(caption, r.get_center().x, r.position.y+41, _body, 13, INK if enabled else DIM, r.size.x-24)

func _draw_farm() -> void:
 var t := _tank()
 var unlocked := bool(t.get("unlocked", false))
 var name := str(t.get("name", "POND %02d" % (_selected+1)))
 _txt(name.to_upper(), 25, 661, _head, 29, PALE, 302)
 if not unlocked:
  _right("EXPANSION", 454, 660, _mono, 11, GOLD)
  _txt("Open a new pond to raise a different species.", 26, 685, _body, 13, DIM, 426)
  var unlock := _action("unlock")
  _draw_primary(HARVEST, "unlock", "UNLOCK POND", str(unlock.get("detail","")))
  _mid("Use harvest sales and order rewards to expand.", 240, 778, _body, 12, DIM, 425)
  return
 var species := str(t.get("species", "Shrimp"))
 var stock := int(t.get("stock",0))
 var cap := int(t.get("capacity",0))
 var fraction := clampf(float(t.get("progress",0.0)),0.0,1.0)
 var eta := maxi(1, ceili(float(t.get("hatch_eta", float(t.get("period",8.0))*(1.0-fraction)))))
 var farm_color := _tank_color(t)
 _txt(species + ("   /   AUTO" if bool(t.get("auto",false)) else ""), 27, 682, _body, 13, farm_color, 221)
 _right("%s / %s STOCK" % [_number(stock),_number(cap)], 454, 655, _mono, 13, GOLD)
 var timer_text := "POND FULL" if cap > 0 and stock >= cap else ("HATCH IN %ds" % eta)
 var timer_color := GOLD if stock >= cap or eta <= 3 else AQUA
 _right(timer_text, 454, 673, _mono, 13, timer_color)
 _bar(Rect2(264, 678, 190, 8), 1.0 if stock >= cap else fraction, timer_color if eta <= 3 or stock >= cap else farm_color)
 var h := _action("harvest")
 var price := int(t.get("stock_value", h.get("payout", int(t.get("value",0))*stock)))
 var primary := _farm_primary_id()
 var caption := ""
 var main_label := ""
 if primary == "feed":
  main_label = "FEED NOW"
  caption = _feed_detail()
 elif stock <= 0:
  main_label = "BATCH GROWING"
  caption = "Sell your shrimp as soon as they hatch."
 else:
  main_label = "SELL NOW   +" + _number(price) if price > 0 else "SELL NOW"
  caption = _order_coaching(t)
 _draw_primary(HARVEST, primary, "HARVEST", caption, main_label)
 var ids := _farm_ids()
 for i in range(ids.size()):
  var action_id := ids[i]
  var a := _action(action_id)
  var enabled := bool(a.get("enabled",false))
  var color := GOLD if i == 0 and enabled else (AQUA if enabled else DIM)
  var r := _action_rect(i)
  _box(r, Color("#455039") if i == 0 and enabled else Color("#1d4140"), _c(color,.72 if enabled else .30), 8)
  _mid(str(a.get("label",action_id)).to_upper(), r.get_center().x, 770, _body, 13, color, 128)
  var detail := str(a.get("detail",""))
  if i == 0:
   if enabled: detail = _feed_detail()
   elif stock >= cap: detail = "Pond full"
  elif int(a.get("cost",0)) > 0 and not detail.to_lower().contains("max") and not detail.to_lower().contains("working"):
   detail = _number(int(a.get("cost",0))) + " shells"
  _mid(detail, r.get_center().x, 787, _body, 12, PALE if enabled else DIM, 129)

func _feed_detail() -> String:
 var meta := _action("feed")
 var t := _tank()
 if t.has("cycles") and int(t.get("cycles",0)) == 0:
  if float(t.get("hatch_eta",10.0)) <= 4.0: return "Hatch right now"
  return "Hatch in ≤4s"
 var advance := int(meta.get("advance",meta.get("seconds",4)))
 return "Hatch %ds sooner" % maxi(1,advance)

func _order_coaching(t: Dictionary) -> String:
 var o: Dictionary = _view.get("order",{})
 var need := int(o.get("need",0))
 var stock := int(t.get("stock",0))
 var reward := int(o.get("reward",0))
 if int(o.get("tank",-1)) == _selected and need > 0 and reward > 0:
  var left := maxi(0, need - stock)
  if left == 0:
   return "ORDERS +%s for %d · %d stay" % [_number(reward),need,stock-need]
  return "Wait for %d more · order ~%s shells" % [left,_number(reward)]
 return "Take shells now   ·   Explore ORDERS for bonuses"

func _draw_orders() -> void:
 var o: Dictionary = _view.get("order", {})
 _txt(str(o.get("label","MARKET ORDERS")).to_upper(), 25, 662, _head, 28, PALE, 390)
 _txt(str(o.get("detail","Harvest stock to fill an order.")), 25, 690, _body, 12, DIM, 430)
 var raw: Variant = o.get("progress", 0)
 if raw is float or raw is int:
  var fraction := clampf(float(raw),0.0,1.0)
  _bar(Rect2(25,713,380,10),fraction,GOLD)
  _right("%d%%" % int(fraction*100),455,722,_mono,12,GOLD)
 else:
  _txt(str(raw),25,727,_mono,13,GOLD,420)
 var a := _action("order")
 var reward := int(o.get("reward",0))
 var extra := int(o.get("difference",0))
 var split := str(a.get("detail",""))
 if extra > 0 and reward > 0:
  split = "+%s shells more than selling these shrimp" % _number(extra)
  if bool(o.get("estimated",false)):
   split = "About " + split
 _draw_primary(Rect2(25,748,430,45), "order", "SHIP ORDER", split)

func _draw_dex() -> void:
 var c := _collection()
 var focus_mode := _focus_mode()
 var page_size := _dex_page_size()
 _txt("SHRIMP DEX", 25, 662, _head, 28, PALE)
 _txt("%d DISCOVERED" % c.size(), 177, 658, _mono, 12, AQUA)
 if c.size() > page_size:
  _box(Rect2(365,634,42,30),Color("#1d4140"),_c(MINT,.41),7)
  _box(Rect2(413,634,42,30),Color("#1d4140"),_c(MINT,.41),7)
  _mid("‹",386,656,_body,21,MINT)
  _mid("›",434,656,_body,21,MINT)
 if focus_mode:
  var active := str(_tank().get("focus","balanced")).to_lower()
  for i in range(FOCUS.size()):
   var name := str(FOCUS[i])
   var is_active := active == name
   var r := _focus_rect(i)
   var accent := GOLD if i == 1 else (APRICOT if i == 2 else (AQUA if i == 3 else MINT))
   _box(r, accent if is_active else Color("#1b3d3f"),_c(accent,.70 if is_active else .45),8)
   _mid(name.to_upper(),r.get_center().x,681,_body,12,INK if is_active else PALE,95)
   _mid(FOCUS_SHORT[i],r.get_center().x,694,_body,11,INK if is_active else accent,95)
   _mid(FOCUS_COST[i],r.get_center().x,708,_body,11,INK if is_active else DIM,95)
  var active_action := _action("focus_"+active)
  var detail := str(active_action.get("tradeoff",active_action.get("detail","Pick a breeding focus for this pond."))).trim_prefix("Selected · ")
  if not bool(_tank().get("unlocked",false)):
   detail = "Unlock this pond to choose its breeding focus."
  elif float(_tank().get("focus_wait",0.0)) > 0.1:
   detail = "%s   ·   Switch in %ds" % [detail,ceili(float(_tank().get("focus_wait",0.0)))]
  _mid(detail,240,730,_body,12,GOLD,428)
 if c.is_empty():
  if focus_mode:
   _box(Rect2(25,740,430,51),Color("#1d4140"),_c(MINT,.41),10)
   _pixel_shrimp(Vector2(41,751),3.7,APRICOT)
   _txt("Your first discovery is a hatch away.",88,769,_body,14,PALE,351)
  else:
   _box(Rect2(25,674,430,108),Color("#1d4140"),_c(MINT,.41),10)
   _pixel_shrimp(Vector2(37,697),5.0,APRICOT)
   _txt("Your first discovery is a hatch away.",93,720,_body,15,PALE,345)
   _txt("Raise shrimp to find rare colors.",94,749,_body,12,DIM,345)
  return
 for i in range(page_size):
  var ix := _page * page_size + i
  if ix >= c.size(): break
  var r := Rect2(25.0+(i%2)*218.0, (737.0 if focus_mode else 671.0)+floorf(float(i)/2.0)*(28.0 if focus_mode else 41.0), 211.0, 25.0 if focus_mode else 36.0)
  var h := fposmod(float(ix)*.149+.06,1.0)
  var accent := Color.from_hsv(h,.38,1.0)
  _box(r,Color("#1b3d3f"),_c(accent,.46),7)
  _pixel_shrimp(r.position+Vector2(9,4 if focus_mode else 9),2.6,accent)
  _txt(str(c[ix]),r.position.x+37,r.position.y+(17 if focus_mode else 23),_body,13,PALE,165)

func _draw_log() -> void:
 var milestone := str(_view.get("milestone", "Grow the farm"))
 _txt("FARM LOG", 25, 661, _head, 28, PALE)
 _txt(milestone, 25, 684, _body, 12, GOLD, 430)
 var stats: Dictionary = _view.get("stats", {})
 var keys: Array = stats.keys()
 for i in range(mini(3, keys.size())):
  var key: Variant = keys[i]
  var value: Variant = stats[key]
  var p := Vector2(25.0+i*145.0,696)
  _box(Rect2(p,Vector2(137,46)),Color("#1b3d3f"),_c(MINT,.31),7)
  _txt(str(key).replace("_"," ").to_upper(),p.x+8,p.y+17,_mono,9,DIM,121)
  var shown := _number(int(value)) if value is int or value is float else str(value)
  _txt(shown,p.x+8,p.y+36,_body,13,PALE,121)
 if _actions().has("research"):
  _draw_primary(Rect2(25,748,430,45), "research", "RESEARCH", str(_action("research").get("detail","")))
 else:
  _txt(str(_view.get("summary","Your farm keeps growing while you're away.")),25,779,_body,12,DIM,430)

func _draw_offline() -> void:
 var o: Dictionary = _view.get("offline", {})
 _box(Rect2(OFFLINE.position+Vector2(0,3),OFFLINE.size),_c(DEEP,.53),Color.TRANSPARENT,11,0)
 _box(OFFLINE,safe_gold(),_c(GOLD,.86),11)
 _coin(OFFLINE.position+Vector2(20,23),9)
 _txt("TIDE PAYOUT  +" + _number(int(o.get("cash",0))),OFFLINE.position.x+39,OFFLINE.position.y+29,_body,14,GOLD,294)
 _right("CLAIM",OFFLINE.end.x-15,OFFLINE.position.y+29,_mono,12,PALE)

func safe_gold() -> Color:
 return Color("#3d4937")
