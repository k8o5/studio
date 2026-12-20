extends Node3D
## Shared, real 3D voxel models (not sprites). Each part is one MultiMesh across all tanks.

const CENTERS := [Vector3(-3.0,0.0,2.4), Vector3(3.0,0.0,2.4), Vector3(-3.0,0.0,-3.0), Vector3(3.0,0.0,-3.0)]
const START_COLORS := [Color("#ff795f"), Color("#fbc45d"), Color("#a6ee88"), Color("#b998ff")]
const MAX_FISH := 44
const MAX_BUBBLES := 136
const CADENCE := 1.0/30.0
const CORE := 0
const TAIL := 1
const FACE := 2
const LEGS := 3
const BUBBLES := 4

var schools: Array[Dictionary] = []
var parts: Array[MultiMesh] = []
var effects: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var selection := 0
var time := 0.0
var accumulator := CADENCE
var initialized := false

func _ready() -> void:
 rng.seed = 756901
 for i in range(CENTERS.size()):
  schools.append({"count":5 if i==0 else 0,"color":START_COLORS[i],"growth":0.0,"level":1,"revealed":i==0})
 _install()
 initialized=true
 _pose()

func set_tank_state(states:Array, selected:int) -> void:
 selection=clampi(selected,0,3)
 if not initialized:
  return
 for i in range(mini(states.size(),CENTERS.size())):
  if not states[i] is Dictionary:
   continue
  var input: Dictionary=states[i]
  var revealed:=bool(input.get("unlocked",i==0))
  var level:=maxi(1,int(input.get("level",1)))
  var stock:=float(input.get("stock",0))
  var capacity:=maxf(1.0,float(input.get("capacity",1)))
  var growth:=clampf(float(input.get("progress",0.0)),0.0,1.0)
  var color: Color=START_COLORS[i]
  var raw: Variant=input.get("color")
  if raw is Color:
   color=raw as Color
  elif raw is String:
   color=Color.from_string(raw,color)
  # Maintain a strong hue/readable silhouette even in a bright pond.
  color=color.lerp(START_COLORS[i],0.28)
  color=Color.from_hsv(color.h,clampf(color.s,.44,.84),maxf(.75,color.v))
  var fish:=4+mini(3,(level-1)/2)+roundi(3*clampf(stock/capacity,0.0,1.0))
  schools[i]={"count":fish if revealed else 0,"color":color,"growth":growth,"level":level,"revealed":revealed}

func celebrate(tank_index:int,kind:String) -> void:
 if not initialized:
  return
 var i:=clampi(tank_index,0,3)
 var tint: Color=schools[i].color
 var count:=11
 match kind:
  "feed","boost","nurture":
   tint=Color("#ffdc7f")
   count=11
  "harvest","sale","sell","order":
   tint=Color("#faffad")
   count=17
  "unlock","discover","rare","collection":
   tint=Color("#dcaeff")
   count=23
  "upgrade","automate","research":
   tint=Color("#b5fff1")
   count=18
  _:
   count=8
 for j in range(count):
  if effects.size()>=90:
   effects.pop_front()
  var a:=rng.randf_range(0.0,TAU)
  var d:=rng.randf_range(0.0,.62)
  var base: Vector3=CENTERS[i]
  var duration:=rng.randf_range(.62,1.16)
  effects.append({
   "pos":base+Vector3(cos(a)*d,.99,sin(a)*d),
   "vel":Vector3(cos(a)*rng.randf_range(.28,1.02),rng.randf_range(.55,1.45),sin(a)*rng.randf_range(.28,1.02)),
   "size":rng.randf_range(.045,.126),"life":duration,"max_life":duration,"color":tint.lightened(rng.randf_range(0,.35))
  })

