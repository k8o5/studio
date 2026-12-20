extends RefCounted
## Pure, local economy for the four physical Tideworks tanks.

const SAVE_PATH := "user://tideworks_farm_v1.json"
const MAX_OFFLINE := 21600.0
const MAX_LEVEL := 30
const MAX_RESEARCH := 10
const BANK_MAX := 1000000000
const FOCUS_WAIT := 30.0
const FOCUS := {
 "balanced":{"label":"Balanced","detail":"Standard hatch, yield and price","rate":1.0,"sale":1.0,"batch":1.0,"trait":[0,0,0]},
 "growth":{"label":"Growth","detail":"22% shorter cycles · rarer morphs take longer","rate":.78,"sale":1.0,"batch":1.0,"trait":[2,4,7]},
 "market":{"label":"Market","detail":"+55% value on new hatches · 20% longer cycles","rate":1.20,"sale":1.55,"batch":1.0,"trait":[0,0,0]},
 "glow":{"label":"Glow","detail":"Discover morphs earlier · smaller hatch batches","rate":1.0,"sale":1.0,"batch":.77,"trait":[-1,-3,-6]}
}
const TANKS := [
 {"name":"Shallows", "species":"Coral Cherry", "color":"#fb7e7e", "cost":0, "batch":4, "rate":10.0, "value":9, "space":24, "upgrade":62, "automation":310},
 {"name":"Glow Lagoon", "species":"Moon Glass", "color":"#75ebff", "cost":260, "batch":5, "rate":13.0, "value":16, "space":29, "upgrade":135, "automation":660},
 {"name":"Kelp Hatchery", "species":"Leaf Dancer", "color":"#b9ed71", "cost":1060, "batch":6, "rate":16.0, "value":26, "space":34, "upgrade":270, "automation":1310},
 {"name":"Crystal Reef", "species":"Sun Ember", "color":"#ffcb71", "cost":3540, "batch":7, "rate":21.0, "value":43, "space":43, "upgrade":500, "automation":2460}
]
const MORPHS := [
 [{"name":"Peach Soda","color":"#ffbb9b"},{"name":"Cinder Stripe","color":"#ff6251"},{"name":"Rose Quartz","color":"#ff8bdf"}],
 [{"name":"Mint Bubble","color":"#87ffe0"},{"name":"Blue Comet","color":"#7d9fff"},{"name":"Polar Halo","color":"#dec6ff"}],
 [{"name":"Lemon Curl","color":"#ffed76"},{"name":"Orchid Fern","color":"#ed98ff"},{"name":"Jade Crown","color":"#50ffd6"}],
 [{"name":"Honey Band","color":"#f9a758"},{"name":"Dawn Opal","color":"#ffe6c9"},{"name":"Solar Nova","color":"#fff485"}]
]

var _tanks: Array[Dictionary] = []
var _cash := 30
var _research := 0
var _collection: Array[String] = []
var _order_id := 0
var _order_tank := 0
var _orders := 0
var _shipped := 0
var _hatched := 0
var _lifetime := 0
var _offline_cash := 0
var _offline_secs := 0
var _offline_stock := 0
var _persist := true
var _changed := false
var _salvage_wait := 0.0
var _salvaged := 0

