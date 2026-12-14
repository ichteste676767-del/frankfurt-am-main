extends MultiMeshInstance3D
## Water coming off a rolling tyre keeps the velocity of the tread at
## detachment. Flecks are short streaks aligned with their ballistic arc.
const M = preload("res://rad/masse.gd")
const SLOTS := 118
const GRAVITY:=Vector3(.0,-9.81,.0)
const WHEEL:=[M.REAR,M.FRONT]
var _live:=0
var _carry:=.0
var _pos:=PackedVector3Array()
var _velocity:=PackedVector3Array()
var _edge:=PackedFloat32Array()
var _width:=PackedFloat32Array()
var _rng:=RandomNumberGenerator.new()
var _data:=PackedFloat32Array()
var _last:=Transform3D.IDENTITY
var _clear:=true
var _last_light:=.0
var _water:StandardMaterial3D

func setup() -> void:
    _rng.seed=69
    _pos.resize(SLOTS)
    _velocity.resize(SLOTS)
    _edge.resize(SLOTS)
    _width.resize(SLOTS)
    _data.resize(SLOTS*12)
    var drop:=SphereMesh.new()
    drop.radius=.5
    drop.height=1.
    drop.radial_segments=4
    drop.rings=1
    _water=StandardMaterial3D.new()
    _water.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    _water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    _water.albedo_color=Color(.81,.89,.97,.56)
    drop.material=_water
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.mesh=drop
    multimesh.instance_count=SLOTS
    multimesh.visible_instance_count=0
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    custom_aabb=AABB(Vector3(-5.,-.8,-5.),Vector3(10.,2.8,10.))
    physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    hide()

func reset() -> void:
    _live=0
    _clear=true
    _carry=.0
    multimesh.visible_instance_count=0
    hide()

func _throw(at:Transform3D,index:int,speed:float,impact:float) -> void:
    if _live>=SLOTS: return
    var a:=_rng.randf_range(.18,.86)
    var side:=1. if _rng.randi()&1 else -1.
    var p:Vector3=WHEEL[index]+Vector3(.018*side,-cos(a)*M.RADIUS,-sin(a)*M.RADIUS)
    var energy:=_rng.randf_range(.42,.91)
    var v:=Vector3(side*(.21+_rng.randf()*.51+impact*.79),minf(2.84,sin(a)*speed*.54)+impact*.58,speed*(1.-cos(a)))
    _velocity[_live]=at.basis*v*energy
    _pos[_live]=at*p
    _width[_live]=_rng.randf_range(.004,.013)
    _edge[_live]=at.origin.y+.004
    _live+=1

func _publish(i:int) -> void:
    var v:=_velocity[i]
    var up:=v.normalized()
    var side:=up.cross(Vector3.BACK).normalized()*_width[i]
    var z:=side.cross(up)
    var depth:=clampf(v.length()*.011,.012,.049)
    up*=depth
    var point:=_pos[i]-global_position
    var o:=i*12
    _data[o]=side.x
    _data[o+1]=up.x
    _data[o+2]=z.x
    _data[o+3]=point.x
    _data[o+4]=side.y
    _data[o+5]=up.y
    _data[o+6]=z.y
    _data[o+7]=point.y
    _data[o+8]=side.z
    _data[o+9]=up.z
    _data[o+10]=z.z
    _data[o+11]=point.z

func tick(dt:float,frame:Transform3D,drive,day:float,enabled:bool) -> void:
    var rate:=.0
    if enabled and drive.grounded and drive.rain>.11:
        rate=(16.+drive.speed*12.)*drive.rain*smoothstep(.94,4.,drive.speed)
        rate*=1.+drive.skid*1.35
    if rate<=.0 and _live==0:
        _clear=true
        return
    if _clear:
        _last=frame
        _clear=false
    var i:=0
    while i<_live:
        _pos[i]+=(_velocity[i]+GRAVITY*(dt*.5))*dt
        _velocity[i]+=GRAVITY*dt
        if _pos[i].y<_edge[i]:
            _live-=1
            _pos[i]=_pos[_live]
            _velocity[i]=_velocity[_live]
            _width[i]=_width[_live]
            _edge[i]=_edge[_live]
        else:
            i+=1
    _carry+=dt*rate
    while _carry>=1.:
        _carry-=1.
        _throw(_last.interpolate_with(frame,_rng.randf()),1 if _rng.randf()>.72 else 0,drive.speed,drive.skid)
    _last=frame
    if _live<=0:
        reset()
        return
    if absf(_last_light-day)>.02:
        _last_light=day
        _water.albedo_color=Color(.7,.83,.96,.29+day*.28)
    global_position=frame.origin
    for j in _live: _publish(j)
    multimesh.buffer=_data
    multimesh.visible_instance_count=_live
    visible=true
