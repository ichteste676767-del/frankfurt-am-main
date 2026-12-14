extends Node3D
## Frankfurt arena. Local +X follows the field, +Z faces the grandstand.
## Until the drive south, only the transform and the streaming test exist.
const CENTRE:=Vector3(-2187.7,.0,4437.9)
const SPAWN:=Vector3(-2088.40578,.185,4334.12567)
const HEADING:=-.763339706
const ENTRY:=3.0257701001
const Packed=preload("res://packed.gd")
const Match=preload("res://world/waldstadion_spiel.gd")
const Human=preload("res://humans/human.gd")
const Loader=preload("res://world/waldstadion_laden.gd")
const Forecourt=preload("res://world/stadionumfeld.gd")
const DIR="res://content/waldstadion/"
const MAIN=preload("res://world/waldstadion.gdshader")
const FANS=preload("res://world/waldstadion_rang.gdshader")
var _built:=false
var _materials: Array[ShaderMaterial]=[]
var _moving: Array[ShaderMaterial]=[]
var _terrace: MultiMeshInstance3D
var _score: ShaderMaterial
var _screens: Array[Texture2D]=[]
var _match: Match
var _time:=.0
var _weather:=Vector2(-1.,-1.)
var _cheer:=.0
var _crowd: Array[Human]=[]
var _places: Array[Vector4]=[]
var _stalls: Array=[]
var _lamp: OmniLight3D
var _feet:=MultiMesh.new()
var _sound: Dictionary={}
var _audio
var _chant:=.0
var _verse:=0
var _at_gate:=false
var _loader: Loader
var _forecourt: Forecourt
var _pool: Texture2D
var _statistics: Dictionary

func setup() -> void:
    position=CENTRE
    rotation.y=-deg_to_rad(37.1)
    hide()

func _geometry(stream: Packed,seats:=false,flag:=false) -> ArrayMesh:
    var arrays:=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=stream.next()
    arrays[Mesh.ARRAY_NORMAL]=stream.next()
    arrays[Mesh.ARRAY_TEX_UV]=stream.next()
    arrays[Mesh.ARRAY_INDEX]=stream.next()
    if seats:
        arrays[Mesh.ARRAY_TEX_UV2]=stream.next()
    if flag:
        var channel: PackedFloat32Array=stream.next()
        var values:=PackedVector2Array()
        for v in channel:
            values.append(Vector2(v,.0))
        arrays[Mesh.ARRAY_TEX_UV2]=values
    var g:=ArrayMesh.new()
    g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return g

func _material(kind: int,slab: Texture2D) -> ShaderMaterial:
    var m:=ShaderMaterial.new()
    m.shader=MAIN
    m.set_shader_parameter("shelter",slab)
    m.set_shader_parameter("kind",kind)
    m.set_shader_parameter("perimeter",_statistics.perim)
    _materials.append(m)
    if kind in [10,12,13,17,19]:
        _moving.append(m)
    return m

func _add_batch(g: Mesh,data: PackedFloat32Array) -> MultiMeshInstance3D:
    var mm:=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.use_custom_data=true
    mm.mesh=g
    mm.instance_count=data.size()/16
    mm.buffer=data
    var view:=MultiMeshInstance3D.new()
    view.multimesh=mm
    view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    view.custom_aabb=AABB(Vector3(-107.,.1,-88.),Vector3(214.,31.,176.))
    view.visibility_range_end=311.
    add_child(view)
    return view

