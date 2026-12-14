extends Node3D
const Packed=preload("res://packed.gd")
const BASE="res://content/club/"
const TABLES=[[-4.6,2.4],[4.6,2.3],[-4.7,-1.7],[4.7,-1.7],[-5.,6.2],[5.,6.2],[-3.,3.9],[3.,3.9]]
const LAMPS={
    "glow_shade":Color(2.84,.87,.32),"glow_warm":Color(4.5,2.59,1.18),"glow_rose":Color(4.,.153,.325),
    "glow_violet":Color(.84,.15,2.27),"glow_magenta":Color(2.69,.142,.85),"glow_cove":Color(1.37,.55,.19),
    "glow_blue":Color(.117,.45,3.06),"glow_exit":Color(.13,1.51,.59),"glow_onyx":Color(1.32,.91,.61)
}
const PALETTE={
    "ceiling":["301d29",.72],"lacquer":["211925",.29],"gold":["cf955d",.275,.83],
    "chrome":["c3b9c9",.19,.88],"crystal":["ffe1b6",.077,.81],
    "label":["dbc89c",.62],"label_b":["664960",.54],
    "label_c":["b03e35",.51],"paper":["e3d6c1",.71],"bottle_amber":["993a0e",.13,.3],
    "bottle_green":["0c522e",.12,.32],"bottle_clear":["83939c",.092,.38],"bottle_ruby":["821127",.13,.35],
    "bottle_blue":["11389d",.1,.37],"bottle_black":["181421",.12,.32]
}
var textures: Dictionary
var seats: Array[Vector3]=[]
var shell:=StaticBody3D.new()
var blockers:=StaticBody3D.new()
var env:=Environment.new()
var beams: Array=[]
var lights: Array[SpotLight3D]=[]
var stage_color:=0.
var marquee: StandardMaterial3D
var dance_floor: ShaderMaterial
var parade:=.0
var edge_lights: Array[SpotLight3D]=[]
var rim_lights: Array[SpotLight3D]=[]
var _level:=-1

func texture(key: String) -> Texture2D:
    if not textures.has(key):
        textures[key]=Packed.texture(BASE+key+".webp")
    return textures[key]

func _surface(k: String,baked: bool) -> Material:
    if LAMPS.has(k):
        var lamp:=StandardMaterial3D.new()
        lamp.metallic_specular=.0
        lamp.cull_mode=BaseMaterial3D.CULL_DISABLED
        var energy: Color=LAMPS[k]
        lamp.albedo_color=Color.BLACK
        lamp.emission_enabled=true
        if k=="glow_rose":
            marquee=lamp
        var intensity:=maxf(energy.r,maxf(energy.g,energy.b))
        lamp.emission=Color(energy.r/intensity,energy.g/intensity,energy.b/intensity).linear_to_srgb()
        lamp.emission_energy_multiplier=intensity
        if k=="glow_onyx":
            lamp.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
            lamp.emission_texture=texture("onyx")
        return lamp
    var m:=ShaderMaterial.new()
    if k=="mirror":
        m.shader=preload("res://club/galerie.gdshader")
        m.set_shader_parameter("prints",texture("galerie"))
        return m
    if k=="glass":
        m.shader=preload("res://club/glas.gdshader")
        m.set_shader_parameter("elevations",texture("glanz"))
        return m
    m.shader=preload("res://club/saal.gdshader")
    m.set_shader_parameter("elevations",texture("glanz"))
    m.set_shader_parameter("enamel",k.begins_with("label"))
    m.set_shader_parameter("polish",{"lacquer":.07,"floor":.024,"marble":.085,"walnut":.036}.get(k,.0))
    m.set_shader_parameter("baked_surface",baked)
    m.set_shader_parameter("baked",texture("licht"))
    if k in PALETTE:
        var row: Array=PALETTE[k]
        m.set_shader_parameter("dye",Color(row[0]))
        m.set_shader_parameter("finish",row[1])
        m.set_shader_parameter("metal",row[2] if row.size()>2 else .0)
        m.set_shader_parameter("prism",k=="crystal")
        m.set_shader_parameter("glass",k.begins_with("bottle"))
    else:
        var velvet:=k.begins_with("velvet") or k=="curtain"
        m.set_shader_parameter("cloth",texture("velvet" if k=="curtain" else k))
        m.set_shader_parameter("material_id",2 if velvet else 3 if k=="floor" else 1)
        var tint: Color={"curtain":Color("d4dbeb"),"velvet":Color("e5dbe6"),"velvet_blue":Color("c7d7e4"),"wallpaper":Color("e0dfe4"),"floor":Color("e7e5df")}.get(k,Color.WHITE)
        m.set_shader_parameter("dye",tint)
        if k=="floor":
            dance_floor=m
            m.set_shader_parameter("grain",texture("floor_nor"))
            m.set_shader_parameter("relief",.43)
        if velvet or k=="carpet" or k=="walnut":
            m.set_shader_parameter("grain",texture("velvet_nor" if velvet else k+"_nor"))
            m.set_shader_parameter("relief",.66 if velvet else .59 if k=="carpet" else .28)
        m.set_shader_parameter("finish",.86 if velvet else {"marble":.25,"walnut":.39,"floor":.38}.get(k,.76))
    return m

