extends Node3D
## Signed mobile build: offline game, no network APIs or permissions.

const CENTERS := [Vector3(-3,0,2.4),Vector3(3,0,2.4),Vector3(-3,0,-3.0),Vector3(3,0,-3.0)]
const PEARLS := [Vector3(.0,1.05,3.98),Vector3(.0,1.05,-1.12),Vector3(-.25,1.05,-4.88),Vector3(-5.3,1.03,4.2)]
const SCENE_INK := Color("#172547")
const SFX_KEYS := ["tap","feed","harvest","upgrade","unlock","discover","order"]
const MONO = preload("res://art/mono.ttf")
const HEAD = preload("res://art/heading.ttf")
const CONFIG := "user://shrimp-shift-settings.cfg"

var world: Variant
var shrimp: Variant
var fx: Node3D
var last_tank_view: Array=[]
var offered_help := false
var last_event_sound := -10.0
var hud: Variant
var sim: Variant
var cam: Camera3D
var sail: Node3D
var pearl: Node3D
var pearl_core: Node3D
var pearl_key := 0
var pearl_t := 8.0
var pearl_life := 0.0
var selected := 0
var alt := .84
var yaw := .36
var smooth_yaw := .36
var smooth_alt := .84
var zoom := 19.75
var smooth_zoom := 19.75
var camera_pos := Vector3.ZERO
var camera_target := Vector3.ZERO
var pointers := {}
var last_pinch := 0.0
var taps := -4.0
var clock := 0.0
var ticker := 0.0
var autosave := 0.0
var drift := 0.0
var sails_time := -1.0
var playing := false
var was_paused := false
var silent := false
var sound_enabled := true
var audio := {}
var players: Array[AudioStreamPlayer]=[]
var song: AudioStreamPlayer
var player_index := 0
var view := {}
var labels: Array[Label3D]=[]
var floaty: Array=[]
var voxel_mats := {}
var qa := false
var panorama := false

func _ready() -> void:
 qa="--selftest" in OS.get_cmdline_user_args()
 panorama="--photos" in OS.get_cmdline_user_args()
 silent=qa or panorama
 if OS.get_name()=="Android": get_viewport().scaling_3d_scale=.82
 var cfg:=ConfigFile.new()
 if cfg.load(CONFIG)==OK: sound_enabled=bool(cfg.get_value("audio","enabled",true))
 _light()
 _make_camera()
 var w: Script=load("res://farm_world.gd")
 var s: Script=load("res://shrimp_school.gd")
 var h: Script=load("res://farm_hud.gd")
 var e: Script=load("res://economy.gd")
 if w==null or s==null or h==null or e==null: return
 world=w.new()
 shrimp=s.new()
 hud=h.new()
 sim=e.new()
 add_child(world)
 add_child(shrimp)
 fx=load("res://farm_fx.gd").new()
 add_child(fx)
 _make_labels()
 _make_pearl()
 _make_boat()
 var layer:=CanvasLayer.new()
 layer.layer=5
 add_child(layer)
 add_child_audio()
 layer.add_child(hud)
 hud.position=Vector2.ZERO
 hud.size=Vector2(480,854)
 hud.action_requested.connect(_action)
 hud.tank_requested.connect(_pick)
 if hud.has_method("set_sound"): hud.set_sound(sound_enabled)
 sim.start(Time.get_unix_time_from_system(),not silent)
 _refresh()
 playing=true
 if qa:_run_qa.call_deferred()
 if panorama:_photos.call_deferred()

func _light() -> void:
 var space:=WorldEnvironment.new()
 var env:=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("#73c3c4")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#ffe3c3")
 env.ambient_light_energy=.53
 env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
 space.environment=env
 add_child(space)
 var sun:=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-49,-29,0)
 sun.light_color=Color("#ffead0")
 sun.light_energy=1.03
 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=36
 sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
 sun.directional_shadow_blend_splits=false
 add_child(sun)
 var fill:=DirectionalLight3D.new()
 fill.rotation_degrees=Vector3(-20,156,0)
 fill.light_color=Color("#a3e8fa")
 fill.light_energy=.17
 fill.shadow_enabled=false
 add_child(fill)

