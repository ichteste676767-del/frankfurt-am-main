extends Node3D
## The machine and the saucer remain part of the flat. Only the single
## cream demitasse above the right saucer becomes a moving object.
const Flat=preload("res://wohnung/wohnung.gd")
const Form=preload("res://genuss/geschirr.gd")
const CUP:=Vector3(9.106,1.070,-3.121)
const NOZZLE:=Vector3(9.106,1.183,-3.123)
const SWITCH:=Vector3(9.09,1.37,-2.988)
const GLASS:=Vector3(8.054,.8242,7.027)
const JUG:=Vector3(8.677,.8204,7.059)
const SPOUT:=Vector3(-.039,.196,0.)
const GRIP:=Vector3(.101,.119,0.)
const CUP_EDGE:=Vector3(.0,.065,-.037)
const GLASS_EDGE:=Vector3(.0,.134,-.0394)
const BODY_MASK:=1<<11
var coffee:=false
var vessel:MeshInstance3D
var jug:MeshInstance3D
var liquid:MeshInstance3D
var steam:MeshInstance3D
var cascade:MeshInstance3D
var _shade:MeshInstance3D
var _jug_shade:MeshInstance3D
var _fingers:Array[MeshInstance3D]=[]
var _inner:ShaderMaterial
var _jet:ShaderMaterial
var _neck:ShaderMaterial
var _haze:ShaderMaterial
var _bounce:OmniLight3D
var _pottery:ShaderMaterial
var _crystal:ShaderMaterial
var _materials:Array[ShaderMaterial]=[]
var _ambi:=Vector2(-1.,-1.)
var _time:=.0
var _slosh:=Vector2.ZERO
var _swing:=Vector2.ZERO
var _last:=Vector3.INF
var _speed:=Vector3.ZERO
var _room:Flat
var _taken:=0
var base:=Transform3D.IDENTITY
var edge:=Vector3.ZERO
var outlet:=Vector3.ZERO
var plane:=.0

func _material(shader:Shader) -> ShaderMaterial:
    var m:=ShaderMaterial.new()
    m.shader=shader
    return m

func _item(title:String,mesh:Mesh,mat:ShaderMaterial,at:Vector3) -> MeshInstance3D:
    var obj:=MeshInstance3D.new()
    obj.name=title
    obj.mesh=mesh
    obj.material_override=mat
    obj.layers=BODY_MASK
    obj.position=at
    obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(obj)
    return obj

func _contact(at:Vector3,width:float) -> MeshInstance3D:
    var plane_mesh:=PlaneMesh.new()
    plane_mesh.size=Vector2.ONE*width
    var m:=_material(preload("res://genuss/kontakt.gdshader"))
    m.render_priority=-1
    return _item("Schatten",plane_mesh,m,at+Vector3.UP*.0006)