func setup(level: int,assets) -> void:
    textures=assets.textures
    name="Nachtgold"
    add_child(shell)
    add_child(blockers)
    blockers.collision_layer=4
    var file: Packed=assets.take("saal")
    for row in file.header.surfaces:
        var a:=[]
        a.resize(Mesh.ARRAY_MAX)
        a[Mesh.ARRAY_VERTEX]=file.next()
        a[Mesh.ARRAY_NORMAL]=file.next()
        a[Mesh.ARRAY_TEX_UV]=file.next()
        if row.k=="mirror":
            # Ten studio frames, each ordered bottom left, bottom right,
            # top right, top left as seen from the inside of the room.
            var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
            assert(uv.size()==40)
            for i in 10:
                var tile:=Vector2(i%4,floori(i/4.))
                for j in 4:
                    var corner:=Vector2(.995 if j==1 or j==2 else .005,.995 if j<2 else .005)
                    uv[i*4+j]=(tile+corner)/Vector2(4.,3.)
            a[Mesh.ARRAY_TEX_UV]=uv
        if row.baked:
            a[Mesh.ARRAY_TEX_UV2]=file.next()
        a[Mesh.ARRAY_INDEX]=file.next()
        var mesh:=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        mesh.surface_set_material(0,_surface(row.k,row.baked))
        var surface:=MeshInstance3D.new()
        surface.name=row.k
        surface.mesh=mesh
        surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(surface)
    _collision(file.next())
    assert(file.done())
    _lighting()
    quality(level)

func _shape(shape: Shape3D,at: Vector3,physical_only:=false) -> void:
    var node:=CollisionShape3D.new()
    node.shape=shape
    node.position=at
    (blockers if physical_only else shell).add_child(node)

func box(at: Vector3,size: Vector3,physical_only:=false) -> void:
    var shape:=BoxShape3D.new()
    shape.size=size
    _shape(shape,at,physical_only)

func round_prop(x: float,z: float,r: float,h: float,physical_only:=false) -> void:
    var shape:=CylinderShape3D.new()
    shape.radius=r
    shape.height=h
    _shape(shape,Vector3(x,h*.5,z),physical_only)

func _noise(x: float,seed_: int) -> float:
    var i:=floorf(x)
    var a:=fposmod(sin(i*127.1+seed_*311.7)*43758.5453,1.)
    var b:=fposmod(sin((i+1.)*127.1+seed_*311.7)*43758.5453,1.)
    return lerpf(a,b,smoothstep(.0,1.,x-i))

