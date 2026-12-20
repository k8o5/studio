extends Node3D
## Low-cost open-air voxel particles for hatches, feed and discoveries.
const LIMIT:=120
var particles: Array[Dictionary]=[]
var cloud: MultiMeshInstance3D
var paint: RandomNumberGenerator=RandomNumberGenerator.new()
func _ready() -> void:
 paint.seed=471813
 var m:=StandardMaterial3D.new()
 m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 m.vertex_color_use_as_albedo=true
 m.vertex_color_is_srgb=true
 var box:=BoxMesh.new()
 box.material=m
 box.size=Vector3.ONE
 var instances:=MultiMesh.new()
 instances.mesh=box
 instances.transform_format=MultiMesh.TRANSFORM_3D
 instances.use_colors=true
 instances.instance_count=LIMIT
 instances.visible_instance_count=0
 cloud=MultiMeshInstance3D.new()
 cloud.multimesh=instances
 cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 cloud.custom_aabb=AABB(Vector3(-16,-4,-16),Vector3(32,16,32))
 add_child(cloud)

func splash(p: Vector3,color:Color,kind:String) -> void:
 var amt:=30 if kind=="discover" else 22 if kind=="upgrade" or kind=="unlock" else 14 if kind=="harvest" else 12
 var apex:=2.5 if kind=="discover" else 1.65 if kind=="upgrade" or kind=="unlock" else .85
 var lasting:=1.00 if kind=="discover" else .73
 var gold:=Color("#fff0a5")
 var foam:=Color("#c4fff3")
 for i in range(amt):
  if particles.size()>=LIMIT:break
  var a:=TAU*float(i)/float(amt)+paint.randf_range(-.11,.11)
  var r:=paint.randf_range(.4,2.4)
  var v:=Vector3(cos(a)*r,paint.randf_range(apex,apex*1.78),sin(a)*r)
  var c:=color if i%3==0 else (gold if kind in ["harvest","upgrade","discover","unlock"] and i%3==1 else foam)
  var random_p:=Vector3(paint.randf_range(-.24,.24),0.0,paint.randf_range(-.18,.18))
  particles.append({"pos":p+random_p,"vel":v,"life":lasting*paint.randf_range(.69,1.22),"life0":lasting,"color":c,"scale":paint.randf_range(.07,.17),"rot":paint.randf_range(0,TAU)})
func _process(dt: float)->void:
 if not is_instance_valid(cloud):return
 var k:=0
 for i in range(particles.size()-1,-1,-1):
  var d:=particles[i]
  d.life=float(d.life)-dt
  if d.life<=0.0:
   particles.remove_at(i)
   continue
  d.vel=Vector3(d.vel)+Vector3(0,-5.7*dt,0)
  d.pos=Vector3(d.pos)+Vector3(d.vel)*dt
  d.rot=float(d.rot)+dt*3.1
  var p:=Vector3(d.pos)
  var size:=float(d.scale)*minf(1.0,clampf(float(d.life)/float(d.life0),0.0,1.0)*2.7)
  if p.y<.53:size*=.42
  var b:=Basis(Vector3(0.56,0.68,0.47).normalized(),float(d.rot)).scaled(Vector3.ONE*size)
  cloud.multimesh.set_instance_transform(k,Transform3D(b,p))
  cloud.multimesh.set_instance_color(k,Color(d.color))
  k+=1
 cloud.multimesh.visible_instance_count=k
