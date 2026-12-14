extends RefCounted

# History of the transom in world metres. Drift each sample with its own
# current. Old sections do not turn or brake when the driver does.
const SLOTS:=26
const STEP:=.205
const LIFETIME:=4.85
var active:=false
var centre:=Vector2.ZERO
var axis:=Vector2.RIGHT
var half:=Vector2(3.05,1.125)
var speed:=.0
var power:=.0
var samples:=PackedVector4Array()
var drift:=PackedVector2Array()
var _bounds:=PackedVector4Array()
var count:=0
var _spray:=.0
var _direction:=1.
var _dirty:=false
var _recording:=false
var _previous_axis:=Vector2.ZERO
var _turn_load:=.0

func _init() -> void:
    samples.resize(SLOTS)
    drift.resize(SLOTS)
    _bounds.resize(5)

func boat(p: Vector3,forward: Vector3,velocity: float,length: float,beam: float) -> void:
    var xy:=Vector2(p.x,p.z)
    var f:=Vector2(forward.x,forward.z)
    if not xy.is_finite() or not f.is_finite() or f.length_squared()<.001 or not is_finite(velocity):
        clear()
        return
    var direction:=signf(velocity) if absf(velocity)>.45 else _direction
    if xy.distance_squared_to(centre)>144. or direction!=_direction:
        # A reversal moves the source to the other end of the hull. Never
        # interpolate a wave through the cockpit or across a fast travel.
        count=0
        _recording=false
        _previous_axis=Vector2.ZERO
        _turn_load=.0
    _direction=direction
    active=true
    centre=xy
    axis=f.normalized()*direction
    half=Vector2(clampf(length*.5,.85,9.),clampf(beam*.5,.36,3.8))
    speed=clampf(absf(velocity),.0,48.)
    power=smoothstep(.35,11.5,speed)
    _dirty=true

func clear() -> void:
    if active:
        active=false
        speed=.0
        power=.0
        _spray=.0
        _recording=false
        _previous_axis=Vector2.ZERO
        _turn_load=.0
        _dirty=true

func _record(time: float,flow: Vector2) -> void:
    var stern:=centre-axis*(.90*half.x)
    var latest:=Vector4(stern.x,stern.y,time,power)
    var split:=count<2 or not _recording
    if not split:
        var old:=samples[1]
        split=time-old.z>=STEP
    if split:
        count=mini(count+1,SLOTS)
        for i in range(count-1,0,-1):
            samples[i]=samples[i-1]
            drift[i]=drift[i-1]
    samples[0]=latest
    drift[0]=flow
    _recording=true

# Five overlapping endpoint ranges cover the 25 line segments. Boxes are
# rebuilt after drift, so a curve, stop or crossing cannot hide a valid leg.
func _index() -> void:
    for section in 5:
        var first:=section*5
        if first+1>=count:
            break
        var a:=samples[first]
        var box:=Vector4(a.x,a.y,a.x,a.y)
        for i in range(first+1,mini(count,first+6)):
            var b:=samples[i]
            box.x=minf(box.x,b.x)
            box.y=minf(box.y,b.y)
            box.z=maxf(box.z,b.x)
            box.w=maxf(box.w,b.y)
        _bounds[section]=box

func advance(dt: float,time: float,river,mat: ShaderMaterial,drops: MultiMeshInstance3D) -> void:
    if not _dirty and count==0:
        return
    if dt>.0:
        for i in count:
            samples[i].x+=dt*drift[i].x
            samples[i].y+=dt*drift[i].y
        while count>0 and time-samples[count-1].z>LIFETIME+.27:
            count-=1
        if active and power>.001:
            # Lateral acceleration loads the outside chine. The flank used
            # in the shader is (axis.y,-axis.x), opposite to positive cross.
            var rate:=_previous_axis.cross(axis)/maxf(.001,dt)
            var load:=clampf(-rate*speed/15.,-1.,1.)
            _turn_load=lerpf(_turn_load,load,1.-exp(-dt*8.))
            _previous_axis=axis
            var origin:=Vector3(centre.x,river.LEVEL,centre.y)
            var flow: Vector3=river.current_at(origin)
            _record(time,Vector2(flow.x,flow.z))
            _spray+=minf(dt,.04)*power*(468.+207.*smoothstep(8.,23.,speed))
            if _spray>=1.:
                var f:=Vector3(axis.x,.0,axis.y)
                var bow:=origin+f*half.x*.45
                bow.y=river.base_level(bow)+.048
                drops.bow(bow,f,speed,power,half,int(_spray),_turn_load,minf(dt,.04))
                _spray-=floorf(_spray)
        else:
            _recording=false
            _previous_axis=Vector2.ZERO
            _turn_load=.0
        if count>1:
            _index()
            mat.set_shader_parameter("track_bounds",_bounds)
            mat.set_shader_parameter("track",samples)
    if dt>.0 or _dirty:
        mat.set_shader_parameter("track_size",count)
        mat.set_shader_parameter("turn_load",_turn_load)
    if _dirty:
        mat.set_shader_parameter("drive_sign",_direction)
        mat.set_shader_parameter("vessel",Vector4(centre.x,centre.y,axis.x,axis.y))
        mat.set_shader_parameter("hull",Vector4(half.x,half.y,power,1. if active else .0))
        _dirty=false

# Pressure and free crests match the near-field shader. Used for swimmers,
# camera clearance and tests. The hull itself rests on the incident waves,
# not the waves it has just generated.
func elevation(p: Vector2,time: float,detached_only:=false) -> float:
    var h:=.0
    var offset:=p-centre
    if not detached_only and power>.001:
        var bow:=half.x-offset.dot(axis)
        if bow>-.6 and bow<2.6*half.x:
            var on:=smoothstep(-.48,.57,bow)*(1.-smoothstep(1.48*half.x,2.6*half.x,bow))
            var span:=half.y*(.24+.82*smoothstep(-.17,half.x,bow))+.135*bow
            var side:=offset.cross(axis)
            var cross:=absf(side)-span
            var load:=1.-.34*_turn_load*clampf(side*1.6,-1.,1.)
            h=.158*power*on*exp(-3.9*cross*cross)*cos(3.*cross)*load
    if count<2:
        return h
    var best:=225.
    var at:=Vector4.ZERO
    for i in range(1,count):
        var a:=samples[i-1]
        var b:=samples[i]
        # A hull must not lift itself with its own attached bow wave.
        # After a turn the earlier wake has propagated away independently.
        if detached_only and time-a.z<.88:
            continue
        var line:=Vector2(b.x-a.x,b.y-a.y)
        var r:=p-Vector2(a.x,a.y)
        var f:=clampf(r.dot(line)/maxf(.0001,line.length_squared()),.0,1.)
        var d:=(r-line*f).length_squared()
        if d<best:
            best=d
            at=a.lerp(b,f)
    var age:=time-at.z
    if age<.0 or age>LIFETIME or best>=225.:
        return h
    var edge:=sqrt(best)-half.y*1.49-age*(1.07+1.65*at.w)
    var energy:=at.w*smoothstep(.0,.24,age)*(1.-smoothstep(2.4,LIFETIME,age))
    var width:=half.y*.81+.84*age
    var breadth:=best/(width*width)
    var wash:=at.w*(1.-smoothstep(2.2,LIFETIME,age))*exp(-.51*age-breadth)
    var pulse:=.051*wash*smoothstep(.0,.14,age)*sin(13.7*age+.94*breadth)
    return h+.132*energy*exp(-.39*age-.49*edge*edge)*cos(edge*3.86)+pulse
