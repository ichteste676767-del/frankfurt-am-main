extends MultiMeshInstance3D
# One broad shadow and up to two shoe contacts in the same instanced pass.
# Keep the lighter joint approximation for distant and non-HOLD skeletons.
const Sole=preload("res://humans/sohlenlicht.gd")
const CAPACITY:=336
const VISIBILITY_LAYER:=1<<17
var count:=0
var eye:=Vector3.ZERO
var sight:=Vector3.FORWARD

func _ready() -> void:
    var geometry:=PlaneMesh.new()
    geometry.size=Vector2(1.,1.)
    var ink:=ShaderMaterial.new()
    ink.shader=preload("res://fx/kontakt.gdshader")
    ink.render_priority=-7
    geometry.material=ink
    multimesh=MultiMesh.new()
    multimesh.mesh=geometry
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.instance_count=CAPACITY
    multimesh.visible_instance_count=0
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode=GeometryInstance3D.GI_MODE_DISABLED
    ignore_occlusion_culling=true
    layers=VISIBILITY_LAYER

func _stamp(p: Vector3,yaw: float,w: float,deep: float,strength: float,body: float) -> void:
    if strength<.005 or count>=CAPACITY:
        return
    var m:=Basis(Vector3.UP,yaw).scaled_local(Vector3(w,1.,deep))
    multimesh.set_instance_transform(count,Transform3D(m,p))
    multimesh.set_instance_custom_data(count,Color(strength,body,.0,1.))
    count+=1

func actor(human,base: Vector3,down:=false,elevation:=.0) -> void:
    var offset:=base-eye
    var sq:=offset.length_squared()
    if not human.visible or sq>40.*40. or sq>16. and sight.dot(offset)<.26*sqrt(sq):
        return
    var axis=human.global_transform.basis.z
    var heading:=atan2(axis.x,axis.z)
    var d:=sqrt(sq)
    var y:=base.y+.007+.00026*d
    var scale: float=human.height/1.76
    var attenuation: float=1.-smoothstep(26.,40.,d)
    if down:
        var hip: Vector3=human.joint("Hips")
        var head: Vector3=human.joint("Head")
        var ankle_centre: Vector3=(human.joint("LeftFoot")+human.joint("RightFoot"))*.5
        var span:=head-ankle_centre
        if span.x*span.x+span.z*span.z>.06:
            heading=atan2(span.x,span.z)
        var low:=1.-smoothstep(.19,1.04,hip.y-y)
        var loc:=hip.lerp(head,.29)
        _stamp(Vector3(loc.x,y,loc.z),heading,1.46*scale,(1.6+1.48*low)*scale,(.22+.24*low)*attenuation,1.)
        for part: Vector3 in [head,hip,ankle_centre]:
            var amount:=(1.-smoothstep(.09,.5,part.y-y))*attenuation
            _stamp(Vector3(part.x,y,part.z),heading,.69*scale,.85*scale,.47*amount,.0)
        return
    var left: Vector3=human.joint("LeftFoot")
    var right: Vector3=human.joint("RightFoot")
    var centre:=base*.4+(left+right)*.3
    var dist: float=clampf(minf(left.y,right.y)-base.y-.112+elevation,0.,1.4)
    var contact:=maxf(.0,1.-dist*.75)
    var detailed: bool=d<Sole.RANGE and human is Sole.Human and human.hold!=null
    # Reserve some contrast for the loaded sole. Type 2 also clips the
    # diffuse body shadow to the visible floor at steps and drop-offs.
    var shade:=lerpf(.36,.48,smoothstep(8.,Sole.RANGE,d)) if detailed else .48
    _stamp(Vector3(centre.x,y,centre.z),heading,1.77*scale,1.72*scale,shade*contact*attenuation,2. if detailed else 1.)
    if detailed:
        count=Sole.stamp(multimesh,count,human,base.y)
        return
    if sq>27.*27.:
        return
    for side in 2:
        var ankle:=left if side==0 else right
        var mid: Vector3=human.joint("LeftToeBase" if side==0 else "RightToeBase")
        var diff:=mid-ankle
        var anchor:=ankle+diff*.43
        var gap:=maxf(0.,minf(ankle.y-.091,mid.y-.043)-base.y+elevation)
        var cone:=minf(gap,.32)
        var a:=atan2(diff.x,diff.z)
        var alpha:=.807*(1.-smoothstep(.0,.315,cone))*attenuation
        var span:=1.+.47*smoothstep(10.,27.,d)
        _stamp(Vector3(anchor.x,y+.001,anchor.z),a,(.318+cone*2.)*span*scale,(.58+cone)*scale,alpha,.0)

func update(camera,player,crowd,extra:=[]) -> void:
    count=0
    eye=camera.global_position
    sight=-camera.global_transform.basis.z
    if player.state=="foot":
        var at: Vector3=player.global_position
        if at.y<1.6 and at.y> -0.02 and not player.is_on_floor():
            var ground:=Vector3(at.x,.0,at.z)
            actor(player.avatar,ground)
        else:
            actor(player.avatar,at)
    if crowd:
        for p in crowd.people:
            actor(p.avatar,p.global_position,p.down)
    for h in extra:
        actor(h,h.global_position)
    multimesh.visible_instance_count=count
