extends Node3D
## All of the scenery is authored here as solid, colored voxel boxes.
## Immobile shapes are combined by color into GPU-instanced batches.

const CENTERS := [Vector3(-3.0, 0.0, 2.4), Vector3(3.0, 0.0, 2.4), Vector3(-3.0, 0.0, -3.0), Vector3(3.0, 0.0, -3.0)]
const CURBS := [Color("#eb785e"), Color("#ffce6f"), Color("#5fc1ac"), Color("#b19bea")]
const POOL := [Color("#279b9c"), Color("#37b5ad"), Color("#2789ab"), Color("#6087b7")]
const ROUGH := [Color("#aa6d52"), Color("#c68d64"), Color("#cf9b74"), Color("#b77c60"), Color("#e0a77c")]
const STONE := [Color("#677779"), Color("#688781"), Color("#7d998d"), Color("#5a7177")]
const MANGROVE := [Color("#1c655a"), Color("#298465"), Color("#36a581"), Color("#69bd84"), Color("#a5ce8e")]
const SEA := Color("#207b8b")
const DEEP := Color("#22667c")
const DARK_WOOD := Color("#594346")
const WHITE := Color("#f7d8aa")

var _batches := {}
var _surfaces: Array[MeshInstance3D] = []
var _borders: Array[Array] = []
var _gates: Array[Node3D] = []
var _lock_floats: Array[Node3D] = []
var _conduits: Array[Node3D] = []
var _aerators: Array[Node3D] = []
var _quality_units: Array[Node3D] = []
var _runners: Array[Node3D] = []
var _paddles: Array[Node3D] = []
var _signals: Array[MeshInstance3D] = []
var _tank_ripples: Array[Array] = []
var _sea_ripples: Array[MeshInstance3D] = []
var _ripple_start: Array[Vector3] = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _last := ""

func _ready() -> void:
 _rng.seed=7690272
 _build_sea()
 _build_deck()
 for i in range(CENTERS.size()):
  _build_pool(i)
 _build_hatchery(Vector3(-3.94,0.0,-6.86))
 _build_harbor()
 _bake()
 set_tank_state([],0)

func get_anchors() -> Array[Vector3]:
 var a: Array[Vector3] = []
 for p: Vector3 in CENTERS:
  a.append(p)
 return a

func _mat(c: Color, emiss: bool=false) -> StandardMaterial3D:
 var m := StandardMaterial3D.new()
 m.albedo_color=c
 m.roughness=.92
 if emiss:
  m.emission_enabled=true
  m.emission=c
  m.emission_energy_multiplier=.23
 return m

func _add(p: Vector3,s: Vector3,c: Color,turn: float=0.0) -> void:
 var key: int=c.to_rgba32()
 if not _batches.has(key):
  _batches[key]=[]
 var b:=Basis(Vector3.UP,turn).scaled_local(s)
 _batches[key].append(Transform3D(b,p))

func _beam(a: Vector3,b: Vector3,thick: float,c: Color) -> void:
 var v:=b-a
 var key: int=c.to_rgba32()
 if not _batches.has(key):
  _batches[key]=[]
 var direction:=v.normalized()
 var z:=direction.cross(Vector3.RIGHT)
 if z.length_squared()<.04:
  z=direction.cross(Vector3.FORWARD)
 z=z.normalized()
 var x:=direction.cross(z).normalized()
 var tr:=Transform3D(Basis(x*thick,v,z*thick),(a+b)*.5)
 _batches[key].append(tr)

func _piece(parent: Node3D,p: Vector3,s: Vector3,c: Color,lights: bool=false) -> MeshInstance3D:
 var n:=MeshInstance3D.new()
 var mesh:=BoxMesh.new()
 mesh.size=s
 n.mesh=mesh
 n.material_override=_mat(c,lights)
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n)
 n.position=p
 return n

func _bake() -> void:
 # A single per-instance-colored box batch for the static diorama.
 var mesh:=BoxMesh.new()
 var material:=_mat(Color.WHITE)
 material.vertex_color_use_as_albedo=true
 material.vertex_color_is_srgb=true
 mesh.material=material
 var m:=MultiMesh.new()
 m.transform_format=MultiMesh.TRANSFORM_3D
 m.use_colors=true
 m.mesh=mesh
 var count:=0
 for key: int in _batches:
  count+=_batches[key].size()
 m.instance_count=count
 var idx:=0
 for key: int in _batches:
  var c:=Color.hex(key)
  for tr: Transform3D in _batches[key]:
   m.set_instance_transform(idx,tr)
   m.set_instance_color(idx,c)
   idx+=1
 var inst:=MultiMeshInstance3D.new()
 inst.multimesh=m
 inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(inst)
 _batches.clear()