func start(now: float, read_save: bool=true) -> void:
 _reset()
 _persist = read_save
 if not read_save or not FileAccess.file_exists(SAVE_PATH):
  return
 var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
 if not raw is Dictionary or int(raw.get("v",0))!=1:
  return
 _cash = clampi(int(raw.get("cash",30)),0,BANK_MAX)
 _research = clampi(int(raw.get("research",0)),0,MAX_RESEARCH)
 _order_id = maxi(0,int(raw.get("order_id",0)))
 _order_tank = clampi(int(raw.get("order_tank",0)),0,3)
 _orders = maxi(0,int(raw.get("orders",0)))
 _shipped = maxi(0,int(raw.get("shipped",0)))
 _hatched = maxi(0,int(raw.get("hatched",0)))
 _lifetime = maxi(0,int(raw.get("lifetime",0)))
 _offline_cash = clampi(int(raw.get("offline_cash",0)),0,BANK_MAX)
 _offline_secs = clampi(int(raw.get("offline_secs",0)),0,int(MAX_OFFLINE))
 _offline_stock = maxi(0,int(raw.get("offline_stock",0)))
 _salvaged = maxi(0,int(raw.get("salvaged",0)))
 _salvage_wait = clampf(float(raw.get("salvage_wait",0)),0.0,30.0)
 var saved: Variant = raw.get("tanks",[])
 if saved is Array:
  for i in range(mini(4,saved.size())):
   var entry: Variant = saved[i]
   if not entry is Dictionary:
    continue
   var t := _tanks[i]
   t.unlocked = i==0 or bool(entry.get("unlocked",false))
   t.level = clampi(int(entry.get("level",1)),1,MAX_LEVEL)
   t.auto = bool(entry.get("auto",false)) and t.unlocked
   t.morph = clampi(int(entry.get("morph",-1)),-1,2)
   t.cycles = maxi(0,int(entry.get("cycles",0)))
   var style := String(entry.get("focus","balanced"))
   t.focus = style if FOCUS.has(style) else "balanced"
   t.focus_wait = clampf(float(entry.get("focus_wait",0)),0.0,FOCUS_WAIT)
   t.timer = clampf(float(entry.get("timer",0)),0.0,_period(i))
   t.feed = clampf(float(entry.get("feed",0)),0.0,4.0)
   t.stock = clampi(int(entry.get("stock",0)),0,_capacity(i))
   # V1 valued its entire inventory at the current base unit price. Keep that value on migration.
   t.stock_value = clampi(int(entry.get("stock_value",int(t.stock)*_base_value(i))),0,BANK_MAX) if int(t.stock)>0 else 0
   _remember_species(i)
 if not bool(_tanks[_order_tank].unlocked):
  _order_tank=0
 var last := float(raw.get("saved_at",now))
 var away := clampf(now-last,0.0,MAX_OFFLINE)
 if last>0 and away>0 and away<15.0:
  _salvage_wait=maxf(0.0,_salvage_wait-away)
  for t in _tanks:
   t.focus_wait=maxf(0.0,float(t.focus_wait)-away)
 if last>0 and away>=15.0:
  var before := _stock_total()
  _advance(away,true)
  _offline_secs=mini(int(MAX_OFFLINE),_offline_secs+int(away))
  _offline_stock=maxi(0,_offline_stock+_stock_total()-before)
  _changed=true
  # Persist the new timestamp and unclaimed settlement; reopening never duplicates it.
  save(now)

func _reset() -> void:
 _tanks.clear()
 for i in range(4):
  _tanks.append({"unlocked":i==0,"level":1,"stock":0,"stock_value":0,"timer":0.0,"feed":0.0,"auto":false,"cycles":0,"morph":-1,"focus":"balanced","focus_wait":0.0})
 _cash=30
 _research=0
 _collection.assign([String(TANKS[0].species)])
 _order_id=0
 _order_tank=0
 _orders=0
 _shipped=0
 _hatched=0
 _lifetime=0
 _offline_cash=0
 _offline_secs=0
 _offline_stock=0
 _changed=false
 _salvage_wait=0.0
 _salvaged=0

func save(now: float) -> void:
 if not _persist or now<=0:
  return
 var snapshot := {"v":1,"saved_at":now,"tanks":_tanks,"cash":_cash,"research":_research,"order_id":_order_id,"order_tank":_order_tank,"orders":_orders,"shipped":_shipped,"hatched":_hatched,"lifetime":_lifetime,"offline_cash":_offline_cash,"offline_secs":_offline_secs,"offline_stock":_offline_stock,"salvage_wait":_salvage_wait,"salvaged":_salvaged}
 var temp := FileAccess.open(SAVE_PATH+".tmp",FileAccess.WRITE)
 if temp==null:
  return
 temp.store_string(JSON.stringify(snapshot))
 temp.close()
 if DirAccess.rename_absolute(SAVE_PATH+".tmp",SAVE_PATH)==OK:
  _changed=false

