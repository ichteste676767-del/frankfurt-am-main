extends MultiMeshInstance3D
## Short-lived highlights bounced off the jet, then released from the
## travelling palms. Gravity and the actual water surface end each flight.
const Flat=preload("res://wohnung/wohnung.gd")
const Mixer=preload("res://ausruhen/wasser.gd")
const CAP:=52
const WATER:=.518
var _point:=PackedVector3Array()
var _speed:=PackedVector3Array()
var _age:=PackedFloat32Array()
var _radius:=PackedFloat32Array()
var _cursor:=0
var _acc:=.0
var _seed:=RandomNumberGenerator.new()

func setup() -> void:
    name="Spritzwasser"
    global_position=Flat.ORIGIN
    _seed.seed=35461
    var pod:=SphereMesh.new()
    pod.radius=1.
    pod.height=2.
    pod.rings=3
    pod.radial_segments=7
    var bead:=StandardMaterial3D.new()
    bead.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    bead.vertex_color_use_as_albedo=true
    bead.albedo_color=Color(.62,.843,.879,.76)
    bead.roughness=.094
    bead.metallic=.23
    bead.emission_enabled=true
    bead.emission=Color(.428,.598,.658)
    bead.emission_energy_multiplier=.58
    pod.material=bead
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_colors=true
    multimesh.instance_count=CAP
    multimesh.visible_instance_count=0
    multimesh.mesh=pod
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    _point.resize(CAP)
    _speed.resize(CAP)
    _age.resize(CAP)
    _radius.resize(CAP)
    reset()

func reset() -> void:
    _age.fill(-1.)
    _acc=.0
    multimesh.visible_instance_count=0
    hide()

func _emit(anchor:Vector3,velocity:Vector3,size:float) -> void:
    var i:=_cursor
    _cursor=(_cursor+1)%CAP
    _point[i]=anchor
    _speed[i]=velocity
    _radius[i]=size
    _age[i]=.0

func tick(h,actor,running:bool,dt:float) -> void:
    var w:float=actor.wash
    if running:
        var hand:=smoothstep(.187,.252,w)*(1.-smoothstep(.394,.441,w))
        var carry:=smoothstep(.406,.511,w)*(1.-smoothstep(.699,.823,w))
        _acc+=dt*(22.+47.*hand+30.*carry)
        for i in mini(9,floori(_acc)):
            var at:=Mixer.JET
            at.y=lerpf(WATER+.004,Mixer.JET.y,hand)
            var across:=_seed.randf_range(.123,.613)
            var drop:=Vector3(across,_seed.randf_range(.198,.827),.0).rotated(Vector3.UP,_seed.randf_range(.0,TAU))
            if carry>_seed.randf():
                var palm:Variant=actor.pose.hands[_cursor%2]
                at=h.global_transform*palm.palm-Flat.ORIGIN
                at.y-=.03
                drop=drop*.428+Vector3(.0,-.338,.0)
            _emit(at,drop,_seed.randf_range(.0015,.0044))
        _acc=fposmod(_acc,1.)
    var total:=0
    for i in CAP:
        if _age[i]<.0: continue
        _age[i]+=dt
        _point[i]+=_speed[i]*dt+Vector3.DOWN*4.905*dt*dt
        _speed[i].y-=9.81*dt
        var p:=_point[i]
        if p.y<WATER or _age[i]>.47 or (p.z< -2.296 and p.y<.665):
            _age[i]=-1.
            continue
        var k:=_radius[i]
        var axis:=_speed[i].normalized()
        var drop:=Basis(Quaternion(Vector3.UP,axis)).scaled_local(Vector3(k,k*(1.+_speed[i].length()*.77),k))
        multimesh.set_instance_transform(total,Transform3D(drop,p))
        var alpha:=1.-smoothstep(.296,.467,_age[i])
        multimesh.set_instance_color(total,Color(1.,1.,1.,alpha))
        total+=1
    multimesh.visible_instance_count=total
    visible=total>0
