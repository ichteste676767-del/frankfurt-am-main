extends "res://street/leben_einkauf.gd"
## Cabin case. Add to an existing Human, setup once, sync after advance.
## A single surface includes both shells, seam, wheels, rails and tag.
const Hand=preload("res://play/marktleute_hand.gd")
const COLORS:=[Color("296482"),Color("c26039"),Color("49756a"),Color("b8b2a1"),Color("6b394b")]
const RUBBER:=Color("202226")
const METAL:=Color("adbac3")
const GRIP:=.895
const WHEEL:=.032
const AXLE:=.075
static var _models: Dictionary
var _prev:=Vector3.INF
var _yaw:=.0
var _lag:=.0
var _tilt:=.0
var _rate:=.0
var _hand: Hand
var _side:=.0
var grip_error:=.0
var grip_at: Vector3
var _age:=.0

static func _box(m: SurfaceTool,center: Vector3,extent: Vector3,color: Color,slant:=.0) -> void:
    var spin:=Basis(Vector3.BACK,slant)
    var axes:=[spin.x*extent.x*.5,spin.y*extent.y*.5,spin.z*extent.z*.5]
    for i in 3:
        var x: Vector3=axes[(i+1)%3]
        var y: Vector3=axes[(i+2)%3]
        for k in [-1,1]:
            var middle: Vector3=center+axes[i]*k
            _quad(m,middle-x-y*k,middle+x-y*k,middle+x+y*k,middle-x+y*k,color)

static func _rim(m: SurfaceTool,p: Vector3,r: float,d: float,color: Color) -> void:
    var edge:=Vector3.RIGHT*d
    for i in 12:
        var u:=Vector3(.0,cos(i*TAU/12.),sin(i*TAU/12.))*r
        var v:=Vector3(.0,cos((i+1)*TAU/12.),sin((i+1)*TAU/12.))*r
        _quad(m,p+u-edge,p+v-edge,p+v+edge,p+u+edge,color)
        for k in [-1,1]:
            var end: Vector3=p+edge*k
            _quad(m,end,end+u,end+(u+v)*.5,end+v,color.lightened(.05))

static func _shell(m: SurfaceTool,color: Color) -> void:
    var last:=PackedVector3Array()
    for ring in [[-.112,.028],[-.108,.014],[-.096,.004],[-.082,.0],[-.011,.0],
        [-.008,.005],[.008,.005],[.011,.0],[.082,.0],[.096,.004],[.108,.014],[.112,.028]]:
        var z: float=ring[0]
        var section:=PackedVector3Array()
        for corner in 4:
            var x:=1. if corner in [0,3] else -1.
            var y:=1. if corner<2 else -1.
            for k in 5:
                var t:=(corner+k*.25)*PI*.5
                var radius:=.041-float(ring[1])
                section.append(Vector3(.129*x+radius*cos(t),.283+.198*y+radius*sin(t),z))
        for i in section.size():
            if not last.is_empty():
                var tint:=RUBBER if absf(z)<.017 else color
                _quad(m,last[i-1],last[i],section[i],section[i-1],tint)
            if absf(z)>.111:
                var center:=Vector3(.0,.283,z)
                var start:=section[i-1] if z>.0 else section[i]
                var end:=section[i] if z>.0 else section[i-1]
                _quad(m,center,start,start.lerp(end,.5),end,color)
        last=section

