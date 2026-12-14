extends MeshInstance3D
## Eight tensioned fabric panels, ribs, edge tape, steel shaft and hand grip.
## The handle is parented to the actor but placed from the *posed* knuckles.
const COLORS:=[Color("242e3a"),Color("343645"),Color("643138"),Color("235759"),
    Color("4a535f"),Color("d89d4b"),Color("8b3443"),Color("283d6a"),Color("303636")]
const STRUT:=Color("49494a")
static var variants: Dictionary
var sway:=.0
var attitude:=Vector2.ZERO
var _speed:=Vector3.ZERO
var _time:=.0
var radius:=1.
var _cycle:=-1
var _drop:=Vector4(.0,.0,.0,-10.)
var release_speed:=Vector3.ZERO

# Pose-dependent interception disc. Include the current tilt, the scaled
# reach of the grip and the partial span while a passenger is closing it.
func cover() -> Vector4:
    var top:=global_transform*Vector3(0.,.841,.0)
    return Vector4(top.x,top.y,top.z,.512*global_basis.x.length())

# The lowest points are at the eight rib tips. Store the release in world
# space once, so a turning pedestrian can't drag a falling drop around.
func runoff(clock: float,rain: float) -> Vector4:
    var beat:=floori(clock*(1.29+.207*sin(sway))+sway)
    if beat!=_cycle:
        if _cycle>=0 and beat==_cycle+1 and fposmod(beat*.754877+sway,1.)<rain and global_basis.x.length()>.81:
            var rib:=floorf(fposmod(sway*.473+beat*3.085,8.))
            var tip:=global_transform*_fabric(rib,1.012)
            var direction:=(tip-global_transform*Vector3.UP*.586).normalized()
            release_speed=_speed.limit_length(2.7)*.81+direction*.29+Vector3.DOWN*.44
            _drop=Vector4(tip.x,tip.y,tip.z,clock)
        _cycle=beat
    return _drop

static func _face(tool: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,cloth:=false) -> void:
    var paint:=color.srgb_to_linear()
    paint.a=1. if cloth else .0
    tool.set_color(paint)
    tool.set_normal((b-a).cross(c-a).normalized())
    for p: Vector3 in [a,c,b,a,d,c]:
        tool.add_vertex(p)

static func _tube(t: SurfaceTool,a: Vector3,b: Vector3,r: float,c: Color,n:=5) -> void:
    var axis:=(b-a).normalized()
    var right:=axis.cross(Vector3.RIGHT if absf(axis.x)<.7 else Vector3.BACK).normalized()*r
    var u:=right
    for i in range(1,n+1):
        var v:=right.rotated(axis,TAU*i/n)
        _face(t,a+u,a+v,b+v,b+u,c)
        u=v

static func _fabric(k: float,r: float) -> Vector3:
    var v:=sin(PI*fposmod(k,1.))
    var a:=k*TAU/8.
    var radial:=r*(.537-.034*v*r)
    var y:=.842-.20*r*r-.054*r+.034*r*r*v-.014*r*v
    return Vector3(cos(a)*radial,y,sin(a)*radial)

static func _mesh(i: int) -> ArrayMesh:
    if variants.has(i):
        return variants[i]
    var tint: Color=COLORS[i]
    var rim:=tint.lightened(.26 if i==3 or i==6 else .087)
    var t:=SurfaceTool.new()
    t.begin(Mesh.PRIMITIVE_TRIANGLES)
    for k in 8:
        for j in 4:
            var u:=k+j*.25
            var v:=u+.25
            var dy:=Vector3.DOWN*.007
            for b in 4:
                var s:=.017+.983*b*.25
                var q:=s+.983*.25
                var cloth:=tint.lightened((.012 if k%2 else .0)+(.013 if j==1 else 0.))
                _face(t,_fabric(u,s),_fabric(v,s),_fabric(v,q),_fabric(u,q),cloth,true)
            _face(t,_fabric(u,1.),_fabric(v,1.),_fabric(v,1.)+dy,_fabric(u,1.)+dy,rim)
            var lo:=_fabric(k,.25*j)+dy
            var hi:=_fabric(k,.25*(j+1))+dy
            _tube(t,lo,hi,.0021,STRUT,3)
        _tube(t,Vector3.UP*.586,_fabric(k,.48)-Vector3.UP*.008,.0029,STRUT,3)
        _tube(t,_fabric(k,.999),_fabric(k,1.018),.005,STRUT,4)
    _tube(t,Vector3.DOWN*.12,Vector3.UP*.867,.0061,Color("888985"),8)
    _tube(t,Vector3.DOWN*.102,Vector3.UP*.081,.016,Color("332e2a"),7)
    _tube(t,Vector3.UP*.555,Vector3.UP*.617,.013,STRUT)
    _tube(t,Vector3.UP*.828,Vector3.UP*.883,.013,STRUT)
    var result:=t.commit()
    var finish:=ShaderMaterial.new()
    finish.shader=preload("res://fx/regen_schirm.gdshader")
    result.surface_set_material(0,finish)
    variants[i]=result
    return result

func setup(key: int) -> void:
    mesh=_mesh(posmod(key*7+1,COLORS.size()))
    sway=fposmod(key*5.176902,TAU)
    radius=.93+.113*fposmod(key*.618034,1.)
    layers=1<<15
    visibility_range_end=63.
    visibility_range_end_margin=4.
    visible=false

func sync(actor,dt: float,v: Vector3) -> void:
    var w: float=actor.carrying
    visible=w>.67
    if not visible:
        _cycle=-1
        _drop.w=-10.
        return
    _time+=dt
    set_instance_shader_parameter("shower",Vector2(_time+sway,minf(1.,actor.wetness*3.47)))
    var grip: Vector3=actor.joint_local("RightFinger2").origin.lerp(actor.joint_local("RightFinger21").origin,.32)
    var local:=global_basis.orthonormalized().transposed()*(_speed-v)
    _speed=_speed.lerp(v,1.-exp(-dt*5.6))
    var lean:=Vector2(.031*sin(_time*1.7+sway)-.073,.022*cos(_time*1.35+sway)+.048)
    lean+=Vector2(local.z,-local.x).limit_length(1.)*.053
    attitude=attitude.lerp(lean,1.-exp(-dt*5.1))
    var extension:=smoothstep(.665,.998,w)
    var width:=radius*lerpf(.061,1.,extension)
    var reach:=clampf((actor.height+.12-grip.y)/.589,.972,1.18)
    var scale_local:=Vector3(width,reach,width)
    var orientation:=Basis.from_euler(Vector3(attitude.x,sway,attitude.y))
    transform=Transform3D(orientation.scaled_local(scale_local),grip)