func _build_sea() -> void:
 _add(Vector3(0,-1.37,0),Vector3(175,.22,175),DEEP)
 for k in range(125):
  var x:=_rng.randf_range(-18,18)
  var z:=_rng.randf_range(-19,16)
  if absf(x)<7.0 and absf(z)<8.6: continue
  var c:=DEEP.lerp(SEA,snappedf(_rng.randf_range(.27,.75),.11))
  c=DEEP.lerp(c,.70)
  _add(Vector3(x,-1.24,z),Vector3(_rng.randf_range(1.0,5.0),.019+k*.0001,_rng.randf_range(.38,2.0)),c)
 var rim: Color=SEA.lightened(.11)
 for i in range(13):
  var p:=Vector3(-7.2+.22*sin(float(i)*.78),-1.10,-7.2+float(i)*1.23)
  _add(p,Vector3(_rng.randf_range(.35,.8),.04,_rng.randf_range(.64,1.45)),rim)
 for i in range(10):
  var p:=Vector3(-6.0+float(i)*1.34,-1.10,5.78+.23*cos(float(i)*.91))
  _add(p,Vector3(_rng.randf_range(.73,1.25),.04,.46),rim)
 for i in range(13):
  var p:=Vector3(_rng.randf_range(-13,13),-1.19,_rng.randf_range(-13,9))
  if absf(p.x)<7.3 and absf(p.z)<8.8: p.x+=signf(p.x)*7.0
  var r:=_piece(self,p,Vector3(_rng.randf_range(.38,1.2),.014,.046),Color("#55a4aa"))
  _sea_ripples.append(r)
  _ripple_start.append(p)

func _build_deck() -> void:
 _add(Vector3(0,-.86,-1.22),Vector3(13.45,.52,14.06),Color("#4f6e70"))
 _add(Vector3(0,-.56,-1.22),Vector3(13.35,.38,13.96),Color("#716e63"))
 _add(Vector3(0,-.31,-1.22),Vector3(13.14,.28,13.76),Color("#97664c"))
 _add(Vector3(0,-.13,-1.22),Vector3(13.0,.22,13.64),Color("#613f3d"))
 for z in range(38):
  for j in range(3):
   var offset:=sin(float(z)*3.2)*.21
   var x:=-4.33+float(j)*4.33+offset if j==1 else -4.33+float(j)*4.33
   var c: Color=ROUGH[(z*5+j*3+z/4)%ROUGH.size()]
   _add(Vector3(x,.027,-7.9+z*.359),Vector3(4.29,.108,.334),c)
   if (z+j)%7==0:
    _add(Vector3(x-1.91,.083,-7.9+z*.359),Vector3(.107,.016,.083),DARK_WOOD)
    _add(Vector3(x+1.91,.083,-7.9+z*.359),Vector3(.107,.016,.083),DARK_WOOD)
 for i in range(21):
  for d: float in [-1.0,1.0]:
   var p:=Vector3(d*(6.73+_rng.randf_range(-.05,.46)),-.87,-7.27+float(i)*.64)
   var s:=Vector3(_rng.randf_range(.43,.88),_rng.randf_range(.32,.68),_rng.randf_range(.44,.8))
   _add(p,s,STONE[i%4])
 for i in range(17):
  var p:=Vector3(-6.08+float(i)*.76,-.77,5.65+_rng.randf_range(-.05,.28))
  _add(p,Vector3(_rng.randf_range(.53,.87),_rng.randf_range(.36,.63),_rng.randf_range(.43,.67)),STONE[i%4])
 for i in range(10):
  var x:=-5.99+float(i)*1.3
  _pillar(Vector3(x,0,5.43),.76,.29)
 for i in range(4):
  _pillar(Vector3(-6.44,0,-6.6+i*2.7),.68,.22)
  _pillar(Vector3(6.43,0,-7.0+i*2.56),.68,.22)
 for i in range(8):
  var x:=-5.98+float(i)*1.3
  if i==4 or i==5: continue
  _beam(Vector3(x,.50,5.43),Vector3(x+1.3,.50,5.43),.078,Color("#dca579"))
 for i in range(8):
  _add(Vector3(0,.091,-6.85+i*1.35),Vector3(.68,.036,.16),Color("#d4a080"))