static func _case(style: int) -> ArrayMesh:
    if _models.has(style):
        return _models[style]
    var color: Color=COLORS[style]
    var m:=SurfaceTool.new()
    m.begin(Mesh.PRIMITIVE_TRIANGLES)
    _shell(m,color)
    for k in [-1,1]:
        var x:=float(k)
        for sign_z in [-1,1]:
            var axis:=Vector3(x*.134,.0,float(sign_z)*AXLE)
            _rim(m,axis,WHEEL,.016,RUBBER)
            _rim(m,axis,.016,.017,METAL.darkened(.49))
            _box(m,axis+Vector3.UP*.036,Vector3(.037,.038,.045),RUBBER)
            _box(m,Vector3(x*.166,.434,float(sign_z)*.054),Vector3(.013,.079,.047),color.darkened(.11))
        for i in 5:
            var length:=.365-.019*absf(float(i)-2.)
            _box(m,Vector3((i-2)*.054,.274,.112*x),Vector3(.013,length,.008),color.lightened(.039))
        _box(m,Vector3(.082*x,.531,.0),Vector3(.033,.023,.042),RUBBER)
        _box(m,Vector3(.082*x,.709,.0),Vector3(.016,.372,.017),METAL)
        _box(m,Vector3(.082*x,.672,.0),Vector3(.018,.012,.02),RUBBER)
        _box(m,Vector3(x*.171,.387,.0),Vector3(.015,.065,.028),RUBBER)
        _box(m,Vector3(x*.18,.408,.0),Vector3(.005,.014,.017),METAL)
        _box(m,Vector3(.0,.457,x*.118),Vector3(.069,.024,.004),METAL.darkened(.45))
        _box(m,Vector3(.0,.457,x*.121),Vector3(.046,.006,.003),METAL)
    _box(m,Vector3(.0,GRIP,.0),Vector3(.19,.035,.034),RUBBER)
    _box(m,Vector3(.0,GRIP+.018,.0),Vector3(.043,.006,.02),METAL)
    _box(m,Vector3(-.052,.538,-.032),Vector3(.069,.018,.112),Color("e8ad4c"))
    var tag:=Vector3(-.061,.487,-.122)
    _box(m,tag,Vector3(.047,.105,.004),Color("f7efd9"),-.119)
    for i in 6:
        _box(m,tag+Vector3(-.003,-.036+i*.005,-.003),Vector3(.034,.0016,.002),RUBBER,-.119)
    _box(m,tag+Vector3(.003,.018,-.003),Vector3(.042,.014,.002),Color("d15838"),-.119)
    var mat:=StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo=true
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    mat.roughness=.49
    m.set_material(mat)
    var result:=m.commit()
    _models[style]=result
    return result

func setup(key: int) -> void:
    mesh=_case(posmod(key,COLORS.size()))
    visibility_range_end=44.
    visibility_range_end_margin=5.
    visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
    _side=.361+.017*cos(key*2.13)

# Follow the curve of the pavement with a delayed caster angle. Tilt the
# whole case onto one axle at speed and settle back on all four wheels
# before the next departure. The shell's height is independent of arm sway.
func _roll(h: Human,dt: float) -> void:
    var turn:=h.global_rotation.y
    var where:=h.global_position
    var travel:=where-_prev
    if not _prev.is_finite() or travel.length_squared()>4. or dt<=.0:
        _tilt=.0
        _rate=.0
        _lag=.0
    else:
        var demand:=.385*smoothstep(.04,1.52,travel.length()/dt)
        var step:=minf(dt,.071)
        _rate+=((demand-_tilt)*83.-_rate*14.1)*step
        _tilt=clampf(_tilt+_rate*step,.0,.411)
        _lag=clampf((_lag+angle_difference(turn,_yaw))*exp(-step*6.7),-.29,.29)
    _yaw=turn
    _prev=where
    var size:=clampf(h.height*.59,.892,1.084)
    var axes:=Basis(Vector3.UP,_lag)*Basis(Vector3.RIGHT,_tilt)
    var extended:=_tilt/.385
    var x:=_side+.032*extended
    var y:=WHEEL+AXLE*sin(_tilt)
    var z:=-.045-.201*extended
    # Keep the handle on the hand side of a turn as the wheels swing out.
    var offset:=axes.y*GRIP*size
    position=Vector3(x-offset.x,y,z-offset.z)
    basis=axes.scaled_local(Vector3(1.,size,1.))
    grip_at=position+offset

func sync(a: Human,dt: float) -> void:
    _age+=dt
    if a._quality>2 or a._pose_clock>.0:
        return
    _roll(a,_age)
    _age=.0
    if not visible or a.lock_pose or a.clip in ["knockdown","getup","stumble"]:
        return
    # Keep the original pose for HOLD and future crossfades. The arm is
    # patched on the current palette only, just like service at the bar.
    var first: int=a.slots.LeftShoulder
    var last: int=a.slots.LeftFinger42
    var old:=a.matrices.slice(first,last+1)
    var wrist: int=a.slots.LeftHand
    a.matrices[wrist].basis=a.matrices[wrist].basis.orthonormalized()
    if not _hand:
        _hand=Hand.new(a,false)
        _hand.base=_hand.base.orthonormalized()
    var target:=grip_at+Vector3(.0,.006,.021)
    _hand.reach(a,target,Vector3(.0,-1.,-.12),Vector3(.0,.1,-1.),1.,1.02)
    grip_error=_hand.error
    for j in range(first,last+1):
        RenderingServer.skeleton_bone_set_transform(a.skeleton,j,a.matrices[j]*a.model.inverse[j])
        a.matrices[j]=old[j-first]