func _make_camera() -> void:
 cam=Camera3D.new()
 cam.name="TideCamera"
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.keep_aspect=Camera3D.KEEP_WIDTH
 cam.near=.1
 cam.far=122
 cam.current=true
 add_child(cam)
 _camera(1.0)

func _camera(dt: float) -> void:
 if not is_instance_valid(cam):return
 var k:=1.0-exp(-dt*9.0)
 smooth_yaw=lerp_angle(smooth_yaw,yaw,k)
 smooth_alt=lerpf(smooth_alt,alt,k)
 smooth_zoom=lerpf(smooth_zoom,zoom,k)
 camera_pos=camera_pos.lerp(camera_target,k)
 var axis:=Vector3(sin(smooth_yaw)*cos(smooth_alt),sin(smooth_alt),cos(smooth_yaw)*cos(smooth_alt))
 var target:=camera_pos+Vector3(0,.15,-.15)
 cam.position=target+axis*24.0
 cam.look_at(target,Vector3.UP)
 cam.size=smooth_zoom
 cam.v_offset=-1.55

func _make_labels() -> void:
 for i in range(CENTERS.size()):
  var l:=Label3D.new()
  l.position=CENTERS[i]+Vector3(0,1.81,1.91)
  l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
  l.fixed_size=false
  l.font=HEAD
  l.font_size=24
  l.pixel_size=.017
  l.outline_size=8
  l.outline_modulate=Color("#1c4750")
  l.modulate=Color("#faffed")
  l.no_depth_test=true
  l.alpha_cut=Label3D.ALPHA_CUT_DISABLED
  add_child(l)
  labels.append(l)

func _mat(c: Color,glow: bool=false) -> StandardMaterial3D:
 var k:=c.to_html()+str(glow)
 if not voxel_mats.has(k):
  var m:=StandardMaterial3D.new()
  m.albedo_color=c
  m.roughness=.92
  if glow:
   m.emission_enabled=true
   m.emission=c
   m.emission_energy_multiplier=.72
  voxel_mats[k]=m
 return voxel_mats[k]

func _box(root: Node3D,p: Vector3,d: Vector3,c: Color,glow: bool=false) -> MeshInstance3D:
 var inst:=MeshInstance3D.new()
 var cube:=BoxMesh.new()
 cube.size=d
 cube.material=_mat(c,glow)
 inst.mesh=cube
 inst.position=p
 if glow:inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 root.add_child(inst)
 return inst

func _make_pearl() -> void:
 pearl=Node3D.new()
 add_child(pearl)
 pearl_core=Node3D.new()
 pearl.add_child(pearl_core)
 pearl_core.rotation_degrees=Vector3(14,32,28)
 _box(pearl_core,Vector3.ZERO,Vector3(.38,.38,.38),Color("#fff2bb"),true)
 _box(pearl_core,Vector3(0,.22,0),Vector3(.24,.12,.24),Color("#fffadc"),true)
 for i in range(4):
  var a:=TAU*float(i)/4.0
  _box(pearl,Vector3(cos(a)*.58,.11,sin(a)*.58),Vector3(.10,.10,.10),Color("#ffe186"),true)
 var l:=Label3D.new()
 l.text="TIDE PEARL"
 l.font=MONO
 l.font_size=15
 l.pixel_size=.027
 l.fixed_size=false
 l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 l.no_depth_test=true
 l.outline_size=8
 l.outline_modulate=Color("#3b6654")
 l.modulate=Color("#fff0b0")
 l.position=Vector3(0,.62,0)
 pearl.add_child(l)
 pearl.visible=false