func _process(delta:float) -> void:
 if not initialized:
  return
 var dt:=minf(delta,.10)
 time+=dt
 accumulator+=dt
 if accumulator<CADENCE:
  return
 var step:=minf(accumulator,.15)
 accumulator=fmod(accumulator,CADENCE)
 for i in range(effects.size()-1,-1,-1):
  var e: Dictionary=effects[i]
  e.life=float(e.life)-step
  if e.life<=0:
   effects.remove_at(i)
  else:
   var p: Vector3=e.pos
   var v: Vector3=e.vel
   e.pos=p+v*step
   e.vel=v*pow(.70,step)+Vector3(0,.32,0)*step
 _pose()

func _material(soft:bool=false) -> StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true
 m.vertex_color_is_srgb=true
 m.roughness=.76
 if soft:
  m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 return m

func _install() -> void:
 # Local +X is the head. All detail is physical geometry.
 var shell := SurfaceTool.new()
 var tail := SurfaceTool.new()
 var head := SurfaceTool.new()
 var fins := SurfaceTool.new()
 for s: SurfaceTool in [shell,tail,head,fins]:
  s.begin(Mesh.PRIMITIVE_TRIANGLES)
 var upper:=Color("#fff7ef")
 var lower:=Color("#b58c87")
 var groove:=Color("#b58c94")
 var white:=Color.WHITE
 # A tall near head, compact ridged abdomen, the tapered back of the shell.
 _cube(shell,Vector3(.32,.08,0),Vector3(.46,.43,.48),white)
 _cube(shell,Vector3(.31,.28,0),Vector3(.32,.10,.41),upper)
 _cube(shell,Vector3(.32,-.13,0),Vector3(.39,.11,.41),lower)
 _cube(shell,Vector3(.555,.09,0),Vector3(.13,.21,.33),upper)
 _cube(shell,Vector3(.61,.17,0),Vector3(.145,.055,.12),Color("#ffe9c9"))
 _cube(shell,Vector3(.015,.005,0),Vector3(.20,.36,.41),upper)
 _cube(shell,Vector3(-.105,-.04,0),Vector3(.10,.30,.34),groove)
 _cube(shell,Vector3(-.205,-.085,0),Vector3(.14,.28,.33),upper)
 _cube(shell,Vector3(-.285,-.13,0),Vector3(.07,.22,.28),groove)
 # Tail pivots at x=-0.26 so the motion reads as a flick, not as the whole model wobbling.
 _cube(tail,Vector3(-.045,-.022,0),Vector3(.14,.197,.26),white)
 _cube(tail,Vector3(-.145,-.079,0),Vector3(.10,.139,.225),groove)
 _cube(tail,Vector3(-.235,-.095,0),Vector3(.14,.102,.196),white)
 _cube(tail,Vector3(-.330,-.058,0),Vector3(.15,.077,.245),upper)
 _cube(tail,Vector3(-.370,-.032,0),Vector3(.157,.071,.15),upper)
 for side_i in [-1,1]:
  var side:=float(side_i)
  _cube(tail,Vector3(-.293,-.048,side*.132),Vector3(.14,.08,.105),upper,Quaternion(Vector3.UP,side*.29))
  _cube(tail,Vector3(-.388,-.008,side*.186),Vector3(.104,.071,.095),white,Quaternion(Vector3.UP,side*.29))
  # High-contrast protruding voxel eyes, cream catchlight, then terraced cream antenna.
  _cube(head,Vector3(.417,.243,side*.259),Vector3(.135,.145,.125),Color("#ffdabd"))
  _cube(head,Vector3(.445,.261,side*.325),Vector3(.103,.116,.061),Color("#202438"))
  _cube(head,Vector3(.472,.294,side*.360),Vector3(.036,.038,.023),Color("#fff9e3"))
  _beam(head,Vector3(.564,.167,side*.113),Vector3(.742,.189,side*.22),.046,Color("#ffe0ad"))
  _beam(head,Vector3(.726,.188,side*.213),Vector3(.863,.254,side*.309),.040,Color("#ffdab0"))
  _beam(head,Vector3(.846,.250,side*.297),Vector3(.990,.284,side*.348),.027,Color("#fff0cb"))
  _beam(head,Vector3(.50,.077,side*.17),Vector3(.73,.043,side*.275),.027,Color("#f1ab8c"))
  # Alternating downward feet stay attached at a common paddle pivot.
  for i in range(3):
   var x:=.28-float(i)*.146
   var z:=.16-float(i)*.015
   _beam(fins,Vector3(x,0,side*z),Vector3(x-.071,-.149,side*(z+.082)),.064,upper)
   _beam(fins,Vector3(x-.073,-.147,side*(z+.079)),Vector3(x-.139,-.161,side*(z+.151)),.045,lower)
  _beam(fins,Vector3(.407,.006,side*.171),Vector3(.538,-.10,side*.303),.081,white)
  _cube(fins,Vector3(.580,-.093,side*.317),Vector3(.125,.075,.104),upper)
  _cube(fins,Vector3(.666,-.091,side*.317),Vector3(.062,.061,.071),white)
 for s: SurfaceTool in [shell,tail,head,fins]:
  s.index()
  var mesh:=s.commit()
  mesh.surface_set_material(0,_material())
  parts.append(_multi(mesh,MAX_FISH))
 var foam := SurfaceTool.new()
 foam.begin(Mesh.PRIMITIVE_TRIANGLES)
 _cube(foam,Vector3.ZERO,Vector3.ONE,Color.WHITE)
 foam.index()
 var bubble_mesh:=foam.commit()
 bubble_mesh.surface_set_material(0,_material(true))
 parts.append(_multi(bubble_mesh,MAX_BUBBLES))