func build(hot:bool) -> void:
    coffee=hot
    name="Espresso" if coffee else "Schoppen"
    base=Transform3D(Basis(Vector3.UP,PI),CUP) if coffee else Transform3D(Basis.IDENTITY,GLASS)
    edge=CUP_EDGE if coffee else GLASS_EDGE
    _pottery=_material(preload("res://genuss/glasur.gdshader"))
    _inner=_material(preload("res://genuss/pegel.gdshader"))
    _materials=[_pottery,_inner]
    _inner.set_shader_parameter("coffee",coffee)
    if coffee:
        # A soft return from the pale counter on the shaded side of the
        # face. Only the hero and cup receive it, no room or shadow pass.
        _bounce=OmniLight3D.new()
        _bounce.name="Arbeitsplatte"
        _bounce.position=Vector3(8.344,1.56,-3.124)
        _bounce.light_cull_mask=(1<<10)|(1<<11)
        _bounce.light_bake_mode=Light3D.BAKE_DISABLED
        _bounce.light_color=Color("ffd6ac")
        _bounce.light_specular=.22
        _bounce.omni_range=1.92
        _bounce.omni_attenuation=1.29
        _bounce.light_volumetric_fog_energy=.0
        _bounce.light_size=.178
        add_child(_bounce)
        vessel=_item("Mokka",Form.new().espresso(),_pottery,CUP)
        _haze=_material(preload("res://genuss/duft.gdshader"))
        _haze.render_priority=3
        var billboard:=QuadMesh.new()
        billboard.size=Vector2(.159,.176)
        steam=_item("Duft",billboard,_haze,CUP)
        steam.extra_cull_margin=.24
    else:
        _pottery.set_shader_parameter("bembel",true)
        _crystal=_material(preload("res://genuss/kristall.gdshader"))
        _crystal.render_priority=1
        vessel=_item("Geripptes",Form.new().geripptes(),_crystal,GLASS)
        jug=_item("Handbembel",Form.new().bembel(),_pottery,JUG)
        _neck=_material(preload("res://genuss/krughals.gdshader"))
        _materials.append(_neck)
        var meniscus:=PlaneMesh.new()
        meniscus.size=Vector2(.065,.065)
        meniscus.subdivide_width=29
        meniscus.subdivide_depth=11
        var cider:=_item("Most",meniscus,_neck,Vector3.ZERO)
        cider.reparent(jug,false)
        cider.extra_cull_margin=.204
        var cork:=_material(preload("res://genuss/glasur.gdshader"))
        cork.set_shader_parameter("cork",true)
        _materials.append_array([_crystal,cork])
        _item("Deckel",Form.new().coaster(),cork,GLASS-Vector3.UP*.004)
        _jug_shade=_contact(JUG,.197)
        for i in 2:
            var stamp:=_contact(GLASS,.126)
            stamp.hide()
            _fingers.append(stamp)
        _contact(GLASS-Vector3.UP*.004,.154)
    _shade=_contact(base.origin,.081 if coffee else .089)
    _jet=_material(preload("res://genuss/guss.gdshader"))
    _jet.set_shader_parameter("coffee",coffee)
    cascade=_item("Strahl",Form.new().stream(),_jet,base.origin)
    cascade.custom_aabb=AABB(Vector3(-.18,-.02,-.11),Vector3(.42,.41,.26))
    cascade.hide()
    liquid=_item("Pegel",Form.new().fluid(),_inner,base.origin)
    liquid.custom_aabb=AABB(Vector3(-.05,0.,-.05),Vector3(.1,.15,.1))
    liquid.hide()
    vessel.transform=base

func attach(flat:Flat) -> void:
    if not flat: return
    _room=flat
    # The room owns all static props. Only clear our own bit on return.
    var bit:=Flat.TAKEN_COFFEE if coffee else Flat.TAKEN_GLASS_A
    _taken=bit & ~flat.taken_mask
    flat.taken_mask|=_taken

func detach() -> void:
    if is_instance_valid(_room):
        _room.taken_mask&= ~_taken
    _room=null
    _taken=0
    _last=Vector3.INF
    _speed=Vector3.ZERO
    _swing=Vector2.ZERO
    _slosh=Vector2.ZERO

func lighting(day:float,power:float) -> void:
    if _ambi.distance_squared_to(Vector2(day,power))<.000006: return
    _ambi=Vector2(day,power)
    if _bounce: _bounce.light_energy=.34*power+.18*day
    for m in _materials:
        m.set_shader_parameter("daylight",day)
        m.set_shader_parameter("lamps",power)

func hand_contact(h) -> void:
    # The furniture light is baked. Add the small moving contact under
    # each hand, clipped to the usable part of the near table edge.
    for i in _fingers.size():
        var hand:=_fingers[i]
        var side:="Left" if i==0 else "Right"
        var first:int=h.slots[side+"Finger0"]
        var finger:Vector3=to_local(h.to_global(h.matrices[first+7].origin))
        var palm:Vector3=to_local(h.to_global(h.matrices[first+6].origin))
        var at:=finger.lerp(palm,.41)
        var power:=smoothstep(6.91,7.,at.z)*(1.-smoothstep(.849,.95,at.y))
        hand.visible=power>.015 and at.y>.801 and at.x>7.69 and at.x<10.72
        if not hand.visible: continue
        hand.position=Vector3(at.x,.821,maxf(7.005,at.z))
        hand.material_override.set_shader_parameter("strength",power*.38)