func _pillar(p: Vector3,height: float,width: float) -> void:
 _add(p+Vector3(0,height*.22,0),Vector3(width,height*1.43,width),DARK_WOOD)
 _add(p+Vector3(0,height*.94,0),Vector3(width*1.34,.14,width*1.34),Color("#e4ae7a"))
 _add(p+Vector3(0,height*.68,0),Vector3(width*1.18,.10,width*1.18),Color("#c98261"))

func _build_pool(i: int) -> void:
 var p: Vector3=CENTERS[i]
 var c: Color=CURBS[i]
 var foot:=c.darkened(.56)
 var wall:=c.darkened(.39)
 var top:=c.lerp(WHITE,.28)
 # Tiered hull, modular outer staves and color-coded tops.
 _add(p+Vector3(0,.17,0),Vector3(5.04,.24,3.98),DARK_WOOD)
 _add(p+Vector3(0,.34,0),Vector3(4.95,.28,3.87),foot)
 for oz: float in [-1.0,1.0]:
  for k in range(12):
   var mixc:=wall.lerp(c,float((k*7+1)%5)/8.0)
   _add(p+Vector3(-2.20+k*.40,.65,oz*1.84),Vector3(.377,.48,.30),mixc)
  _add(p+Vector3(0,.913,oz*1.84),Vector3(4.96,.21,.33),top)
  _add(p+Vector3(0,.444,oz*1.944),Vector3(4.65,.083,.045),DARK_WOOD)
 for ox: float in [-1.0,1.0]:
  for k in range(8):
   var mixc:=wall.lerp(c,float((k*3+2)%5)/8.0)
   _add(p+Vector3(ox*2.38,.65,-1.50+k*.43),Vector3(.30,.48,.394),mixc)
  _add(p+Vector3(ox*2.38,.913,0),Vector3(.33,.21,3.63),top)
  _add(p+Vector3(ox*2.548,.448,0),Vector3(.039,.084,3.47),DARK_WOOD)
 for ox: float in [-1.0,1.0]:
  for oz: float in [-1.0,1.0]:
   _add(p+Vector3(ox*2.35,.64,oz*1.83),Vector3(.34,.80,.34),c.darkened(.43))
   _add(p+Vector3(ox*2.35,1.046,oz*1.83),Vector3(.42,.103,.42),WHITE.lerp(c,.43))
 # Each anchor is a solid, opaque water plane; the shrimp are slightly above it.
 var base: Color=POOL[i]
 var surface:=_piece(self,p+Vector3(0,.835,0),Vector3(4.48,.018,3.39),base)
 _surfaces.append(surface)
 var edges: Array=[]
 for d: float in [-1.0,1.0]:
  edges.append(_piece(self,p+Vector3(d*2.415,1.023,0),Vector3(.118,.018,3.47),Color("#fff6b8"),true))
  edges.append(_piece(self,p+Vector3(0,1.023,d*1.87),Vector3(4.45,.018,.118),Color("#fff6b8"),true))
 _borders.append(edges)
 var ripples: Array=[]
 for j in range(6):
  var rp:=_piece(self,p+Vector3(0,.850,0),Vector3(.32+float(j%3)*.10,.009,.038),base.lightened(.24))
  ripples.append(rp)
 _tank_ripples.append(ripples)
 # Dock-facing register with a lit fill inset.
 _add(p+Vector3(0,.71,2.028),Vector3(1.22,.39,.17),DARK_WOOD)
 _add(p+Vector3(0,.729,2.125),Vector3(.984,.244,.034),c)
 for k in range(i+1):
  _add(p+Vector3((float(k)-i*.5)*.148,.735,2.151),Vector3(.091,.123,.032),DARK_WOOD)
 _build_tank_equipment(p,c)
 # Raised pump and angled pipes along the far back corner.
 _add(p+Vector3(2.12,1.02,-1.61),Vector3(.69,.46,.66),Color("#3a575f"))
 _add(p+Vector3(2.12,1.28,-1.61),Vector3(.76,.11,.73),Color("#94ced0"))
 _add(p+Vector3(2.07,1.30,-1.53),Vector3(.37,.13,.41),Color("#e5c785"))
 _add(p+Vector3(1.735,1.08,-1.47),Vector3(.29,.11,.14),Color("#a1c3ba"))