func _collision(top: PackedVector3Array) -> void:
    var edges:={}
    for i in range(0,top.size(),3):
        for j in 3:
            var a:=top[i+j]
            var b:=top[i+(j+1)%3]
            if edges.has([b,a]):
                edges.erase([b,a])
            else:
                edges[[a,b]]=true
    for edge in edges:
        var a: Vector3=edge[0]
        var b: Vector3=edge[1]
        var c:=Vector3(a.x,0.,a.z)
        var d:=Vector3(b.x,0.,b.z)
        top.append_array(PackedVector3Array([b,a,c,c,d,b]))
    var shape:=ConcavePolygonShape3D.new()
    shape.backface_collision=true
    shape.set_faces(top)
    _shape(shape,Vector3.ZERO)
    # Low edges stop a walking capsule. The raised show platforms also
    # exclude jumping onto performers without blocking shoulder-camera rays.
    round_prop(0.,.4,1.71,1.5,true)
    box(Vector3(0.,.75,-6.99),Vector3(12.96,1.5,3.73),true)
    box(Vector3(0.,.75,-2.93),Vector3(2.,1.5,4.76),true)
    box(Vector3(0.,-.12,0.),Vector3(22.4,.24,18.4))
    box(Vector3(0.,5.3,0.),Vector3(22.4,.2,18.4))
    for sign_ in [-1.,1.]:
        box(Vector3(11.*sign_,2.6,0.),Vector3(.18,5.2,18.1))
        box(Vector3(0.,2.6,8.97*sign_),Vector3(22.1,5.2,.26))
        box(Vector3(7.02*sign_,2.58,-4.76),Vector3(1.04,5.1,.43))
        round_prop(7.75*sign_,-4.75,.34,5.1)
        round_prop(6.9*sign_,6.7,.34,5.1)
        var x: float=6. if sign_>0 else -5.7
        round_prop(x,.35,.645,.4)
        round_prop(x,.35,.632,1.5,true)
        round_prop(x,.05,.043,5.1)
    box(Vector3(-8.98,.59,1.2),Vector3(2.82,1.18,8.22))
    box(Vector3(-10.64,1.93,1.2),Vector3(.58,3.86,8.61))
    box(Vector3(-9.28,.54,-4.25),Vector3(1.,1.08,2.03))
    box(Vector3(-1.55,.48,7.65),Vector3(.22,.96,1.52))
    for z in [-2.6,1.4,5.4]:
        round_prop(9.,z,.47,.68)
        box(Vector3(10.49,.67,z),Vector3(.83,1.34,3.29))
        for s in [-1.,1.]:
            box(Vector3(9.96,.6,z+1.31*s),Vector3(1.16,1.2,.68))
    for j in 5:
        round_prop(-7.12,-2.+1.5*j,.215,.86)
    for pair in TABLES:
        var x: float=pair[0]
        var z: float=pair[1]
        round_prop(x,z,.41,.65)
        for off: float in [-.95,.95]:
            var a: float=atan2(z+1.,x)+off+(_noise(x*7.3+off,11)-.5)*.4
            var r: float=.76+_noise(z*5.1+off,12)*.07
            var cx: float=x+cos(a)*r
            var cz: float=z+sin(a)*r
            round_prop(cx,cz,.368,.83)
            seats.append(Vector3(cx,atan2(x-cx,z-cz)-(_noise(x*3.7+z+off,13)-.5)*.7,cz))

func _spot(at: Vector3,to: Vector3,hue: Color,power: float,angle: float,reach: float,shadow:=false) -> SpotLight3D:
    var lamp:=SpotLight3D.new()
    lamp.light_color=hue
    lamp.light_energy=power
    lamp.light_bake_mode=Light3D.BAKE_DISABLED
    lamp.spot_range=reach
    lamp.spot_angle=angle
    lamp.spot_angle_attenuation=1.38
    lamp.spot_attenuation=1.24
    lamp.shadow_bias=.013
    lamp.shadow_normal_bias=.59
    lamp.shadow_blur=1.48
    lamp.light_size=.062 if shadow else .105
    lamp.shadow_opacity=.82
    add_child(lamp)
    lamp.position=at
    lamp.look_at(to_global(to))
    if shadow:
        lights.append(lamp)
    return lamp

