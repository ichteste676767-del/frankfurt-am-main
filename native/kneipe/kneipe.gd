extends Node3D
## Gleis 13 occupies the actual ground floor on Taunusstraße. Local +Z
## points out of the doorway. Visitors never change level or camera.
const DOOR:=Vector3(-674.6328125,0.,-57.765625)
const OUTSIDE:=Vector3(-676.16273,.185,-60.46180)
const HEADING:=.51613558
const FLOOR:=.038
const TITLE:="Gleis 13"
const MARKS:={
    "bar":Vector3(0.,FLOOR,-7.68),
    "wirt":Vector3(.0,FLOOR,-9.94),
    "dart":Vector3(4.17,FLOOR,-7.72),
    "jukebox":Vector3(4.03,FLOOR,-4.42),
    "stammgast":Vector3(-1.91,FLOOR,-7.69),
    "gast":Vector3(1.95,FLOOR,-7.69),
    "fenster":Vector3(3.21,FLOOR,-1.84),
    "freund":Vector3(4.17,FLOOR,-2.62),
    "hinten":Vector3(-3.06,FLOOR,-5.43),
    "loge":Vector3(-3.06,FLOOR,-2.32)
}
const Pack=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const BASE:="res://content/kneipe/"
const ROOM:=preload("res://kneipe/raum.gdshader")
const GLASS:=preload("res://kneipe/glas.gdshader")
const DETAIL:=preload("res://fx/mirror.gd").FINE_DETAIL
const DART_CENTER:=Vector3(4.184,1.73+FLOOR,-9.956)
const CLOCK:=Vector3(5.348,2.251+FLOOR,-2.245)
var spots: Dictionary
## Ready for the city's existing chair service. Only the reserved back
## bay is offered as a pair of seated character marks.
var seats: Array[Dictionary]
var booths: Array[Dictionary]
var statistics: Dictionary
var _room:=ShaderMaterial.new()
var _glass:=ShaderMaterial.new()
var _crystal:=ShaderMaterial.new()
var _materials: Array[ShaderMaterial]
var _hands: Array[Node3D]
var _minute:=-1
var _beat:=.0
var _spin:=.0
var _music:=.0
var _request:=.0
var _weather: Node
var _state:=Vector2.INF

func _material(row: Dictionary) -> ShaderMaterial:
    if row.trans:
        return _crystal if row.key=="Kristall" else _glass
    return _room

func _surface() -> void:
    _room.shader=ROOM
    _glass.shader=GLASS
    _crystal.shader=GLASS
    if "street_glass" in get_parent() and get_parent().street_glass:
        get_parent().street_glass.bind_surface(_glass)
    _materials=[_room,_glass,_crystal]
    var mirror:=Pack.texture(BASE+"spiegel.webp")
    for mat in _materials:
        mat.set_shader_parameter("reflections",mirror)
    _crystal.set_shader_parameter("crystal",true)
    _room.set_shader_parameter("baked",Pack.texture(BASE+"licht.png",0,false))
    var maps:=preload("res://kneipe/bc7.gd").read(BASE+"material.ffm7")
    for key in maps:
        _room.set_shader_parameter(key,maps[key])
    for mat in [_glass,_crystal]:
        mat.set_shader_parameter("grime",maps.get("veins"))
        mat.set_shader_parameter("wear",maps.get("wear"))

func shared_surfaces() -> Dictionary:
    # The apartment uses exactly the same six physical surfaces. Keep
    # their existing compressed textures alive with the underlying room.
    var maps:={}
    for key in ["parquet","grain","walnut","veins","nap","wear"]:
        maps[key]=_room.get_shader_parameter(key)
    return maps

static func _xyz(v: Array) -> Vector3:
    return Vector3(v[0],v[1],v[2])

func _lamp(data: Array,street: bool) -> void:
    var lamp:=OmniLight3D.new()
    lamp.light_bake_mode=Light3D.BAKE_DISABLED
    lamp.position=_xyz(data[0])
    lamp.light_color=Color.hex((int(data[1])<<8)|255)
    lamp.light_energy=data[2]*(2.56 if street else 1.56)
    lamp.omni_range=data[3]*(1.24 if street else 1.16)
    lamp.omni_attenuation=1.38
    lamp.light_specular=.19 if street else .31
    if not street:
        # Static objects use the baked area emitters. Let dynamic avatars
        # and props move through the same pools without doubling the light.
        lamp.light_cull_mask=(1<<15)|(1<<10)|(1<<11)
    lamp.light_size=.072
    lamp.light_volumetric_fog_energy=.19 if street else .0
    lamp.distance_fade_enabled=true
    lamp.distance_fade_begin=27. if street else 12.
    lamp.distance_fade_length=18. if street else 11.
    add_child(lamp)