func tick(seconds: float) -> void:
 if seconds<=0.0 or not is_finite(seconds):
  return
 _advance(minf(seconds,MAX_OFFLINE),false)

func _advance(seconds: float, away: bool) -> void:
 _salvage_wait=maxf(0.0,_salvage_wait-seconds)
 for i in range(4):
  var t := _tanks[i]
  if not bool(t.unlocked):
   continue
  t.feed=maxf(0.0,float(t.feed)-seconds)
  t.focus_wait=maxf(0.0,float(t.focus_wait)-seconds)
  t.timer=float(t.timer)+seconds
  var period := _period(i)
  if float(t.timer)<period:
   continue
  if not away and not bool(t.auto) and int(t.stock)>=_capacity(i):
   t.timer=period
   continue
  var count := floori(float(t.timer)/period)
  t.timer=fmod(float(t.timer),period)
  for n in range(count):
   _hatch(i,away)
   if not away and not bool(t.auto) and int(t.stock)>=_capacity(i):
    if n+1<count:
     t.timer=period
    break

func _hatch(i: int, away: bool) -> void:
 var t := _tanks[i]
 var room := _capacity(i)-int(t.stock)
 var yield_count := _batch(i)
 var grew := mini(room,yield_count)
 t.stock=int(t.stock)+grew
 if grew>0:
  _hatched+=grew
  t.cycles=int(t.cycles)+1
  _look_for_morph(i)
  t.stock_value=mini(BANK_MAX,int(t.stock_value)+grew*_value(i))
 if bool(t.auto):
  # Keep a buffer for contracts. Runner sells one batch only after the tank fills past the mark.
  var threshold := ceili(float(_capacity(i))*0.66)
  if int(t.stock)>=threshold:
   var sale := mini(int(t.stock),yield_count)
   var revenue := _take_stock(i,sale)
   _shipped+=sale
   _credit(revenue,away)
 elif away and grew<yield_count:
  # Offline harbour crew recovers a quarter of surplus instead of wasting it.
  var overflow := yield_count-grew
  _hatched+=overflow
  _shipped+=overflow
  _credit(maxi(1,floori(float(overflow*_value(i))*.25)),true)
 _changed=true

func _look_for_morph(i: int) -> void:
 var t := _tanks[i]
 var which := int(t.morph)+1
 if which>=3:
  return
 var thresholds := [3+i,8+i*2,16+i*3]
 var focus_shift := int(FOCUS[t.focus].trait[which])
 if int(t.cycles)>=maxi(which+2,int(thresholds[which])+focus_shift-_research):
  t.morph=which
  _remember_species(i)

func _remember_species(i: int) -> void:
 var t := _tanks[i]
 if not bool(t.unlocked):
  return
 var base := String(TANKS[i].species)
 if not _collection.has(base):
  _collection.append(base)
 for k in range(int(t.morph)+1):
  var label := String(MORPHS[i][k].name)
  if not _collection.has(label):
   _collection.append(label)

func _credit(amount: int, away: bool=false) -> void:
 if away:
  _offline_cash=mini(BANK_MAX,_offline_cash+amount)
 else:
  _cash=mini(BANK_MAX,_cash+amount)
 _lifetime+=amount
 _changed=true

func _period(i: int) -> float:
 return maxf(1.9,float(TANKS[i].rate)*float(FOCUS[_tanks[i].focus].rate)/(1.0+0.094*float(int(_tanks[i].level)-1)+0.048*float(_research)))

func _capacity(i: int) -> int:
 return int(TANKS[i].space)+4*(int(_tanks[i].level)-1)+2*_research

