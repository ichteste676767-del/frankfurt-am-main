extends Node3D
## Fiktive Privatwohnung im gemessenen Rundbau. Alle Anker sind in Metern
## relativ zum Fußboden. Der Aufzug hat seine eigene bewegliche Kabine.
const ORIGIN:=Vector3(-270.8,179.1,-435.7)
const LIFT:=Transform3D(Basis.IDENTITY,ORIGIN+Vector3(0,0,2.60))
const TAKEN_COFFEE:=1
const TAKEN_GLASS_A:=2
const TAKEN_GLASS_B:=4
const SPOTS:={
    "lift":Vector3(0,1.1,2.60),
    "vinyl":Vector3(4.38,1.02,3.04),
    "coffee":Vector3(9.,1.15,-3.22),
    "bed":Vector3(-11.55,.59,-.60),
    "bath":Vector3(-5.85,.61,-1.75),
    "wardrobe":Vector3(-4.35,1.32,2.68),
    "piano":Vector3(-9.45,.77,7.53),
    "sofa":Vector3(.5,.45,9.78),
    "telescope":Vector3(4.65,1.53,13.70),
    "dining":Vector3(9.2,.88,7.6)
}
# (x, yaw, z) on the unobstructed approach side.
const WALK:={
    "lift":Vector3(0,PI,3.95),
    "vinyl":Vector3(4.38,PI,4.2),
    "coffee":Vector3(9.,PI,-1.92),
    "bed":Vector3(-10.,-PI/2,-.6),
    "bath":Vector3(-5.85,PI,-.35),
    "wardrobe":Vector3(-4.35,PI,3.87),
    "piano":Vector3(-9.45,0,6.37),
    "sofa":Vector3(.5,PI,10.94),
    "telescope":Vector3(4.16,.65,12.62),
    "dining":Vector3(9.2,0,6.27)
}
const Packed=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const BASE:="res://content/wohnung/"
const BODY_MASK:=(1<<10)|(1<<11)|(1<<15)
var game
var stats: Dictionary
var _room:=ShaderMaterial.new()
var _glass:=ShaderMaterial.new()
var _crystal:=ShaderMaterial.new()
var _materials: Array[ShaderMaterial]
var _lamps:Array[OmniLight3D]=[]
var _power:=PackedFloat32Array()
var _body:StaticBody3D
var _angle:=0.
var _fade:=1.
var _flow:=0.
var _elapsed:=0.
var _sky:=Vector3.INF
var _time:=-1.
var _mirror:Node3D
var _cloud:=-1.
var taken_mask:=0:
    set(value):
        taken_mask=value & (TAKEN_COFFEE | TAKEN_GLASS_A | TAKEN_GLASS_B)
        for mat in _materials:
            mat.set_shader_parameter("taken_mask",taken_mask)
var record_playing:=false
var lights_on:=true
var water_running:=false
var _ready_for_entry:=false

func setup(owner_) -> void:
    game=owner_
    position=ORIGIN
    name="Wohnung"
    visible=false

func _surface(row: Dictionary) -> ShaderMaterial:
    if row.trans:
        return _glass if row.key=="Fenster" else _crystal
    return _room

const PICTURES:={"baked":"licht.png","anstrich":"druck.webp","relief":"relief.webp"}
var _pending:=-1
var _parcel:={}
var _section:=0
var _shell:Node3D
var _batch:=0

static func _decode(data:Dictionary,photos:bool) -> void:
    var file:=Packed.new(BASE+"wohnung.pack")
    data.plan=file.header
    data.surfaces=[]
    for row in file.header.surfaces:
        data.surfaces.append(Props.decode(file,row))
    assert(file.header.count==0 and file.done())
    if not photos: return
    var series:Array[Image]=[]
    for i in int(file.header.stats.probes):
        var pic:=Packed.image(BASE+"spiegel%d.webp"%i)
        Packed.prepare(pic)
        series.append(pic)
    data.series=series
    for key in PICTURES:
        var pic:=Packed.image(BASE+PICTURES[key])
        Packed.prepare(pic,key!="baked")
        data[key]=pic

func request() -> void:
    if _ready_for_entry or _pending>=0 or _batch>0: return
    _pending=WorkerThreadPool.add_task(_decode.bind(_parcel,DisplayServer.get_name()!="headless"),false,"Main Tower · 45")

func _join() -> void:
    if _pending>=0:
        WorkerThreadPool.wait_for_task_completion(_pending)
        _pending=-1

func _exit_tree() -> void:
    _join()

func _skin() -> void:
    _room.shader=preload("res://wohnung/licht.gdshader")
    _glass.shader=preload("res://wohnung/glas.gdshader")
    _crystal.shader=_glass.shader
    _crystal.set_shader_parameter("crystal",true)
    _glass.render_priority=-2
    _materials=[_room,_glass,_crystal]
    var probe:=Texture2DArray.new()
    if probe.create_from_images(_parcel.series)!=OK:
        push_error("Wohnung · Raumspiegelungen sind unvollständig")
    for mat in _materials:
        mat.set_shader_parameter("probes",probe)
        mat.set_shader_parameter("taken_mask",taken_mask)
    _room.set_shader_parameter("stone",Packed.texture("res://content/club/marble.webp"))
    var venue=game.city.sectors.get("kneipe")
    var grain:Dictionary=venue.shared_surfaces() if venue and venue.has_method("shared_surfaces") else preload("res://kneipe/bc7.gd").read("res://content/kneipe/material.ffm7")
    for key in ["parquet","grain","walnut","veins","nap","wear"]:
        _room.set_shader_parameter(key,grain[key])

