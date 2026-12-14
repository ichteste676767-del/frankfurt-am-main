extends Node3D
## Kaiserstraße to Taunusstraße. One open ground floor in survey space.
## No transport or interior camera; both doorways are real street openings.
const Pack=preload("res://packed.gd")
const Props=preload("res://world/props.gd")
const Archive=preload("res://kneipe/bc7.gd")
const Surface=preload("res://kaiser/flaeche.gdshader")
const Glass=preload("res://kaiser/glas.gdshader")
const ROOT:="res://content/kaiser/"
const ORIGIN:=Vector3(-641.6,.0,36.)
const ROTATION:=atan2(51.9,82.9)
const FLOOR:=.044
const SOUTH:=Vector3(-639.583,.104,39.222)
const NORTH:=Vector3(-695.58,.1,-48.842)
var building: Node3D
var spots: Dictionary={}
var seats: Array[Dictionary]=[]
var statistics: Dictionary={}
var pedestrians: Node3D
var _surface:=ShaderMaterial.new()
var _glass:=ShaderMaterial.new()
var _lamps: Array[OmniLight3D]=[]
var _gates: Array[Dictionary]=[]
var _weather:=Vector2.INF
var _eye:=Vector3.INF

static func xyz(a: Array) -> Vector3:
    return Vector3(a[0],a[1],a[2])

func _paper(path: String,names: Array) -> Texture2DArray:
    var images: Array[Image]=[]
    for key in names:
        var pic:=Pack.image(path+key+".webp")
        pic.convert(Image.FORMAT_RGBA8)
        pic.generate_mipmaps()
        images.append(pic)
    if images.is_empty():
        images.append(Image.create_empty(8,8,false,Image.FORMAT_RGBA8))
    var sheet:=Texture2DArray.new()
    var err:=sheet.create_from_images(images)
    if err!=OK:
        push_error("Satzspiegel ungültig")
    return sheet

func _reflections(path: String,info: Dictionary) -> Texture2DArray:
    var w:=int(info.probeWidth)
    var h:=w>>1
    var stride:=w*h*3
    var raw:=FileAccess.get_file_as_bytes(path+"spiegel.zst").decompress(stride*info.centres.size(),FileAccess.COMPRESSION_ZSTD)
    var images: Array[Image]=[]
    for k in info.centres.size():
        var pic:=Image.create_from_data(w,h,false,Image.FORMAT_RGB8,raw.slice(k*stride,(k+1)*stride))
        pic.convert(Image.FORMAT_RGBA8)
        pic.generate_mipmaps()
        images.append(pic)
    var reflections:=Texture2DArray.new()
    var err:=reflections.create_from_images(images)
    if err!=OK:
        push_error("Reflexion der Kaiserpassage ungültig")
    return reflections

func _materials(path: String,info: Dictionary,studio: bool) -> void:
    _surface.shader=Surface
    _glass.shader=Glass
    var textures:=Archive.read(path+"material.bc7") if info.get("baked",false) else {}
    if info.get("baked",false):
        var w:=int(info.stats.map[0])
        var h:=int(info.stats.map[1])
        var light:=FileAccess.get_file_as_bytes(path+"licht.zst").decompress(w*h*4,FileAccess.COMPRESSION_ZSTD)
        textures.lightmap=ImageTexture.create_from_image(Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,light))
    if not textures.has("ink"):
        textures.ink=_paper(path,info.names)
    if not textures.has("probe"):
        textures.probe=_reflections(path,info)
    if not textures.has("lightmap"):
        textures.lightmap=Pack.texture(path+"licht.png",0,false)
    if not textures.has("stains"):
        textures.stains=Pack.texture("res://content/platz/patina.webp",512)
    if not textures.has("grain"):
        textures.grain=Pack.texture("res://content/club/walnut_nor.webp",512)
    if not textures.has("walnut"):
        textures.walnut=Pack.texture("res://content/club/walnut.webp",512)
    if not textures.has("granules"):
        textures.granules=Pack.texture("res://content/boden/sidewalk.jpg",512)
    for k in textures:
        _surface.set_shader_parameter(k,textures[k])
        if k in ["probe","lightmap","stains"]:
            _glass.set_shader_parameter(k,textures[k])
    for m in [_glass,_surface]:
        m.set_shader_parameter("studio",studio)