func _multi(mesh:Mesh,budget:int) -> MultiMesh:
 var mm:=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.use_colors=true
 mm.mesh=mesh
 mm.instance_count=budget
 mm.visible_instance_count=0
 mm.custom_aabb=AABB(Vector3(-7,-.5,-7),Vector3(14,5,14))
 var draw:=MultiMeshInstance3D.new()
 draw.multimesh=mm
 draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(draw)
 return mm

func _pose() -> void:
 var visible_fish:=0
 var visible_bubbles:=0
 for i in range(schools.size()):
  var school: Dictionary=schools[i]
  var count:=int(school.count)
  var base: Vector3=CENTERS[i]
  var tint: Color=school.color
  for j in range(count):
   if visible_fish>=MAX_FISH:
    break
   var n:=float(j)
   var speed:=.61+fmod(n*.179,.32)
   var theta:=time*speed+(n+1)*TAU/float(maxi(1,count))+float(i)*.63
   # Two smooth courses, with slight asymmetry so shrimp do not all swim in parade formation.
   var rx:=1.29 if j%3!=2 else .85
   var rz:=.86 if j%3!=1 else .59
   var dx:=cos(theta)*rx+.14*sin(theta*1.92+n)
   var dz:=sin(theta)*rz+.13*cos(theta*1.73+n)
   var vx:=-sin(theta)*rx+.27*cos(theta*1.92+n)
   var vz:=cos(theta)*rz-.225*sin(theta*1.73+n)
   var yaw:=-atan2(vz,vx)
   var wave:=sin(time*4.8+n*1.41)
   var roll:=cos(time*3.4+n*1.2)*.10
   var scale_v:=(.66+.055*float((j+1)%4))*(.99 if i==selection else .91)
   if j==0:
    scale_v*=1.22
   var y:=1.035+.045*wave+.045*float(j%3)
   var body:=Basis(Vector3.UP,yaw)*Basis(Vector3.FORWARD,roll)*Basis.from_scale(Vector3.ONE*scale_v)
   var tr:=Transform3D(body,base+Vector3(dx,y,dz))
   var tail_tr:=tr*Transform3D(Basis(Vector3.FORWARD,.24*wave)*Basis(Vector3.UP,.27*sin(time*6.2+n)),Vector3(-.294,-.124,0))
   var flipper_tr:=tr*Transform3D(Basis(Vector3.RIGHT,.32*sin(time*9.0+n*.83)),Vector3(0,-.139,0))
   var body_color:=tint.lerp(Color("#ffedc9"),float(j%4)*.078)
   parts[CORE].set_instance_transform(visible_fish,tr)
   parts[CORE].set_instance_color(visible_fish,body_color)
   parts[TAIL].set_instance_transform(visible_fish,tail_tr)
   parts[TAIL].set_instance_color(visible_fish,body_color.lerp(Color("#ffd8ad"),.12))
   parts[FACE].set_instance_transform(visible_fish,tr)
   parts[FACE].set_instance_color(visible_fish,Color.WHITE)
   parts[LEGS].set_instance_transform(visible_fish,flipper_tr)
   parts[LEGS].set_instance_color(visible_fish,body_color.darkened(.1))
   visible_fish+=1
  if count>0:
   for j in range(4):
    var cycle:=fposmod(time*.46+float(j)*.29+float(i)*.19,1.0)
    var phase:=time*.45+float(j)*2.399
    var center:=base+Vector3(cos(phase)*1.48,.92+cycle*.36,sin(phase)*.93)
    var size:=.042+sin(cycle*PI)*.050
    _bubble(visible_bubbles, center,size,Color("#b4fff5").lerp(tint,.21),phase)
    visible_bubbles+=1
 for n in range(effects.size()):
  if visible_bubbles>=MAX_BUBBLES:
   break
  var e: Dictionary=effects[n]
  var intensity:=clampf(float(e.life)/float(e.max_life),0,1)
  _bubble(visible_bubbles,e.pos,float(e.size)*intensity,e.color,time*4.0+float(n))
  visible_bubbles+=1
 for p in range(4):
  parts[p].visible_instance_count=visible_fish
 parts[BUBBLES].visible_instance_count=visible_bubbles