func _assembly(origin: Vector3, boxes: Array) -> MultiMeshInstance3D:
 # An assembly is colored per voxel but toggled as one object.
 var node:=MultiMeshInstance3D.new()
 var mesh:=BoxMesh.new()
 var mat:=_mat(Color.WHITE)
 mat.vertex_color_use_as_albedo=true
 mat.vertex_color_is_srgb=true
 mesh.material=mat
 var mm:=MultiMesh.new()
 mm.mesh=mesh
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.use_colors=true
 mm.instance_count=boxes.size()
 for i in range(boxes.size()):
  var v: Array=boxes[i]
  var size: Vector3=v[1]
  mm.set_instance_transform(i,Transform3D(Basis.from_scale(size),v[0]))
  mm.set_instance_color(i,v[2])
 node.multimesh=mm
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)
 node.position=origin
 return node

func _build_tank_equipment(p: Vector3,c: Color) -> void:
 var pale:=WHITE.lerp(c,.40)
 var plank:=Color("#855e4e")
 var timber:=Color("#c99161")
 var dark:=Color("#315761")
 var pipe:=Color("#87c9b8")
 var silver:=Color("#b9e2c3")
 var warm:=Color("#edc47a")
 var warning:=Color("#424e4c")
 # A working staging rack leaves the bulk of the unfinished pond visible.
 var staging: Array=[
  [Vector3(-1.6,.982,-.68),Vector3(1.13,.14,1.43),plank],
  [Vector3(-1.65,1.166,-1.15),Vector3(.34,.28,.48),warning],
  [Vector3(-1.65,1.353,-1.17),Vector3(.21,.11,.26),pale],
  [Vector3(-1.87,1.015,-.03),Vector3(.14,.11,1.33),timber],
  [Vector3(-1.34,1.015,-.03),Vector3(.14,.11,1.33),timber],
  [Vector3(-1.61,1.06,.62),Vector3(.66,.09,.13),timber],
  [Vector3(-1.61,1.06,.28),Vector3(.66,.09,.13),timber],
  [Vector3(-1.61,1.06,-.07),Vector3(.66,.09,.13),timber],
  [Vector3(-1.61,1.06,-.42),Vector3(.66,.09,.13),timber],
  [Vector3(-1.62,1.11,.04),Vector3(.42,.10,.39),c],
  [Vector3(-1.52,1.23,.04),Vector3(.13,.14,.12),pale],
  [Vector3(-1.62,1.32,-1.40),Vector3(1.18,.27,.11),warning],
 ]
 for stripe in range(5):
  staging.append([Vector3(-2.086+stripe*.237,1.34,-1.334),Vector3(.106,.16,.031),warm if stripe%2==0 else c])
 for shift: float in [-1,1]:
  staging.append([Vector3(-1.62+shift*.50,1.12,-1.43),Vector3(.105,.47,.105),plank])
 _gates.append(_assembly(p,staging))
 var floater:=_assembly(p+Vector3(.58,.98,.30),[
  [Vector3.ZERO,Vector3(.38,.16,.38),c], [Vector3(0,.13,0),Vector3(.24,.13,.24),pale],
  [Vector3(.37,-.026,-.34),Vector3(.15,.077,.15),c],
  [Vector3(.43,-.006,-.34),Vector3(.043,.079,.151),pale]])
 _lock_floats.append(floater)
 _signals.append(_piece(self,p+Vector3(-1.65,1.445,-1.17),Vector3(.14,.11,.16),warm,true))
 # Level 2: raised intake and live corner indicators.
 var first: Array=[
  [Vector3(1.88,1.12,-1.48),Vector3(.53,.19,.18),pipe],
  [Vector3(1.61,1.12,-1.19),Vector3(.17,.18,.72),pipe],
  [Vector3(1.61,1.12,-.84),Vector3(.34,.23,.24),silver],
  [Vector3(1.56,1.01,-.86),Vector3(.17,.20,.18),dark],
  [Vector3(1.6,.937,-.85),Vector3(.16,.021,.15),silver],
 ]
 for j in range(3):
  first.append([Vector3(-.72+j*.29,.811,2.117),Vector3(.148,.11,.063),pipe])
  first.append([Vector3(-.72+j*.29,.825,2.158),Vector3(.082,.045,.02),silver])
 _conduits.append(_assembly(p,first))
 # Level 4: a compact water treatment tower and interior aeration manifold.
 _aerators.append(_assembly(p,[
  [Vector3(-1.87,.98,-1.17),Vector3(.54,.18,.52),dark],
  [Vector3(-1.87,1.25,-1.17),Vector3(.44,.55,.44),pipe],
  [Vector3(-1.87,1.51,-1.17),Vector3(.57,.120,.55),silver],
  [Vector3(-1.87,1.64,-1.17),Vector3(.18,.16,.18),c],
  [Vector3(-1.56,1.16,-1.15),Vector3(.19,.17,.23),silver],
  [Vector3(-1.44,.994,-1.15),Vector3(.19,.36,.19),pipe],
  [Vector3(-.92,.887,-1.15),Vector3(1.14,.12,.17),dark],
  [Vector3(-.51,.931,-1.15),Vector3(.12,.07,.29),silver],
  [Vector3(-.76,.931,-1.15),Vector3(.12,.07,.29),silver],
  [Vector3(-1.01,.931,-1.15),Vector3(.12,.07,.29),silver],
  [Vector3(-1.26,.931,-1.15),Vector3(.12,.07,.29),silver],
 ]))
 # Level 7: unmistakable corner utility lights and premium quality monitor.
 var advanced: Array=[
  [Vector3(2.16,1.23,1.38),Vector3(.31,.28,.34),dark],
  [Vector3(2.16,1.44,1.38),Vector3(.29,.19,.33),silver],
  [Vector3(2.14,1.477,1.565),Vector3(.199,.10,.029),warm],
  [Vector3(2.16,1.64,1.38),Vector3(.051,.28,.052),pipe],
  [Vector3(2.16,1.79,1.38),Vector3(.12,.065,.12),pale],
 ]
 for j in range(5):
  advanced.append([Vector3(2.43,1.042,.90-float(j)*.34),Vector3(.142,.075,.15),pale])
 _quality_units.append(_assembly(p,advanced))
 # A runner adds a working mechanical wheel, connected to the corner motor.
 _runners.append(_assembly(p,[
  [Vector3(2.06,1.04,-.87),Vector3(.35,.25,.58),dark],
  [Vector3(2.06,1.236,-.87),Vector3(.41,.21,.51),warm],
  [Vector3(2.07,1.367,-.87),Vector3(.35,.054,.42),pale],
  [Vector3(1.64,1.061,-.88),Vector3(.61,.115,.118),silver],
  [Vector3(1.40,.929,-.88),Vector3(.14,.24,.14),dark],
  [Vector3(1.21,.893,-.88),Vector3(.52,.095,.35),pipe],
 ]))
 var rot: Array=[
  [Vector3(0,0,0),Vector3(.18,.17,.17),dark],
  [Vector3(0,.17,0),Vector3(.35,.09,.15),warm],
  [Vector3(0,-.17,0),Vector3(.35,.09,.15),warm],
  [Vector3(0,0,.17),Vector3(.35,.15,.09),warm],
  [Vector3(0,0,-.17),Vector3(.35,.15,.09),warm],
 ]
 _paddles.append(_assembly(p+Vector3(1.20,1.073,-.88),rot))