func _build() -> void:
    _loader.finish()
    var pack:=_loader.arena
    _loader.arena=null
    var cfg:=pack.header
    _statistics=cfg
    var sheets: Array[Texture2D]=[]
    var shelter:=_loader.texture("ao.png")
    for filename: String in cfg.images:
        sheets.append(_loader.texture(filename))
    for title in ["stand","jubel","ende"]:
        _screens.append(_loader.texture(title+".webp"))
    for data in cfg.mats:
        var kind:=int(data.index)
        var g:=_geometry(pack,kind==5)
        if kind==21:
            # The new forecourt follows the service road, unlike this
            # rectangular construction slab in the original stadium pack.
            continue
        var t: Texture2D=sheets[int(data.tex)] if int(data.tex)>=0 else null
        var item:=MeshInstance3D.new()
        var rgb:=Vector3(data.albedo[0],data.albedo[1],data.albedo[2])
        if kind in [15,16]:
            var overlay:=StandardMaterial3D.new()
            overlay.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
            overlay.cull_mode=BaseMaterial3D.CULL_DISABLED
            overlay.albedo_texture=t
            if kind==15:
                _pool=t
                overlay.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
                overlay.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
                overlay.albedo_color=Color(1.,.72,.44,.47)
            else:
                overlay.metallic=.61
                overlay.roughness=.12
                overlay.albedo_color=Color(rgb.x,rgb.y,rgb.z,.32)
            item.material_override=overlay
        else:
            var m:=_material(kind,shelter)
            m.set_shader_parameter("tint",rgb)
            m.set_shader_parameter("glow",data.glow)
            m.set_shader_parameter("rough",data.rough)
            m.set_shader_parameter("metal",data.metal)
            if t:
                m.set_shader_parameter("sheet",t)
            if kind==13:
                _score=m
                m.set_shader_parameter("sheet",_screens[0])
            item.material_override=m
        item.mesh=g
        # The old sign was hidden by a compression-ring support when
        # approaching E1. Fit it to the front of the new gallery truss.
        if kind==0 and data.zone==0 and t and t.get_width()==2048 and t.get_height()==320 and g.get_aabb().size.x>20.:
            item.scale=Vector3.ONE*.77
            item.position=Basis(Vector3.UP,ENTRY)*Vector3(0.,9.61-12.41*.77,106.34-84.94*.77)
        if data.zone==1:
            item.visibility_range_end=364.
        elif data.zone==0 and kind not in [1,2,4] and data.glow<1.:
            item.visibility_range_end=388.
        item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if kind in [1,3,4,8,9,20,22] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(item)
    var flags:=_geometry(pack,false,true)
    var wind:=_material(17,shelter)
    wind.set_shader_parameter("sheet",sheets[int(cfg.flagTex)])
    wind.set_shader_parameter("tint",Vector3.ONE)
    wind.set_shader_parameter("rough",.84)
    flags.surface_set_material(0,wind)
    _add_batch(flags,pack.next())
    var fan:=QuadMesh.new()
    fan.size=Vector2(1.333333,2.333333)
    fan.center_offset=Vector3(0.,1.14,0.)
    var top:=ShaderMaterial.new()
    top.shader=FANS
    top.set_shader_parameter("people",_loader.texture("fans.webp"))
    fan.material=top
    _materials.append(top)
    _moving.append(top)
    _terrace=_add_batch(fan,pack.next())
    assert(pack.done())
    _forecourt.build(self,cfg,_pool)
    _collision(cfg)
    _stalls=cfg.stalls
    _lamp=OmniLight3D.new()
    _lamp.light_color=Color("ffba8d")
    _lamp.omni_range=19.
    _lamp.omni_attenuation=1.44
    _lamp.shadow_enabled=false
    _lamp.position=Basis(Vector3.UP,ENTRY)*Vector3(0.,5.4,123.)
    add_child(_lamp)
    # Local lighting on characters and objects at the counters and under the
    # four ceiling fixtures. No shadow maps or update loop for these lights.
    for kiosk: Dictionary in _stalls.slice(0,2):
        var bulb:=Vector3(kiosk.u,2.25,kiosk.v)+Basis(Vector3.UP,kiosk.yaw)*Vector3(0.,0.,1.02)
        _fixture(bulb,Color("ffbb7a"),4.9,1.26)
    for i in 4:
        _fixture(Basis(Vector3.UP,ENTRY)*Vector3(0.,4.51,51.85+10.5*i),Color("ffdac0"),6.82,1.41)
    _built=true

func _fixture(local: Vector3,tone: Color,radius: float,energy: float) -> void:
    var lamp:=OmniLight3D.new()
    lamp.position=local
    lamp.light_color=tone
    lamp.light_energy=energy
    lamp.omni_range=radius
    lamp.omni_attenuation=1.35
    lamp.light_volumetric_fog_energy=.19
    lamp.distance_fade_enabled=true
    lamp.distance_fade_begin=37.
    lamp.distance_fade_length=22.
    lamp.shadow_enabled=false
    add_child(lamp)

func _wall(faces: PackedVector3Array,a: Vector3,b: Vector3,h: float) -> void:
    var v:=Vector3.UP*h
    faces.push_back(a)
    faces.push_back(b)
    faces.push_back(a+v)
    faces.push_back(b)
    faces.push_back(b+v)
    faces.push_back(a+v)