func _batch(i: int) -> int:
 var regular := int(TANKS[i].batch)+floori(float(int(_tanks[i].level)-1)*.66)+floori(float(_research)*.5)
 return maxi(1,floori(float(regular)*float(FOCUS[_tanks[i].focus].batch)))

func _base_value(i: int) -> int:
 return int(TANKS[i].value)+2*(int(_tanks[i].level)-1)+2*(int(_tanks[i].morph)+1)+_research

func _value(i: int) -> int:
 return maxi(1,roundi(float(_base_value(i))*float(FOCUS[_tanks[i].focus].sale)))

func _held_sale(i: int, qty: int) -> int:
 var t := _tanks[i]
 var have := int(t.stock)
 if qty<=0 or have<=0:
  return 0
 if qty>=have:
  return int(t.stock_value)
 return floori(float(t.stock_value)*float(qty)/float(have))

func _take_stock(i: int, qty: int) -> int:
 var t := _tanks[i]
 var paid := _held_sale(i,qty)
 t.stock=maxi(0,int(t.stock)-qty)
 t.stock_value=maxi(0,int(t.stock_value)-paid) if int(t.stock)>0 else 0
 return paid

func _upgrade_cost(i: int) -> int:
 return ceili(float(TANKS[i].upgrade)*pow(1.48,float(int(_tanks[i].level)-1)))

func _lab_cost() -> int:
 return ceili(420.0*pow(2.05,float(_research)))

func _order_need() -> int:
 return 6+2*_order_tank+mini(12,_order_id/2)

func _order_extra() -> int:
 return 32+25*_order_tank+mini(135,_orders*7)

func _order_sale() -> int:
 var needed := _order_need()
 var held := int(_tanks[_order_tank].stock)
 return _held_sale(_order_tank,mini(needed,held))+maxi(0,needed-held)*_value(_order_tank)

func _order_bonus() -> int:
 return _order_sale()+_order_extra()

func _stock_total() -> int:
 var amount := 0
 for t in _tanks:
  amount+=int(t.stock)
 return amount

func _highest_unlocked() -> int:
 for i in range(3,-1,-1):
  if bool(_tanks[i].unlocked):
   return i
 return 0

func _offer(label: String,detail: String,enabled: bool,cost: int=0) -> Dictionary:
 return {"label":label,"detail":detail,"enabled":enabled,"cost":cost}

func _actions(i: int) -> Dictionary:
 var t := _tanks[i]
 var open := bool(t.unlocked)
 var upgrade := _upgrade_cost(i)
 var automation := int(TANKS[i].automation)
 var unlock := int(TANKS[i].cost)
 var research := _lab_cost()
 var need := _order_need()
 var next_open := i==0 or bool(_tanks[i-1].unlocked)
 var feed_detail := "First hatch in 4s or less" if int(t.cycles)==0 else "Advance one hatch by 4s"
 if float(t.feed)>0.0:
  feed_detail="Ready in %ds"%ceili(float(t.feed))
 elif int(t.stock)>=_capacity(i):
  feed_detail="Sell stock to make room"
 var order_stock := int(_tanks[_order_tank].stock)
 var offers := {
  "feed":_offer("Feed",feed_detail,open and int(t.stock)<_capacity(i) and float(t.feed)<=0.0),
  "harvest":_offer("Sell batch","%d shrimp · +%d shells"%[int(t.stock),int(t.stock_value)],open and int(t.stock)>0),
  "upgrade":_offer("Upgrade","%d shells · faster & bigger hatches"%upgrade if int(t.level)<MAX_LEVEL else "Max level",open and int(t.level)<MAX_LEVEL and _cash>=upgrade,upgrade),
  "unlock":_offer("Open pond",("Open the previous pond first" if not next_open else "%d shells · new shrimp species"%unlock),not open and next_open and _cash>=unlock,unlock),
  "automate":_offer("Hire runner","Working · leaves shrimp for orders" if t.auto else "%d shells · auto-sells surplus"%automation,open and not t.auto and _cash>=automation,automation),
  "order":_offer("Ship order","%d/%d shrimp · %d shells (+%d bonus)"%[mini(order_stock,need),need,_order_bonus(),_order_extra()],order_stock>=need),
  "claim_offline":_offer("Collect return","+%d shells · %d shrimp stocked"%[_offline_cash,_offline_stock],_offline_secs>0),
  "research":_offer("Reef lab","%d shells · boost every pond"%research if _research<MAX_RESEARCH else "Max research",_highest_unlocked()>=1 and _research<MAX_RESEARCH and _cash>=research,research)
 }
 for key: String in FOCUS:
  var label := String(FOCUS[key].label)
  var detail := String(FOCUS[key].detail)
  if String(t.focus)==key:
   detail="Selected · "+detail
  elif float(t.focus_wait)>0.0:
   detail="Switch in %ds · %s"%[ceili(float(t.focus_wait)),detail]
  offers["focus_"+key]=_offer(label,detail,open and String(t.focus)!=key and float(t.focus_wait)<=0.0)
 return offers