func _make_boat() -> void:
 sail=Node3D.new()
 add_child(sail)
 var mint:=Color("#25b9a2")
 _box(sail,Vector3(0,0,0),Vector3(2.6,.38,1.10),Color("#753a48"))
 _box(sail,Vector3(0,.20,0),Vector3(2.58,.23,1.16),Color("#f1e2b9"))
 _box(sail,Vector3(1.31,.1,0),Vector3(.36,.44,.74),Color("#af5c52"))
 _box(sail,Vector3(1.53,.1,0),Vector3(.23,.41,.42),Color("#c67757"))
 _box(sail,Vector3(-.72,.45,0),Vector3(.73,.58,.82),Color("#fce9c7"))
 _box(sail,Vector3(-.73,.80,0),Vector3(.95,.22,.93),mint)
 _box(sail,Vector3(-.32,.52,0),Vector3(.09,.31,.62),Color("#236d86"))
 _box(sail,Vector3(-.78,.53,.42),Vector3(.45,.32,.05),Color("#236d86"))
 _box(sail,Vector3(-.92,1.04,.05),Vector3(.11,.35,.11),Color("#d77868"))
 for i in range(3):
  var z:=float(i-1)*.27
  _box(sail,Vector3(.43,.39,z),Vector3(.47,.27,.25),Color("#e79b65"))
  _box(sail,Vector3(.43,.54,z),Vector3(.48,.07,.26),Color("#ffd187"))
 for i in range(3):
  var x:=-1.39-float(i)*.27
  _box(sail,Vector3(x,-.067,.42+float(i)*.06),Vector3(.41,.036,.07),Color("#bfe9e8"))
  _box(sail,Vector3(x,-.067,-.42-float(i)*.06),Vector3(.41,.036,.07),Color("#bfe9e8"))
 sail.visible=false

func add_child_audio() -> void:
 for id: String in SFX_KEYS:
  var path:="res://audio/"+id+".wav"
  if ResourceLoader.exists(path):audio[id]=load(path)
 for i in range(5):
  var p:=AudioStreamPlayer.new()
  add_child(p)
  players.append(p)
 song=AudioStreamPlayer.new()
 song.volume_db=-4.5
 add_child(song)
 if not silent and ResourceLoader.exists("res://audio/theme.ogg"):
  var stream: AudioStream=load("res://audio/theme.ogg")
  if stream is AudioStreamOggVorbis: stream.loop=true
  song.stream=stream
  if sound_enabled: song.play()

func _sound(id: String) -> void:
 if not sound_enabled or silent or not audio.has(id):return
 var p:=players[player_index]
 player_index=(player_index+1)%players.size()
 p.stop()
 p.stream=audio[id]
 p.volume_db=-5.0
 p.pitch_scale=1.0
 p.play()

func _refresh() -> void:
 if sim==null:return
 view=sim.get_view(selected)
 hud.set_view(view,selected)
 var states: Array=view.get("tanks",[])
 world.set_tank_state(states,selected)
 shrimp.set_tank_state(states,selected)
 _reveal_growth(states)
 for i in range(mini(states.size(),labels.size())):
  var tank: Dictionary=states[i]
  var l:=labels[i]
  l.text=str(int(tank.get("stock",0)))+" / "+str(int(tank.get("capacity",0))) if bool(tank.get("unlocked",false)) else "TANK "+str(i+1)
  l.modulate=Color("#fffacc") if i==selected else Color("#dcfff2") if bool(tank.get("unlocked",false)) else Color("#b1c8cc")
 if not qa and bool(view.get("offline",{}).get("pending",false)) and drift==0.0:
  drift=1.0
  if not panorama: hud.toast("Welcome back. Your farm kept working.",true)