func _dial() -> void:
    for i in 2:
        var axis:=Node3D.new()
        axis.position=CLOCK+Vector3.LEFT*(.112+.015*i)
        axis.rotation.y=-PI*.5
        add_child(axis)
        var hand:=Node3D.new()
        axis.add_child(hand)
        _hands.append(hand)
        var ink:=StandardMaterial3D.new()
        ink.albedo_color=Color("202320")
        var pointer:=Props.box_mesh(hand,Vector3(0.,.133+.069*i,0.),Vector3(.048-.019*i,.37+.152*i,.009),ink)
        pointer.layers=DETAIL
        pointer.visibility_range_end=26.
        pointer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _chair(x: float,z: float,height: float,yaw: float) -> Dictionary:
    return {"type":"seat","point":to_global(Vector3(x,FLOOR,z)),"yaw":rotation.y+yaw,"seat":height,"bench":false}

func music(active: bool) -> void:
    _request=1. if active else .0

func setup() -> void:
    if not spots.is_empty():
        return
    position=DOOR
    rotation.y=HEADING-PI
    for key in MARKS:
        spots[key]=to_global(MARKS[key])
    seats.append(_chair(-2.856,-7.72,.783,PI))
    seats.append(_chair(-3.88,-1.558,.505,PI))
    booths.append(_chair(-4.055,-6.192,.505,.0))
    booths.append(_chair(-4.055,-4.668,.505,PI))
    if "weather" in get_parent():
        _weather=get_parent().weather
    _surface()
    var venue:=Props.build(self,BASE+"gleis.pack",_material)
    var data: Dictionary=venue.get_meta("details")
    for mesh in venue.get_children():
        if mesh is MeshInstance3D and mesh.name!="Front" and mesh.name!="Fenster":
            mesh.layers=DETAIL
    var shell:=Props.wall(self)
    for row in data.boxes:
        Props.box(shell,_xyz(row[0]),_xyz(row[1]),row[2])
    for row in data.circles:
        var cyl:=CylinderShape3D.new()
        cyl.radius=row[1]
        cyl.height=row[2]
        Props.shape(shell,cyl,_xyz(row[0]))
    var slope:=Props.box(shell,Vector3(0.,.011,.146),Vector3(2.35,.014,.317))
    slope.rotation.x=.117
    var lamps:=0
    for row in data.lights:
        if row[6]:
            _lamp(row,row[0][2]>.0)
            lamps+=1
    _dial()
    statistics=data.stats
    statistics["lamps"]=lamps
    statistics["solids"]=shell.get_child_count()
    tick(.0,DOOR,DOOR,.0,_weather.daylight if _weather else .6)

func inside(point: Vector3) -> bool:
    if DOOR.distance_squared_to(point)>230.:
        return false
    var p:=to_local(point)
    return absf(p.x)<5.62 and p.z<.0 and p.z> -13.46 and p.y>=-.2 and p.y<4.

func depth(point: Vector3) -> float:
    return smoothstep(.0,2.1,-to_local(point).z) if inside(point) else .0

func tick(dt: float,cam: Vector3,_player: Vector3,rain: float,day: float) -> void:
    var d:=DOOR.distance_squared_to(cam)
    if d>261.*261.:
        return
    var next:=Vector2(rain,day)
    if _state.distance_squared_to(next)>.000001:
        for mat in _materials:
            mat.set_shader_parameter("daylight",day)
            mat.set_shader_parameter("rain",rain)
        _state=next
    if d>38.*38.:
        return
    _music=move_toward(_music,_request,dt*1.6)
    _beat=fposmod(_beat+dt*(.71+_music*3.86),TAU)
    _spin=fposmod(_spin+dt*2.186,TAU)
    _room.set_shader_parameter("beat",_beat)
    _room.set_shader_parameter("spin",_spin)
    _room.set_shader_parameter("song",_music)
    var now:=floori(_weather.hours*60.) if _weather else 1200
    if now!=_minute:
        _minute=now
        _hands[0].rotation.z=-TAU*now/720.
        _hands[1].rotation.z=-TAU*now/60.