func _waterline(dt:float,portion:float,contact:float) -> Vector3:
    # An underdamped pendulum in world space. Filtering acceleration avoids
    # a one-frame impulse when the player starts or returns to the kitchen.
    var here:=vessel.position
    if dt>.0001 and _last.is_finite():
        var speed:=(here-_last)/dt
        var force:=Vector2(speed.x-_speed.x,speed.z-_speed.z)/dt
        _speed=speed
        var step:=minf(dt,.06)
        var count:=ceili(step*120.)
        var h:=step/count
        var target:=force.limit_length(5.)*.027
        for i in count:
            _swing+=((target-_slosh)*237.-_swing*11.)*h
            _slosh+=_swing*h
    _last=here
    var wave:=_slosh*(1.-contact)
    var normal:=vessel.basis.transposed()*Vector3(wave.x,1.,wave.y).normalized()
    var height:=.0542 if coffee else .123
    var radius:=.0347 if coffee else .038
    var reach:=radius*Vector2(normal.x,normal.z).length()
    plane=height*portion*normal.y
    # When the bottom starts to show, a simple plane through the centre
    # gains volume. Match the circular segment by integrating narrow chords.
    if reach>plane and portion>.001:
        var lo:=-reach
        var hi:=plane
        for pass_ in 8:
            var test:=(lo+hi)*.5
            var volume:=.0
            for i in 12:
                var x:=(i-5.5)/6.
                volume+=sqrt(1.-x*x)*maxf(.0,test-x*reach)
            if volume>plane*9.495: hi=test
            else: lo=test
        plane=(lo+hi)*.5
    plane=lerpf(minf(plane,height*normal.y-reach),height*normal.y-reach,contact)
    return normal

func frame(dt:float,portion:float,flow:float,contact:float,heat:float,breath:float,elapsed:float=-1.) -> void:
    _time=fposmod(_time+dt,256.)
    var normal:=_waterline(dt,portion,contact)
    var raise:=vessel.position.y-base.origin.y
    _shade.material_override.set_shader_parameter("strength",.69*(1.-smoothstep(.0,.088,raise)))
    liquid.visible=portion>.003
    if liquid.visible:
        liquid.transform=vessel.transform
        _inner.set_shader_parameter("level",plane)
        _inner.set_shader_parameter("up_axis",normal)
        _inner.set_shader_parameter("hot",heat)
        _inner.set_shader_parameter("clock",_time)
        _inner.set_shader_parameter("agitation",minf(1.,flow+_slosh.length()*4.))
    if coffee:
        steam.visible=heat>.01 and portion>.02
        if steam.visible:
            steam.position=vessel.transform*Vector3(0.,.062,.0)
            _haze.set_shader_parameter("clock",_time)
            _haze.set_shader_parameter("hot",heat*smoothstep(.02,.18,portion)*(1.-.94*contact))
            _haze.set_shader_parameter("breath",breath)
        outlet=NOZZLE
    else:
        _crystal.set_shader_parameter("amount",portion)
        _crystal.set_shader_parameter("up_axis",normal)
        _crystal.set_shader_parameter("level",plane)
        _neck.set_shader_parameter("slope",jug.basis.x.y/maxf(.048,jug.basis.y.y))
        _neck.set_shader_parameter("clock",_time)
        _neck.set_shader_parameter("flow",flow)
        _jug_shade.material_override.set_shader_parameter("strength",.64*(1.-smoothstep(.0,.145,jug.position.y-JUG.y)))
        outlet=jug.transform*SPOUT
    cascade.visible=flow>.002
    if cascade.visible:
        cascade.position=base.origin+Vector3.UP*(.008+plane)
        _jet.set_shader_parameter("clock",_time)
        _jet.set_shader_parameter("elapsed",elapsed)
        _jet.set_shader_parameter("flow",flow)
        _jet.set_shader_parameter("outlet",outlet-cascade.position)