func get_view(selected: int) -> Dictionary:
 var index := clampi(selected,0,3)
 var stocks: Array[Dictionary] = []
 for i in range(4):
  var t := _tanks[i]
  var sp: Dictionary = TANKS[i] if int(t.morph)<0 else MORPHS[i][int(t.morph)]
  var species := String(sp.get("species",sp.name))
  stocks.append({
   "unlocked":bool(t.unlocked),"level":int(t.level),"name":String(TANKS[i].name),
   "species":species,"stock":int(t.stock),"capacity":_capacity(i),
   "progress":clampf(float(t.timer)/_period(i),0.0,1.0),"color":Color(String(sp.color)),
   "auto":bool(t.auto),"period":_period(i),"batch":_batch(i),"value":_value(i),
   "focus":String(t.focus),"focus_wait":float(t.focus_wait),"cycles":int(t.cycles),
   "hatch_eta":maxf(0.0,_period(i)-float(t.timer)),
   "stock_value":int(t.stock_value),"full":int(t.stock)>=_capacity(i)
  })
 var t := _tanks[index]
 var highest := _highest_unlocked()
 var need := _order_need()
 var order_stock := int(_tanks[_order_tank].stock)
 var summary := "%s · %d shrimp every %.1fs"%[stocks[index].species,_batch(index),_period(index)] if bool(t.unlocked) else "Discover %s · %d shells"%[TANKS[index].species,TANKS[index].cost]
 var milestone := ""
 if highest<3:
  milestone="Next pond: %s (%d shells)"%[TANKS[highest+1].name,TANKS[highest+1].cost]
 elif _collection.size()<16:
  milestone="Discover all 16 shrimp varieties (%d/16)"%_collection.size()
 elif _research<MAX_RESEARCH:
  milestone="Complete Reef Lab research (%d/%d)"%[_research,MAX_RESEARCH]
 else:
  milestone="Tideworks complete · keep growing at your pace"
 return {
  "cash":_cash,"tanks":stocks,"actions":_actions(index),"summary":summary,
  "offline":{"cash":_offline_cash,"seconds":_offline_secs,"stock":_offline_stock,"pending":_offline_secs>0,"text":"%d shells · %d shrimp while away"%[_offline_cash,_offline_stock]},
  "order":{"label":"%s shipment"%TANKS[_order_tank].species,"detail":"%d/%d shrimp · %d shells reward"%[mini(order_stock,need),need,_order_bonus()],"progress":clampf(float(order_stock)/float(need),0.0,1.0),"tank":_order_tank,"stock":order_stock,"need":need,"reward":_order_bonus(),"difference":_order_extra(),"bonus":_order_extra(),"base_sale":_order_sale(),"estimated":order_stock<need},
  "collection":_collection.duplicate(),"stats":{"Hatched":str(_hatched),"Shipped":str(_shipped),"Contracts":str(_orders),"Dock finds":str(_salvaged),"Shells earned":str(_lifetime),"Research":str(_research)+"/"+str(MAX_RESEARCH)},
  "milestone":milestone,"research_level":_research,"selected":index,"salvage_wait":_salvage_wait
 }