func _collision(cfg: Dictionary) -> void:
    var faces:=PackedVector3Array()
    for w in cfg.walls:
        _wall(faces,Vector3(w[0],-.04,w[1]),Vector3(w[2],-.04,w[3]),w[4]+.04)
    for post in cfg.solids:
        var radius: float=post[2]
        var centre:=Vector3(post[0],-.04,post[1])
        for i in 8:
            var v1:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.)
            var v2:=Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/8.)
            _wall(faces,centre+v1*radius,centre+v2*radius,1.26 if absf(radius-.24)<.01 else 3.75)
    var shape:=ConcavePolygonShape3D.new()
    shape.backface_collision=true
    shape.set_faces(faces)
    var node:=CollisionShape3D.new()
    node.shape=shape
    var body:=StaticBody3D.new()
    body.collision_layer=1
    body.collision_mask=0
    body.add_child(node)
    add_child(body)

func _entry_fans() -> void:
    # Keep the middle of E1 clear. Two queues lead away from the turnstiles.
    var plane:=PlaneMesh.new()
    plane.size=Vector2(1.61,1.13)
    var contact:=StandardMaterial3D.new()
    contact.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    contact.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    contact.albedo_texture=_pool
    contact.albedo_color=Color(0.,0.,0.,.99)
    plane.material=contact
    _feet.transform_format=MultiMesh.TRANSFORM_3D
    _feet.mesh=plane
    _feet.instance_count=34
    var view:=MultiMeshInstance3D.new()
    view.multimesh=_feet
    view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    view.visibility_range_end=86.
    view.custom_aabb=AABB(Vector3(-5.,.0,-172.),Vector3(45.,.7,64.))
    add_child(view)
    var cast:=["fan","studentin","tourist","student","pulli","gruen","leder","bau","hoodie","tuch"]
    var colors:=[Vector3(.96,.114,.137),Vector3(.43,.43,.48),Vector3(.95,.91,.84),Vector3(.83,.141,.15)]
    for i in 34:
        var h:=Human.new()
        add_child(h)
        h.setup(cast[(7*i+i/6)%cast.size()],2,i*.245)
        h.blend_arms()
        _forecourt.outfit(h,colors[(i*3+i/4)%colors.size()],Vector3(.53,.56,.59),i%3!=1 and i not in [16,17])
        var local_pos: Vector3
        var yaw: float
        if i<16:
            var kiosk: Dictionary=_stalls[i/8]
            yaw=kiosk.yaw+PI
            local_pos=Vector3(kiosk.u,.0,kiosk.v)+Basis(Vector3.UP,kiosk.yaw)*Vector3(-1.32+(i%3)*1.15,.0,2.39+(i%8/3)*1.28)
            h.play(["talk","listen","nod","laugh","cheer","clap","drink_idle","talk2"][i%8],.0,.83+.02*i)
        elif i<18:
            var counter: Dictionary=_stalls[i-16]
            local_pos=Vector3(counter.u,0.,counter.v)
            yaw=counter.yaw
            h.play("talk" if i==16 else "nod",.0,.91)
        elif i<24:
            # The two trios face the drinks on their respective tables.
            var side:=1. if i%2==0 else -1.
            var angle:=side*(-1.24+2.03*((i-18)/2))
            local_pos=Vector3(6.79*side+.93*sin(angle),.018,119.626+(14.16 if side<.0 else 13.12)+.93*cos(angle))
            yaw=PI+angle
            h.play("talk" if i<20 else "listen",.0,.86+.032*(i%4))
        else:
            local_pos=Vector3(2.42 if i%2 else -2.35,.0,129.+(i-24)*3.29)
            yaw=PI
            h.play("walk",.0,1.02)
        if i>=18:
            local_pos=Basis(Vector3.UP,ENTRY)*local_pos
            yaw+=ENTRY
        local_pos.y=.018
        h.position=local_pos
        h.rotation.y=yaw
        _feet.set_instance_transform(i,Transform3D(Basis.IDENTITY,h.position+Vector3.UP*.036))
        _places.append(Vector4(local_pos.x,local_pos.y,local_pos.z,yaw))
        h.seek(fmod(i*.823,h.duration()))
        _crowd.append(h)