func set_tank_state(states: Array, selected: int) -> void:
 if _surfaces.is_empty(): return
 var identity := str(selected)
 for i in range(CENTERS.size()):
  var v: Dictionary={}
  if i<states.size() and states[i] is Dictionary:
   v=states[i]
  identity+=":"+str(v.get("unlocked",i==0))+":"+str(v.get("level",0))+":"+str(v.get("auto",false))
 if identity==_last: return
 _last=identity
 for i in range(CENTERS.size()):
  var v: Dictionary={}
  if i<states.size() and states[i] is Dictionary:
   v=states[i]
  var opened:=bool(v.get("unlocked",i==0))
  var level:=int(v.get("level",1))
  var runner:=bool(v.get("auto",false)) and opened
  _gates[i].visible=not opened
  _lock_floats[i].visible=not opened
  _signals[i].visible=not opened
  _conduits[i].visible=opened and level>=2
  _aerators[i].visible=opened and level>=4
  _quality_units[i].visible=opened and level>=7
  _runners[i].visible=runner
  _paddles[i].visible=runner
  var pool_color: Color=POOL[i]
  pool_color=pool_color.lightened(minf(.17,level*.018)) if opened else pool_color.lerp(Color("#315864"),.67)
  var mat:=_surfaces[i].material_override as StandardMaterial3D
  mat.albedo_color=pool_color
  for mesh: MeshInstance3D in _borders[i]:
   mesh.visible=(i==selected)
  for mesh: MeshInstance3D in _tank_ripples[i]:
   (mesh.material_override as StandardMaterial3D).albedo_color=pool_color.lightened(.25)
   mesh.visible=opened or mesh==_tank_ripples[i][0] or mesh==_tank_ripples[i][3]