func _pool(at: Vector3,hue: Color,power: float,reach: float) -> void:
    var l:=OmniLight3D.new()
    l.light_color=hue
    l.light_energy=power
    l.light_bake_mode=Light3D.BAKE_DISABLED
    l.omni_range=reach
    l.omni_attenuation=1.33
    add_child(l)
    l.position=at

func _beam(at: Vector3,to: Vector3,hue: Color,angle: float,power: float) -> void:
    var l:=_spot(at,to,hue,power,angle,at.distance_to(to)+2.2)
    var cone:=CylinderMesh.new()
    cone.top_radius=.033
    cone.bottom_radius=tan(deg_to_rad(angle))
    cone.height=1.
    cone.cap_bottom=false
    cone.cap_top=false
    var m:=ShaderMaterial.new()
    m.shader=preload("res://club/dunst.gdshader")
    cone.material=m
    var shaft:=MeshInstance3D.new()
    shaft.mesh=cone
    shaft.rotation.x=PI*.5
    shaft.position.z=-.5
    shaft.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    l.add_child(shaft)
    shaft.set_instance_shader_parameter("beam",Vector3(hue.r,hue.g,hue.b))
    beams.append({"lamp":l,"to":to,"mesh":shaft,"hue":hue,"power":power})

func _lighting() -> void:
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("120916")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("deafce")
    env.ambient_light_energy=.135
    env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
    env.tonemap_mode=Environment.TONE_MAPPER_AGX
    env.tonemap_exposure=1.22
    env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
    env.glow_intensity=.55
    env.glow_strength=.93
    env.glow_bloom=.0
    env.glow_hdr_threshold=.91
    env.ssao_radius=.57
    env.ssao_intensity=2.45
    env.ssao_power=1.68
    env.ssao_light_affect=.55
    # The studio atlas supplies offscreen reflections. At high quality
    # the moving performers and stage lights also reflect in the varnish.
    env.ssr_max_steps=36
    env.ssr_depth_tolerance=.14
    env.fog_enabled=true
    env.fog_density=.0024
    env.fog_light_color=Color("480e26")
    env.fog_light_energy=.38
    var key:=Color("ffe5d4")
    _spot(Vector3(-2.31,3.77,4.12),Vector3(-.25,1.62,.76),key,8.35,24.,7.35,true)
    _spot(Vector3(2.81,3.25,3.5),Vector3(-.2,1.74,.65),Color("c4bfff"),1.97,32.,6.)
    _spot(Vector3(1.63,3.58,-1.62),Vector3(-.22,1.62,.73),Color("dc2052"),6.12,22.,5.28)
    _pool(Vector3(0.,2.86,5.46),Color("ff8690"),3.65,5.3)
    _pool(Vector3(-7.95,2.09,1.38),Color("ffc6a1"),3.18,4.2)
    _pool(Vector3(-8.01,2.25,-3.11),Color("bd6bff"),3.47,4.1)
    for z in [-2.6,1.4,5.4]:
        _pool(Vector3(8.87,2.06,z),Color("ff546b"),3.44,3.26)
    for s in [-1.,1.]:
        var hue: Color=Color("ff123e") if s<0 else Color("ec2569")
        _spot(Vector3(2.15*s,4.47,-3.17),Vector3(3.41*s,1.28,-5.95),key,9.,31.,7.6,true)
        _pool(Vector3(4.83*s,2.64,3.69),Color("ff5f5c"),3.29,5.79)
        _pool(Vector3(5.46*s,2.5,-1.),Color("fa4472"),3.21,5.2)
        _pool(Vector3(4.43*s,1.5,-7.44),hue,4.52,3.46)
        _beam(Vector3(s*5.57,4.29,-3.55),Vector3(-s*.41,.56,1.22),hue,10.,8.85)
        _beam(Vector3(s*2.83,4.26,-3.45),Vector3(s*3.68,.56,-6.52),Color("aa41da") if s<0 else Color("ff875a"),12.,6.15)
        # Footlights graze the drape from below, framing the wings.
        _spot(Vector3(5.85*s,.69,-7.51),Vector3(5.35*s,3.71,-8.34),Color("ff073d"),5.21,21.,5.3)
    # Opposing grazing lights keep a moving silhouette clear of the drape.
    for p: Vector3 in [Vector3(-.2,.55,.49),Vector3(-3.58,.55,-6.27),Vector3(3.58,.55,-6.27)]:
        edge_lights.append(_spot(p+Vector3(2.45,2.24,-1.23),p+Vector3(.0,1.05,.0),Color("7673ff"),7.4,29.,5.2))
        rim_lights.append(_spot(p+Vector3(-.91,2.74,-1.47),p+Vector3(.0,1.12,.0),Color("ff2147"),6.8,27.,4.2))
    advance(.0,.0)