func _people(dt: float,cam: Vector3) -> void:
    var centre:=Basis(Vector3.UP,ENTRY)*Vector3(.0,.0,135.)
    var near:=centre.distance_squared_to(cam)<112.*112.
    if not near and not _at_gate:
        return
    if near and _crowd.is_empty():
        _entry_fans()
    _at_gate=near
    for i in _crowd.size():
        var h:=_crowd[i]
        if not near:
            h.visible=false
            continue
        if i>=24:
            # Follow an outbound or inbound lane, reverse at each end
            # around a half-circle to avoid popping out of existence.
            var lane:=1. if i%2 else -1.
            var phase:=fposmod(_time*1.42+float(i-24)*9.31,90.)
            var along:=absf(phase-45.)
            var going:=1. if phase>45. else -1.
            var turn:=smoothstep(-.8,.8,phase-45.) if along<1. else smoothstep(-.8,.8,45.-phase)
            if along>44.:
                turn=1.-smoothstep(-.8,.8,phase if phase<1. else phase-90.)
            elif along>=1.:
                turn=1. if going>.0 else .0
            var direction:=PI*(1.-turn)
            h.position=Basis(Vector3.UP,ENTRY)*Vector3(lane*(3.25+.84*cos(direction)),.018,124.+along)
            h.rotation.y=ENTRY+direction*lane
            _feet.set_instance_transform(i,Transform3D(Basis.IDENTITY,h.position+Vector3.UP*.036))
        var dist:=h.position.distance_squared_to(cam)
        h.set_detail(1 if dist<10.*10. else 2)
        h.visible=dist<86.*86.
        if h.visible:
            h.advance(dt)

func _setup_audio() -> void:
    var owner_node:=get_parent().get_parent()
    if not owner_node or not "klang" in owner_node or not owner_node.klang._enabled:
        return
    _audio=owner_node.klang.mix
    for key in ["crowd","chant_a","chant_b","goal","kick","whistle"]:
        var clip:=AudioStreamMP3.new()
        clip.data=FileAccess.get_file_as_bytes(DIR+key+".mp3")
        clip.loop=key=="crowd"
        var token: String="waldstadion_"+key
        _audio.stream_layer(token,clip,false)
        _sound[key]=_audio.layers[token]

func _cue(key: String,gain: float) -> void:
    if _sound.has(key):
        var source: AudioStreamPlayer=_sound[key]
        source.volume_linear=gain
        source.play()

func _audio_tick(dt: float,d: float) -> void:
    if d>450.:
        for voice in _sound.values():
            if voice.playing:
                voice.stop()
        return
    if _sound.is_empty():
        _setup_audio()
    if _sound.is_empty():
        return
    var strength: float=(1.-smoothstep(80.,415.,d))*(1.-.56*smoothstep(77.,107.,d))
    if not _sound.crowd.playing:
        _cue("crowd",.35*strength)
        _chant=.0
    _sound.crowd.volume_linear=.35*strength
    _chant-=dt
    if _chant<=.0 and strength>.16:
        var key: String=["chant_a","chant_b"][_verse%2]
        _cue(key,.25*strength)
        _chant=_sound[key].stream.get_length()+7.
        _verse+=1
    for key in ["chant_a","chant_b"]:
        _sound[key].volume_linear=strength*.26

func tick(dt: float,camera_position: Vector3,player_position: Vector3,rain: float,daylight: float) -> void:
    var dist:=CENTRE.distance_squared_to(player_position)
    if not _loader and dist<2240.*2240.:
        _loader=Loader.new()
        _forecourt=Forecourt.new()
        if dist>1840.*1840.:
            _loader.start()
            _forecourt.start()
    if dist>1840.*1840.:
        if visible:
            _audio_tick(.0,2000.)
            hide()
        return
    if not _built:
        _build()
    if not visible:
        show()
    var d:=sqrt(dist)
    var local_cam:=to_local(camera_position)
    var flood:=1.-smoothstep(.10,.93,daylight)
    _forecourt.tick(local_cam,dt,rain,flood)
    var weather:=Vector2(flood,rain)
    if weather.distance_squared_to(_weather)>.000007:
        _weather=weather
        for m in _materials:
            m.set_shader_parameter("flood",flood)
            if m.shader==MAIN:
                m.set_shader_parameter("rain",rain)
        _lamp.light_energy=flood*1.7
    if d>460. and _sound.is_empty():
        _forecourt.scarves(_crowd,local_cam)
        return
    _audio_tick(dt,d)
    _time+=dt
    _people(dt,local_cam)
    _forecourt.scarves(_crowd,local_cam)
    if not _match and d<364.:
        _match=Match.new()
        add_child(_match)
        _match.build(_score,_screens,_loader,_pool)
        _match.sound.connect(_cue)
    if _match:
        _match.visible=d<224.
        if _match.visible:
            _match.tick(dt,local_cam,flood)
            _cheer=_match.cheer
    for m in _moving:
        m.set_shader_parameter("seconds",_time)
        m.set_shader_parameter("cheer",_cheer)

func _exit_tree() -> void:
    if _loader:
        _loader.finish()
        _forecourt.finish()