func _reveal_growth(states: Array) -> void:
 if not last_tank_view.is_empty() and playing:
  for i in range(mini(states.size(),last_tank_view.size())):
   var entry: Dictionary=states[i]
   var prev: Dictionary=last_tank_view[i]
   if not bool(entry.get("unlocked",false)) or not bool(prev.get("unlocked",false)):continue
   var tint: Color=entry.get("color",Color("#ff9c83"))
   var p: Vector3=CENTERS[i]+Vector3(0,1.05,0)
   var new_species:=String(entry.get("species",""))
   var hatch:=int(entry.get("cycles",0))>int(prev.get("cycles",0))
   if new_species!=String(prev.get("species","")):
    fx.splash(p,tint,"discover")
    if shrimp.has_method("celebrate"):shrimp.celebrate(i,"discover")
    _pop("NEW: "+new_species,p+Vector3(0,1.05,0),tint.lightened(.42))
    hud.toast("Discovered "+new_species+" · added to your Dex",true)
    _sound("discover")
    last_event_sound=clock
   elif hatch:
    fx.splash(p,tint,"hatch")
    if i==selected:
     var stock_diff:=int(entry.get("stock",0))-int(prev.get("stock",0))
     if stock_diff>0:
      _pop("+"+str(stock_diff)+" SHRIMP",p+Vector3(0,.66,0),tint.lightened(.47))
     if not offered_help and int(prev.get("cycles",0))==0:
      offered_help=true
      if clock<20.0: hud.toast("First hatch! Sell now or save for the order.",true)
     if clock-last_event_sound>3.5:
      _sound("tap")
      last_event_sound=clock
 last_tank_view=states.duplicate(true)

func _pick(i: int) -> void:
 if i<0 or i>=CENTERS.size():return
 selected=i
 _sound("tap")
 if zoom<15.2: camera_target=CENTERS[i]*.72
 _refresh()

func _action(id: String) -> void:
 if not playing:return
 if id=="sound":
  sound_enabled=not sound_enabled
  if hud.has_method("set_sound"):hud.set_sound(sound_enabled)
  if sound_enabled and song.stream!=null and not song.playing: song.play()
  elif not sound_enabled: song.stop()
  var cfg:=ConfigFile.new()
  cfg.set_value("audio","enabled",sound_enabled)
  if not silent:cfg.save(CONFIG)
  hud.toast("Sound on" if sound_enabled else "Sound off",true)
  return
 if id=="zoom":
  _toggle_zoom()
  return
 var res: Dictionary=sim.act(id,selected)
 var ok:=bool(res.get("ok",false))
 var text:=String(res.get("text",""))
 if not text.is_empty():hud.toast(text,ok)
 if ok:
  var anim:=String(res.get("animation",id))
  if anim=="":anim=id
  if shrimp.has_method("celebrate"):shrimp.celebrate(selected,anim)
  var tint: Color=Color("#ffe589")
  var stocks: Array=view.get("tanks",[])
  if selected<stocks.size(): tint=stocks[selected].get("color",tint)
  var at: Vector3=pearl.position if id=="salvage" else CENTERS[selected]+Vector3(0,1.03,0)
  if fx!=null:fx.splash(at,tint,"upgrade" if anim in ["automate","research"] else anim)
  var effect:=anim if audio.has(anim) else id
  if effect in ["automate","research","focus"]:effect="upgrade"
  if effect in ["claim_offline","salvage"]:effect="discover"
  _sound(effect if audio.has(effect) else "tap")
  var n:=int(res.get("amount",0))
  if id in ["harvest","salvage","order","claim_offline"] and n>0:
   var p: Vector3=pearl.position if id=="salvage" else CENTERS[selected]
   _pop("+"+str(n)+" SHELLS",p+Vector3(0,1.85,0))
  if id in ["harvest","order"] and sails_time<0.0:
   sails_time=0.0
   sail.visible=true
  if id=="salvage":
   pearl.visible=false
   pearl_life=0.0
   pearl_t=27.0
  if not silent:sim.save(Time.get_unix_time_from_system())
 else:_sound("tap")
 _refresh()