func quality(value: int) -> void:
    if value==_level:
        return
    _level=value
    env.ssr_enabled=value>=2
    env.glow_enabled=value>0
    env.ssao_enabled=value>0
    for i in lights.size():
        lights[i].shadow_enabled=i==0 or value>=2

func advance(t: float,encore: float,dt:=.0,artist:=-1) -> void:
    stage_color=move_toward(stage_color,encore,dt*1.6)
    var phase:=t*112.5/60.
    var accent:=pow(.5+.5*cos(TAU*phase),3.)
    var phrase:=.5+.5*sin(TAU*phase/16.)
    parade=maxf(.0,parade-dt)
    if dance_floor:
        var spin:=phase*TAU/64.
        dance_floor.set_shader_parameter("projector",Vector3(cos(spin),sin(spin),.63+.5*stage_color+.16*accent))
    if marquee:
        marquee.emission_energy_multiplier=4.7+1.6*phrase+1.7*stage_color+.65*accent
    for i in rim_lights.size():
        var featured:=1. if i==artist else .0
        var strength:=.62+.38*sin(phase*PI*.25+i*2.1)
        edge_lights[i].light_color=Color("6456ff").lerp(Color("53b5ff"),.34*phrase+.20*stage_color)
        edge_lights[i].light_energy=(7.85+1.6*phrase+1.35*featured)*(1. if artist<0 or i==artist else .54)
        rim_lights[i].light_energy=6.2+3.1*strength+2.8*featured+1.95*stage_color
        rim_lights[i].light_color=Color("ff103e").lerp(Color("ffb050"),maxf(featured*minf(1.,parade),.21*strength))
        lights[i].light_energy=(7.68+.46*accent)*(1. if artist<0 else 1.07 if artist==i else .41)
    env.glow_intensity=.52+.095*stage_color+.045*phrase
    for i in beams.size():
        var b: Dictionary=beams[i]
        var l: SpotLight3D=b.lamp
        var target: Vector3=b.to+Vector3((.83+.47*stage_color)*sin(phase*PI*.125+i*1.6),.0,.45*cos(phase*PI*.125+i))
        l.look_at(to_global(target))
        var distance: float=l.position.distance_to(target)
        b.mesh.scale=Vector3(distance,distance,distance)
        b.mesh.position.z=-distance*.5
        var mix_: float=.5+.5*sin(t*.184+i*2.1)
        l.light_color=b.hue.lerp(Color("ffab5c") if i%2 else Color("e30e4e"),.29*mix_+.57*stage_color)
        l.light_energy=b.power*(.82+.18*mix_+.31*stage_color+.17*accent)
        var col: Color=l.light_color
        b.mesh.set_instance_shader_parameter("beam",Vector3(col.r,col.g,col.b))