func _bubble(slot:int,pos:Vector3,size:float,tint:Color,angle:float) -> void:
 var b:=Basis(Vector3.UP,angle)*Basis(Vector3.FORWARD,angle*.39)*Basis.from_scale(Vector3.ONE*maxf(.001,size))
 parts[BUBBLES].set_instance_transform(slot,Transform3D(b,pos))
 parts[BUBBLES].set_instance_color(slot,tint)

func _beam(st:SurfaceTool,a:Vector3,b:Vector3,thickness:float,color:Color) -> void:
 var d:=b-a
 _cube(st,(a+b)*.5,Vector3(d.length()+thickness*.37,thickness,thickness),color,Quaternion(Vector3.RIGHT,d.normalized()))

func _cube(st:SurfaceTool,center:Vector3,s:Vector3,c:Color,q:=Quaternion.IDENTITY) -> void:
 var h:=s*.5
 var p: Array[Vector3]=[
  Vector3(-h.x,-h.y,-h.z),Vector3(h.x,-h.y,-h.z),Vector3(h.x,h.y,-h.z),Vector3(-h.x,h.y,-h.z),
  Vector3(-h.x,-h.y,h.z),Vector3(h.x,-h.y,h.z),Vector3(h.x,h.y,h.z),Vector3(-h.x,h.y,h.z)]
 # Godot expects clockwise front faces. The paired normal points outward.
 var f: Array[Array]=[[0,1,2,3],[5,4,7,6],[4,0,3,7],[1,5,6,2],[3,2,6,7],[4,5,1,0]]
 var normals: Array[Vector3]=[Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.DOWN]
 for i in range(6):
  var n:Vector3=normals[i]
  var shade:=.85
  if i==4:
   shade=1.0
  elif i==5:
   shade=.70
  elif i==1 or i==3:
   shade=.92
  var color:=Color(c.r*shade,c.g*shade,c.b*shade,c.a)
  var points: Array=f[i]
  for j in [0,1,2,0,2,3]:
   st.set_color(color)
   st.set_normal(q*n)
   st.add_vertex(center+q*p[int(points[j])])