func setup(path:=ROOT,studio:=false) -> void:
    if is_instance_valid(building):
        return
    if not studio:
        position=ORIGIN
        rotation.y=ROTATION
    var data:=Pack.new(path+"passage.pack")
    var info:=data.header
    statistics=info.stats
    _materials(path,info,studio)
    building=Node3D.new()
    building.name=info.id
    add_child(building)
    for s in info.surfaces:
        var model:=MeshInstance3D.new()
        model.name=s.key
        model.mesh=Props.mesh(data,s)
        model.material_override=_glass if s.trans else _surface
        if not s.trans:
            model.set_instance_shader_parameter("layer",float(s.layer))
        model.visibility_range_end=s.distance
        model.visibility_range_end_margin=minf(4.,s.distance*.14)
        if not s.shadow:
            model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        building.add_child(model)
    assert(data.done())
    for gate: Array in info.gates:
        var slides: Array=[]
        for side in ["L","R"]:
            for kind in ["Frame","Glass"]:
                slides.append(building.get_node("haus_"+str(gate[0])+side+"_"+kind))
        var centre:=Vector3(gate[3],gate[4],gate[5])
        _gates.append({"centre":centre,"vector":Vector3(gate[1],0,gate[2]),
            "leaves":slides,"open":.0,"delay":.0,"scan":.0})
    var body:=Props.wall(building)
    for box: Array in info.boxes:
        Props.box(body,xyz(box),Vector3(box[3],box[4],box[5]),box[6])
    for k in info.spots:
        var a: Array=info.spots[k]
        spots[k]={"point":to_global(xyz(a)),"yaw":rotation.y+a[3]}
    _seating()
    for light: Array in info.lights:
        if light[2]<=.0:
            continue
        var item:=OmniLight3D.new()
        item.position=xyz(light[0])
        item.light_color=Color.hex((int(light[1])<<8)|255)
        var street: bool=item.position.z>.0 or item.position.z< -98.
        item.light_energy=light[2]*(2.46 if street else 1.83)
        item.omni_range=light[3]*1.18
        item.omni_attenuation=1.34
        item.light_specular=.256
        item.light_size=.106
        if not street:
            item.light_cull_mask=(1<<15)|(1<<10)|(1<<11)
        item.light_volumetric_fog_energy=.12 if street else .0
        item.distance_fade_enabled=true
        item.distance_fade_begin=12.
        item.distance_fade_length=8.
        item.light_bake_mode=Light3D.BAKE_DISABLED
        item.visible=studio
        _lamps.append(item)
        building.add_child(item)

func _seating() -> void:
    # Seat markers lie on the compressed top of the cushion. Keep the
    # access point separate, especially in the narrow gaps between tables.
    for key in ["foto_links","foto_rechts","friseur_wait","mode_bench",
                "grill_bank1","grill_bank2","grill_fenster","cafe_left","cafe_right"]:
        if not spots.has(key):
            continue
        var top: Vector3=spots[key].point
        var at:=Vector3(top.x,global_position.y+FLOOR,top.z)
        var yaw: float=spots[key].yaw
        var turn:=Basis(Vector3.UP,yaw)
        var walk:=at+turn.z*.788
        var reach:=.79
        if key.begins_with("cafe_"):
            walk=spots[key+"_approach"].point
            reach=.58
        elif key.begins_with("grill_bank"):
            walk=at+turn*Vector3(1.15 if key.ends_with("1") else -.875,0,.694)
            reach=.684
        elif key=="grill_fenster":
            walk=at+turn*Vector3(.644,0.,-.43)
            reach=.89
        seats.append({"type":"seat","point":at,"yaw":yaw,"seat":top.y-at.y,
                "bench":true,"id":key,"access":walk,"reach":reach})

func inside(world: Vector3) -> bool:
    var p:=to_local(world)
    if absf(p.y)>4.4:
        return false
    var d:=-p.z
    if d>8.85 and d<88.:
        return absf(p.x)<9.49
    if d>=88. and d<98.:
        return absf(p.x+.86)<2.06
    return d>.05 and d<=8.85 and absf(p.x)<2.1

func _entrance(dt: float,gate: Dictionary,p: Vector3,eye: Vector3) -> void:
    # The sensor on the inside holds the leaves until the follow camera
    # has cleared the glazing too. The door pockets are the fixed side panes.
    var gap:=p.distance_squared_to(gate.centre)
    var away:=eye.distance_squared_to(gate.centre)
    if away>58.*58. and gap>58.*58. and gate.open==.0:
        return
    gate.scan-=dt
    if gap<4.2*4.2 or (gate.open>.02 and away<2.64*2.64):
        gate.delay=1.18
    elif pedestrians and gate.scan<=.0:
        gate.scan=.088
        gate.delay=maxf(.0,gate.delay-dt)
        var door:=to_global(gate.centre)
        for person in pedestrians.people:
            var delta: Vector3=person.global_position-door
            if delta.length_squared()<3.34*3.34 and absf(delta.dot(global_basis.x))<1.78:
                gate.delay=maxf(.76,gate.delay)
                break
    else:
        gate.delay=maxf(.0,gate.delay-dt)
    var next:=move_toward(gate.open,1. if gate.delay>.0 else .0,dt*(1.97 if gate.delay>.0 else 1.14))
    if next==gate.open:
        return
    gate.open=next
    var slide: Vector3=gate.vector*smoothstep(.0,1.,next)
    for i in 4:
        gate.leaves[i].position=slide if i>=2 else -slide

func tick(dt: float,cam: Vector3,player: Vector3,rain: float,daylight: float) -> void:
    if not _gates.is_empty():
        var p:=to_local(player)
        if absf(p.x)<61. or _gates[0].open>.0 or _gates[1].open>.0:
            var camera:=to_local(cam)
            for gate in _gates:
                _entrance(dt,gate,p,camera)
    if _eye.distance_squared_to(cam)>.6:
        _eye=cam
        var at:=to_local(cam)
        for l in _lamps:
            l.visible=l.position.distance_squared_to(at)<21.*21.
    if absf(_weather.x-rain)+absf(_weather.y-daylight)<.001:
        return
    _weather=Vector2(rain,daylight)
    for mat in [_surface,_glass]:
        mat.set_shader_parameter("daylight",daylight)
        mat.set_shader_parameter("wetness",rain)