func _process(dt: float) -> void:
 _t+=dt
 for i in range(_sea_ripples.size()):
  var node:=_sea_ripples[i]
  var p:=_ripple_start[i]
  node.position=p+Vector3(sin(_t*.45+i)*.53,0,sin(_t*.3+i*.72)*.30)
  node.scale.x=.64+.35*sin(_t*.76+i)
 for i in range(_tank_ripples.size()):
  var base: Vector3=CENTERS[i]
  if _lock_floats[i].visible:
   var b:=float(i)*.83
   _lock_floats[i].position=base+Vector3(.58+sin(_t*.69+b)*.34,.957+sin(_t*1.72+b)*.047,.30+sin(_t*.42+b)*.23)
   _lock_floats[i].rotation.y=sin(_t*.37+b)*.29
   var lamp:=_signals[i].material_override as StandardMaterial3D
   lamp.emission_energy_multiplier=.31+.24*sin(_t*3.1+b)
  if _paddles[i].visible:
   _paddles[i].rotation.x=fmod(_t*2.7+float(i),TAU)
  for j in range(_tank_ripples[i].size()):
   var mesh: MeshInstance3D=_tank_ripples[i][j]
   var phase:=float(j)*1.82+float(i)*1.17
   mesh.position=base+Vector3(sin(_t*.33+phase)*1.61,.850,cos(_t*.25+phase*1.25)*1.32)
   mesh.scale.x=.57+.40*sin(_t*.92+phase)