func _pop(s: String,p: Vector3,tint: Color=Color("#fff0b0")) -> void:
 var l:=Label3D.new()
 l.font=HEAD
 l.text=s
 l.font_size=38
 l.outline_size=12
 l.outline_modulate=Color("#23424c")
 l.modulate=tint
 l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 l.fixed_size=false
 l.pixel_size=.031
 l.no_depth_test=true
 l.position=p
 add_child(l)
 floaty.append([l,0.0,p,tint])

func _process(dt: float) -> void:
 if not playing:return
 clock+=dt
 _camera(dt)
 ticker+=dt
 autosave+=dt
 sim.tick(dt)
 if ticker>=.24:
  ticker=0.0
  _refresh()
 if autosave>=12.0:
  autosave=0.0
  if not silent:sim.save(Time.get_unix_time_from_system())
 if pearl_t>0.0:
  pearl_t=maxf(0.0,pearl_t-dt)
  if pearl_t==0.0:
   pearl_key=(pearl_key+1)%PEARLS.size()
   pearl_life=22.0
   pearl.position=PEARLS[pearl_key]
   pearl.visible=true
 if pearl.visible:
  pearl_life-=dt
  pearl.position.y=PEARLS[pearl_key].y+sin(clock*3.2)*.13
  pearl_core.rotation.y+=dt*1.6
  if pearl_life<=0.0:
   pearl.visible=false
   pearl_t=12.0
 if sails_time>=0.0:
  sails_time+=dt
  var x:=-8.5+sails_time*3.45
  sail.position=Vector3(x,.08+sin(clock*3.8)*.055,7.0+sin(sails_time*.4)*.26)
  sail.rotation.z=sin(clock*3.8)*.039
  if sails_time>5.4:
   sails_time=-1.0
   sail.visible=false
 for i in range(floaty.size()-1,-1,-1):
  var f: Array=floaty[i]
  var l: Label3D=f[0]
  f[1]=float(f[1])+dt
  var a:=float(f[1])
  l.position=Vector3(f[2])+Vector3(0,a*.97,0)
  var c: Color=f[3]
  l.modulate=Color(c.r,c.g,c.b,clampf((1.24-a)*2.5,0,1))
  if a>=1.24:
   l.queue_free()
   floaty.remove_at(i)

func _toggle_zoom() -> void:
 if zoom>15.1:
  zoom=12.9
  camera_target=CENTERS[selected]*.72
 else:
  zoom=19.75
  camera_target=Vector3.ZERO
 _sound("tap")

func _tap(p: Vector2) -> void:
 if not playing or hud.blocks_point(p):return
 if pearl.visible and cam.unproject_position(pearl.position).distance_to(p)<43.0:
  _action("salvage")
  return
 var nearest:=-1
 var dist:=80.0
 for i in range(CENTERS.size()):
  var q:=cam.unproject_position(CENTERS[i]+Vector3(0,.85,0))
  var d:=q.distance_to(p)
  if d<dist:
   dist=d
   nearest=i
 if nearest>=0:
  if nearest==selected and clock-taps<.38: _toggle_zoom()
  else:_pick(nearest)
  taps=clock

func _down(k: int,p: Vector2) -> void:
 if hud==null or hud.blocks_point(p):return
 pointers[k]={"start":p,"pos":p,"moved":false}
 if pointers.size()>=2:
  var a: Array=pointers.values()
  last_pinch=Vector2(a[0].pos).distance_to(Vector2(a[1].pos))
  for d: Dictionary in pointers.values():d.moved=true

func _move(k: int,p: Vector2) -> void:
 if not pointers.has(k):return
 var touch: Dictionary=pointers[k]
 var d:=p-Vector2(touch.pos)
 touch.pos=p
 if pointers.size()>=2:
  var a: Array=pointers.values()
  var span:=Vector2(a[0].pos).distance_to(Vector2(a[1].pos))
  if last_pinch>5:
   zoom=clampf(zoom-(span-last_pinch)*.029,12.1,22.0)
   camera_target=CENTERS[selected]*.59 if zoom<15.0 else Vector3.ZERO
  last_pinch=span
  return
 if bool(touch.moved) or p.distance_to(Vector2(touch.start))>9.0:
  touch.moved=true
  yaw-=d.x*.0067
  alt=clampf(alt+d.y*.0033,.53,1.17)