func _lamp(data:Array) -> void:
    # Only moving figures need live direct light. The furniture carries
    # baked area lighting plus the daylight and moving solar contribution.
    var p:Array=data[0]
    var lamp:=OmniLight3D.new()
    lamp.light_bake_mode=Light3D.BAKE_DISABLED
    lamp.light_cull_mask=BODY_MASK
    lamp.light_color=Color.hex((int(data[1])<<8)|255)
    lamp.light_energy=data[2]*1.66
    lamp.omni_range=data[3]
    lamp.omni_attenuation=1.38
    lamp.distance_fade_enabled=true
    lamp.distance_fade_begin=6.7
    lamp.distance_fade_length=3.64
    lamp.light_size=.081
    lamp.light_specular=.36
    lamp.light_volumetric_fog_energy=.0
    lamp.position=Vector3(p[0],p[1],p[2])
    add_child(lamp)
    _power.append(lamp.light_energy)
    _lamps.append(lamp)

# The lift spends seconds travelling. Split uploads over those frames
# rather than decoding and uploading a floor just as its doors open.
func install() -> bool:
    if _ready_for_entry: return true
    if _pending>=0:
        if not WorkerThreadPool.is_task_completed(_pending): return false
        _join()
    if _batch==0:
        if _parcel.is_empty(): _decode(_parcel,DisplayServer.get_name()!="headless")
        _shell=Props.container(self,_parcel.plan)
        stats=_parcel.plan.stats
        if _parcel.has("series"):
            _skin()
            _parcel.erase("series")
        _batch=1
        return false
    var plan:Dictionary=_parcel.plan
    if _batch<=PICTURES.size() and _parcel.has(PICTURES.keys()[_batch-1]):
        var key:String=PICTURES.keys()[_batch-1]
        _room.set_shader_parameter(key,ImageTexture.create_from_image(_parcel[key]))
        _parcel.erase(key)
        _batch+=1
        return false
    if _section<plan.surfaces.size():
        var info:Dictionary=plan.surfaces[_section]
        Props.part(_shell,info,Props.upload(_parcel.surfaces[_section]),_surface(info))
        _parcel.surfaces[_section]=null
        _section+=1
        return false
    _body=Props.wall(self)
    _body.name="Innenraum"
    _body.collision_mask=0
    for b in plan.boxes:
        Props.box(_body,Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5]),b[6])
    for c in plan.tubs:
        var cylinder:=CylinderShape3D.new()
        cylinder.radius=c[3]
        cylinder.height=c[4]
        Props.shape(_body,cylinder,Vector3(c[0],c[1],c[2]))
    if DisplayServer.get_name()!="headless":
        _mirror=preload("res://wohnung/spiegel.gd").new()
        _mirror.name="Spiegel"
        add_child(_mirror)
        for light in plan.lights:
            _lamp(light)
    _parcel.clear()
    _ready_for_entry=true
    return true

func prepare() -> void:
    if _ready_for_entry: return
    _join()
    while not install():
        pass

func _update_sky() -> void:
    var weather=game.city.weather
    var state:=Vector3(weather.daylight,weather.rain,_fade)
    if state!=_sky:
        _sky=state
        for mat in _materials:
            mat.set_shader_parameter("daylight",state.x)
            mat.set_shader_parameter("rain",state.y)
            mat.set_shader_parameter("switched",_fade)
        for i in _lamps.size():
            _lamps[i].light_energy=_power[i]*_fade
    if weather.hours!=_time or weather.cover!=_cloud:
        _cloud=weather.cover
        _time=weather.hours
        var sun:DirectionalLight3D=weather.sun
        var colour:=sun.light_color.srgb_to_linear()
        _room.set_shader_parameter("sun_axis",sun.global_basis.z)
        _room.set_shader_parameter("sun_tint",Vector3(colour.r,colour.g,colour.b)*sun.light_energy*.36)
        _room.set_shader_parameter("clock_hours",_time)

func leave() -> void:
    # Called explicitly as the lift starts moving. At this point the actor
    # can still be standing at floor height inside the sealed cabin.
    if _mirror:
        _mirror.stop()
    visible=false
    taken_mask=0
    record_playing=false
    water_running=false
    _flow=.0

func tick(dt:float) -> void:
    var local:Vector3=game.player.global_position-ORIGIN
    var active:=local.y> -1.27 and local.y<4.64 and local.length_squared()<18.*18.
    if not active:
        if visible:
            leave()
        return
    if not _ready_for_entry:
        prepare()
    if not visible:
        visible=true
    if _materials.is_empty():
        return
    _elapsed=fposmod(_elapsed+dt,4096.)
    _fade=move_toward(_fade,1. if lights_on else .0,dt*3.86)
    _flow=move_toward(_flow,1. if water_running else .0,dt*4.77)
    if record_playing:
        _angle=fposmod(_angle+dt*TAU*(33.+1./3.)/60.,TAU)
        _room.set_shader_parameter("motor",_angle)
    _room.set_shader_parameter("air",_elapsed)
    _room.set_shader_parameter("running",_flow)
    _update_sky()
    var host:=get_viewport().get_camera_3d()
    if host and game.player.visible:
        _mirror.reflect_player(host,game.player.global_position+Vector3.UP*1.52,game.city.weather.quality)
    else:
        _mirror.stop()