func _build_hatchery(p: Vector3) -> void:
 var teal:=Color("#458f89")
 var ink:=Color("#2b5155")
 var coral:=Color("#d76855")
 var dark_coral:=Color("#a6494d")
 var door:=p+Vector3(.66,.62,1.18)
 _add(p+Vector3(0,.15,0),Vector3(4.32,.19,2.65),Color("#684845"))
 _add(p+Vector3(0,.94,0),Vector3(3.88,1.59,2.14),teal)
 for j in range(13):
  var y:=.23+j*.113
  _add(p+Vector3(0,y,1.09),Vector3(3.79,.084,.093),teal.lightened(float(j%3)*.10))
  for d: float in [-1,1]:
   _add(p+Vector3(d*1.95,y,0),Vector3(.083,.084,2.13),teal.darkened(float((j+1)%3)*.10))
 for x: float in [-1.89,1.89]:
  for z: float in [-1.03,1.03]:
   _add(p+Vector3(x,.96,z),Vector3(.17,1.62,.17),Color("#f0af79"))
 _add(door,Vector3(.85,1.16,.13),ink)
 _add(door+Vector3(0,.614,0),Vector3(1.11,.16,.28),Color("#efc383"))
 _add(door+Vector3(-.292,.15,.082),Vector3(.38,.47,.091),Color("#ffc77d"))
 _add(door+Vector3(.122,-.04,.094),Vector3(.1,.11,.08),Color("#efceb5"))
 _add(p+Vector3(-.83,1.04,1.18),Vector3(1.24,.66,.17),ink)
 _add(p+Vector3(-.83,1.04,1.28),Vector3(1.00,.45,.055),Color("#ffd893"))
 _add(p+Vector3(-.83,1.04,1.32),Vector3(.076,.48,.048),Color("#ba7b54"))
 _add(p+Vector3(-.83,.77,1.31),Vector3(1.26,.105,.17),Color("#edb578"))
 for x: float in [-1.92,1.92]:
  _add(p+Vector3(x,1.856,0),Vector3(.123,.193,2.69),dark_coral)
 for z: int in range(6):
  var zz:=-1.24+z*.455
  var h:=1.71+minf(float(z),float(5-z))*.214
  _add(p+Vector3(0,h,zz),Vector3(4.46,.223,.48),dark_coral if z%2 else coral)
  for j in range(9):
   _add(p+Vector3(-2.01+j*.5,h+.112,zz),Vector3(.448,.11,.488),coral.lightened(.10) if (j+z)%4==0 else coral)
 _add(p+Vector3(0,2.301,-.10),Vector3(4.56,.116,.255),Color("#f19167"))
 # Roof ventilator and little amber panel.
 _add(p+Vector3(1.41,2.49,-.40),Vector3(.49,.76,.44),Color("#2c4f55"))
 _add(p+Vector3(1.41,2.91,-.40),Vector3(.61,.15,.59),WHITE)
 _add(p+Vector3(-1.11,1.54,1.39),Vector3(1.55,.37,.11),ink)
 for j in range(7):
  var h: int=[2,2,1,1,1,2,2][j]
  _add(p+Vector3(-1.64+.175*j,1.52,1.456),Vector3(.13,.14,.026),Color("#fc9e7d"))
  if h==2:
   _add(p+Vector3(-1.64+.175*j,1.65,1.456),Vector3(.13,.115,.029),Color("#fc9e7d"))
 # Striped unloading awning.
 for j in range(8):
  var c:=coral if j%2==0 else WHITE
  _add(p+Vector3(-1.28+j*.347,1.19,1.53),Vector3(.34,.08,.23),c)
  _add(p+Vector3(-1.28+j*.347,1.11,1.78),Vector3(.34,.08,.27),c)
  _add(p+Vector3(-1.28+j*.347,1.04,1.94),Vector3(.34,.155,.069),c)
 for j in range(2):
  _beam(p+Vector3(-1.37+2.46*j,.1,1.86),p+Vector3(-1.37+2.46*j,1.15,1.82),.09,Color("#d59268"))
 _crate(p+Vector3(2.28,0,.49),.80,Color("#c59263"))
 _crate(p+Vector3(2.80,0,-.40),.61,Color("#e4a866"))
 _crate(p+Vector3(2.28,.54,.49),.58,Color("#f1c48b"))

func _crate(p: Vector3,s: float,c: Color) -> void:
 _add(p+Vector3(0,.33*s,0),Vector3(s,.55*s,s*.82),c.darkened(.13))
 for j in range(3):
  _add(p+Vector3(0,(.12+.20*j)*s,s*.439),Vector3(s*.95,s*.148,s*.067),c)
  _add(p+Vector3(s*.505,(.12+.20*j)*s,0),Vector3(s*.067,s*.148,s*.86),c)
 for d: float in [-1.0,1.0]:
  _add(p+Vector3(d*.40*s,.31*s,s*.480),Vector3(s*.096,s*.65,s*.043),c.lightened(.19))
 _add(p+Vector3(0,s*.619,0),Vector3(s*1.05,s*.068,s*.92),c.lightened(.18))

func _mangrove(p: Vector3,h: float) -> void:
 var stem:=Color("#624943")
 var root:=Color("#845b4c")
 _add(p+Vector3(0,h*.39,0),Vector3(.36,h*.79,.35),stem)
 _add(p+Vector3(.15,h*.66,-.08),Vector3(.35,h*.34,.33),root)
 for j in range(5):
  var rot:=float(j)*TAU/5.0+.46
  var d:=Vector3(sin(rot),0,cos(rot))
  var s:=p+d*.53+Vector3(0,.16,0)
  var e:=p+d*.12+Vector3(0,h*.51,0)
  _beam(s,e,.14,root)
 var top:=p+Vector3(.10,h*.91,-.06)
 for j in range(7):
  var phase:=(float(j)*2.399)+h
  var d:=Vector3(sin(phase),0,cos(phase))
  var s:=_rng.randf_range(.27,.48)
  var y:=(j%3)*.18
  var t:=top+d*_rng.randf_range(.45,.86)+Vector3(0,y,0)
  _beam(p+Vector3(0,h*.58,0),t,.13,stem)
  _add(t,Vector3(s*2.35,.61,s*2.13),MANGROVE[j%5])
  _add(t+Vector3(.20,.29,-.06),Vector3(s*1.57,.34,s*1.53),MANGROVE[(j+1)%5])
  if j%3==0:
   _add(t+Vector3(.014,-.40,.26),Vector3(.10,.31,.115),Color("#a8df94"))