func _result(ok: bool, message: String, animation: String="", amount: int=0) -> Dictionary:
 return {"ok":ok,"text":message,"animation":animation,"amount":amount}

func act(action: String, selected: int) -> Dictionary:
 if action=="salvage":
  if _salvage_wait>0.0:
   return _result(false,"Dock find ready in %ds"%ceili(_salvage_wait))
  var shells := 12+(_salvaged*5)%7
  _salvaged+=1
  _salvage_wait=30.0
  _credit(shells)
  return _result(true,"Dock find · +%d shells"%shells,"salvage",shells)
 var i := clampi(selected,0,3)
 var t := _tanks[i]
 var available := _actions(i)
 if not available.has(action):
  return _result(false,"Unknown action")
 if not bool(available[action].enabled):
  return _result(false,String(available[action].detail))
 if action.begins_with("focus_"):
  var key := action.trim_prefix("focus_")
  var fraction := clampf(float(t.timer)/_period(i),0.0,1.0)
  t.focus=key
  t.focus_wait=FOCUS_WAIT
  t.timer=fraction*_period(i)
  _changed=true
  return _result(true,"%s · %s focus"%[TANKS[i].name,FOCUS[key].label],"focus")
 match action:
  "feed":
   var initial := int(t.cycles)==0
   var advance := maxf(4.0,_period(i)-4.0) if initial else 4.0
   var before := int(t.cycles)
   t.feed=4.0
   t.timer=float(t.timer)+advance
   _advance(0.0,false)
   _changed=true
   if int(t.cycles)>before:
    return _result(true,"Fed · batch hatched!","feed")
   return _result(true,"Fed · hatch in %ds"%ceili(maxf(0.0,_period(i)-float(t.timer))),"feed")
  "harvest":
   var shrimp := int(t.stock)
   var money := _take_stock(i,shrimp)
   _shipped+=shrimp
   _credit(money)
   return _result(true,"Sold %d shrimp · +%d shells"%[shrimp,money],"harvest",money)
  "upgrade":
   _cash-=_upgrade_cost(i)
   t.level=int(t.level)+1
   _changed=true
   return _result(true,"%s upgraded to Lv. %d"%[TANKS[i].name,t.level],"upgrade")
  "unlock":
   _cash-=int(TANKS[i].cost)
   t.unlocked=true
   _remember_species(i)
   _changed=true
   return _result(true,"%s open · %s discovered"%[TANKS[i].name,TANKS[i].species],"unlock")
  "automate":
   _cash-=int(TANKS[i].automation)
   t.auto=true
   _changed=true
   return _result(true,"Runner hired for %s"%TANKS[i].name,"automate")
  "order":
   var qty := _order_need()
   var reward := _order_bonus()
   _take_stock(_order_tank,qty)
   _shipped+=qty
   _orders+=1
   _order_id+=1
   _order_tank=_order_id%(_highest_unlocked()+1)
   _credit(reward)
   return _result(true,"Order shipped · +%d shells"%reward,"order",reward)
  "claim_offline":
   var money := _offline_cash
   _cash=mini(BANK_MAX,_cash+money)
   _offline_cash=0
   _offline_secs=0
   _offline_stock=0
   _changed=true
   return _result(true,"Return collected · +%d shells"%money,"harvest",money)
  "research":
   _cash-=_lab_cost()
   _research+=1
   _changed=true
   return _result(true,"Reef Lab Lv. %d · every pond boosted"%_research,"upgrade")
 return _result(false,"Unknown action")