func _up(k: int,p: Vector2,canceled: bool=false) -> void:
 if not pointers.has(k):return
 var touch: Dictionary=pointers[k]
 pointers.erase(k)
 last_pinch=0.0
 if not canceled and not bool(touch.moved) and p.distance_to(Vector2(touch.start))<14.0:
  _tap(p)

func _input(e: InputEvent) -> void:
 if not playing:return
 if e is InputEventScreenTouch:
  if e.pressed:_down(e.index,e.position)
  else:_up(e.index,e.position,e.canceled)
 elif e is InputEventScreenDrag:_move(e.index,e.position)
 elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
  if e.pressed:_down(-1,e.position)
  else:_up(-1,e.position)
 elif e is InputEventMouseMotion:_move(-1,e.position)
 elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and not hud.blocks_point(e.position):
  zoom=clampf(zoom+(-.85 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .85),12.1,22)
 elif e is InputEventKey and e.pressed and not e.echo:
  if e.keycode==KEY_SPACE:_action("harvest")
  elif e.keycode==KEY_F:_action("feed")
  elif e.keycode==KEY_Z:_toggle_zoom()
  elif e.keycode>=KEY_1 and e.keycode<=KEY_4:_pick(e.keycode-KEY_1)
  elif e.keycode==KEY_ESCAPE:_back()

func _back() -> void:
 if hud.has_method("back"):
  if bool(hud.back()):return
 if zoom<17.0:
  zoom=19.75
  camera_target=Vector3.ZERO
 else:
  hud.toast("Autosaved. You can close the app.",true)
  if not silent:sim.save(Time.get_unix_time_from_system())

func _notification(what: int) -> void:
 if not playing:return
 if what==NOTIFICATION_APPLICATION_PAUSED:
  was_paused=true
  pointers.clear()
  if hud.has_method("cancel_touches"):hud.cancel_touches()
  if not silent:sim.save(Time.get_unix_time_from_system())
 elif what==NOTIFICATION_APPLICATION_RESUMED and was_paused:
  was_paused=false
  if not silent:
   drift=0.0
   sim.start(Time.get_unix_time_from_system(),true)
   last_tank_view.clear()
   _refresh()
 elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
  _back()

func _run_qa() -> void:
 await get_tree().process_frame
 assert(view.tanks.size()==4 and view.tanks[0].unlocked)
 assert(not view.tanks[1].unlocked)
 assert(view.actions.has("feed") and view.actions.has("harvest"))
 var before:=int(view.tanks[0].stock)
 for i in range(31): sim.tick(.4)
 _refresh()
 assert(int(view.tanks[0].stock)>before)
 var gain:=int(view.cash)
 _action("harvest")
 assert(int(view.cash)>gain)
 _pick(1)
 assert(selected==1 and not view.tanks[1].unlocked)
 _toggle_zoom()
 for i in range(50): _camera(.05)
 assert(cam.size<15.0 and camera_pos.length()>.1)
 assert(hud.blocks_point(Vector2(245,810)))
 assert(not hud.blocks_point(Vector2(244,376)))
 print("SHRIMP SHIFT GAME PASS: hatch, harvest, tank selection, farm camera, touch HUD boundary")
 get_tree().quit(0)

func _photos() -> void:
 for i in range(8): await get_tree().process_frame
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("/tmp/shrimp-start.png")
 for i in range(60): sim.tick(.42)
 _refresh()
 _action("harvest")
 _action("upgrade")
 _toggle_zoom()
 for i in range(26): await get_tree().process_frame
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("/tmp/shrimp-detail.png")
 get_tree().quit()
