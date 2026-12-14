extends MultiMeshInstance3D

# One shared pool for spray, swimming strokes and entry splashes. A droplet
# keeps its launch position and velocity in world space. Only upload births
# and replacements, the shader integrates the rest of each flight.
const LIMIT := 384
const GRAVITY := 9.81
var _source: Array[Transform3D]=[]
var _flight:=PackedColorArray()
var _colour:=PackedColorArray()
var _until:=PackedFloat32Array()
var _clock:=.0
var _count:=0
var _random:=RandomNumberGenerator.new()
var _material:=ShaderMaterial.new()

func _init(froth: Texture2D=null) -> void:
    name="Gischt"
    _random.seed=918273
    _material.shader=preload("res://river/stromspray.gdshader")
    _material.set_shader_parameter("flecks",froth)
    var drop:=QuadMesh.new()
    drop.material=_material
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_colors=true
    multimesh.use_custom_data=true
    multimesh.mesh=drop
    multimesh.instance_count=LIMIT
    multimesh.visible_instance_count=0
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    layers=1<<17 # Same exclusion from the planar mirror as collision mist.
    extra_cull_margin=14.
    _source.resize(LIMIT)
    _flight.resize(LIMIT)
    _colour.resize(LIMIT)
    _until.resize(LIMIT)

func _upload(i: int) -> void:
    multimesh.set_instance_transform(i,_source[i])
    multimesh.set_instance_custom_data(i,_flight[i])
    multimesh.set_instance_color(i,_colour[i])

func _launch(p: Vector3,v: Vector3,r: float,c: Color,delay: float) -> void:
    var i:=_count
    var birth:=_clock+delay
    _source[i]=Transform3D(Basis.from_scale(Vector3.ONE*r),p)
    _flight[i]=Color(v.x,v.y,v.z,birth)
    _colour[i]=c
    _until[i]=birth+2.*v.y/GRAVITY+.026
    _upload(i)
    _count+=1

func burst(point: Vector3,velocity: Vector3,intensity: float,stroke:=false) -> void:
    var count:=19 if stroke else int(74.+intensity*244.)
    if not stroke:
        _count=0
    count=mini(count,LIMIT-_count)
    for j in count:
        var theta:=TAU*(j+_random.randf())/maxf(1.,count)
        var dir:=Vector3(cos(theta),.0,sin(theta))
        var weight:=_random.randf_range(.52,1.)
        var p:=point+dir*_random.randf_range(.12,.41)
        var lift:=(1.55+4.05*intensity)*weight
        var drift:=(.73+1.86*intensity)*_random.randf_range(.63,1.)
        var v:=Vector3(velocity.x,.0,velocity.z)*.18+dir*drift+Vector3.UP*lift
        var r:=_random.randf_range(.0025,.0135)*(.55+.65*intensity)
        if _random.randf()<.17:
            v.y*=.57
            r*=1.43
        if stroke:
            v*=.66
            r*=.69
        var delay:=_random.randf_range(.0,.059)
        var c:=Color(.13,.25,.26,.32).lerp(Color(.78,.86,.88,.79),_random.randf())
        _launch(p,v,r,c,delay)

func bow(point: Vector3,forward: Vector3,speed: float,power: float,half_size: Vector2,
        count: int,load_side:=.0,interval:=.0) -> void:
    var right:=Vector3(forward.z,.0,-forward.x)
    var n:=mini(count,LIMIT-_count)
    var plane:=smoothstep(4.,22.,absf(speed))
    var scale:=(.45+.55*power)*(.81+.19*plane)
    for j in n:
        # Desynchronise both the origins and the ages within a physics step.
        # At full throttle MONA covers 41 cm even at 60 Hz.
        var age:=interval*(j+_random.randf())/n
        var side:=1. if _random.randf()<.5-.14*load_side else -1.
        var fan:=right*side
        var impact:=1.-.39*side*load_side
        var start:=point-forward*(age*speed)
        var v:=Vector3.ZERO
        var r:=_random.randf()
        var strength:=_random.randf_range(.42,1.)
        var kind:=_random.randf()
        var mist:=kind<.39
        var radius:=_random.randf_range(.004,.012)
        var opacity:=_random.randf_range(.54,.91)
        if mist:
            radius=.12+.148*r
            opacity=.23+.25*strength
        elif kind<.74:
            radius=.018+.024*r
            opacity*=.79
        if _random.randf()<.32:
            # Aerated prop wash boils out from below the bathing platform.
            start+=fan*half_size.y*(.14+.66*r)-forward*half_size.x*1.48
            v=forward*speed*_random.randf_range(.09,.32)
            v+=fan*strength*1.31+Vector3.UP*strength*(.63+1.17*power)
            radius*=.9
        else:
            # The immersed chine is further aft as the bow lifts on plane.
            start+=fan*half_size.y*(.71+.38*r)+forward*(.65-1.6*r-.29*plane)
            start.y+=.052*power
            v=forward*speed*_random.randf_range(.26,.65)
            var climb:=(1.38+1.89*power)*strength*impact
            if mist:
                climb*=.81
            v+=fan*strength*(1.09+3.46*power)*impact+Vector3.UP*climb
            radius*=impact
        _launch(start,v,radius*scale,Color(.78,.89,.95,opacity*scale),interval-age)

func advance(dt: float,daylight:=1.) -> void:
    if _count==0:
        return
    _clock+=dt
    var i:=0
    while i<_count:
        if _until[i]>_clock:
            i+=1
            continue
        _count-=1
        if _count>i:
            _source[i]=_source[_count]
            _flight[i]=_flight[_count]
            _until[i]=_until[_count]
            _colour[i]=_colour[_count]
            _upload(i)
    if _count==0:
        _clock=.0
    _material.set_shader_parameter("flight_time",Vector2(_clock,daylight))
    multimesh.visible_instance_count=_count