func _build_harbor() -> void:
 # Processing yard, crates, lumber and a miniature docked delivery skiff.
 _mangrove(Vector3(-6.14,0,-6.98),2.71)
 _mangrove(Vector3(5.94,0,-6.97),2.18)
 _mangrove(Vector3(-6.05,0,4.41),2.26)
 _mangrove(Vector3(6.11,0,4.54),1.85)
 _crate(Vector3(4.69,0,-6.36),1.16,Color("#d8a76a"))
 _crate(Vector3(3.73,0,-6.48),.82,Color("#acc680"))
 _crate(Vector3(4.76,.75,-6.36),.71,Color("#eed58d"))
 _crate(Vector3(-.55,0,4.93),.64,Color("#dea46d"))
 _crate(Vector3(.19,0,4.93),.63,Color("#b2bf88"))
 _crate(Vector3(5.52,0,.03),.66,Color("#dea46d"))
 for i in range(3):
  var p:=Vector3(2.04+i*.58,0,-6.86)
  _add(p+Vector3(0,.29,0),Vector3(.40,.56,.35),Color("#527f7f"))
  _add(p+Vector3(0,.59,0),Vector3(.44,.07,.39),Color("#acd2bb"))
  _add(p+Vector3(0,.14,0),Vector3(.42,.075,.37),Color("#d7c89b"))
  _add(p+Vector3(0,.42,0),Vector3(.42,.075,.37),Color("#d7c89b"))
 for i in range(7):
  _add(Vector3(2.13,-.09,5.67+i*.27),Vector3(2.46,.20,.245),ROUGH[i%ROUGH.size()])
 _pillar(Vector3(1.02,-.08,7.23),.58,.21)
 _pillar(Vector3(3.23,-.08,7.23),.58,.21)
 _beam(Vector3(3.23,.28,7.23),Vector3(4.08,-.28,7.74),.063,WHITE)
 var p:=Vector3(5.24,-.93,6.52)
 var hull:=Color("#4f8391")
 var trim:=Color("#8ac8bc")
 _add(p,Vector3(1.4,.39,3.71),hull.darkened(.24))
 _add(p+Vector3(0,.12,0),Vector3(1.58,.24,3.30),hull)
 _add(p+Vector3(0,.12,-1.89),Vector3(1.07,.23,.55),hull)
 _add(p+Vector3(0,.16,-2.14),Vector3(.55,.22,.28),hull)
 _add(p+Vector3(0,.254,.26),Vector3(1.44,.14,2.72),Color("#dba77d"))
 _add(p+Vector3(-.743,.352,.01),Vector3(.12,.21,3.29),trim)
 _add(p+Vector3(.743,.352,.01),Vector3(.12,.21,3.29),trim)
 _add(p+Vector3(0,.42,.49),Vector3(1.12,.14,.32),Color("#684e50"))
 _add(p+Vector3(0,.42,-.57),Vector3(1.12,.14,.32),Color("#684e50"))
 _add(p+Vector3(.29,.49,1.51),Vector3(.58,.42,.49),hull.darkened(.38))
 _crate(p+Vector3(-.30,.32,-1.06),.61,Color("#dca96c"))
 # Small shoreline shells and three beacons.
 for i in range(14):
  var x:=_rng.randf_range(-6.7,6.7)
  var z:=_rng.randf_range(5.62,6.16)
  _add(Vector3(x,-.34,z),Vector3(.23,.18,.17),WHITE.lerp(Color("#f4a290"),float(i%3)*.3))
 for i in range(3):
  var b:=Vector3(-6.0+i*5.7,0,-7.76)
  _add(b+Vector3(0,.60,0),Vector3(.11,1.15,.11),DARK_WOOD)
  _add(b+Vector3(0,1.24,0),Vector3(.36,.24,.31),Color("#ffd586"))
  _add(b+Vector3(0,1.41,0),Vector3(.43,.11,.38),Color("#86594a"))
