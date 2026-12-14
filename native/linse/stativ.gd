extends RefCounted

## Remote shutter. Sample the player's own motion bank separately from the
## live controller. Parent-relative blending keeps wrists, sleeves and shoes
## attached through a switch, even half-way through the next gesture.
const Actor=preload("res://humans/human.gd")
const NAMES:=["Titelbild","Lässig","Gude!","Jubel","Tanz","Zugabe"]
const CLIPS:=["hands_hips","arms_crossed","wave","cheer","dance","dance2"]
const PHASE:=[.48,.5,.5,.51,.19,.28]
const RATE:=[.71,.78,.85,.82,1.,1.]
var _index:=-1
var _time:=.0
var _blend:=.0
var _source: Array[Transform3D]=[]
var _sample: Array[Quaternion]=[]
var _turn:=.0

func _bone(sample: Vector4) -> Quaternion:
    return Quaternion(sample.x,sample.y,sample.z,sample.w).normalized()

func play(hero: Actor,dt: float,heading: float,index: int,snap: bool) -> void:
    var bones:=hero.matrices
    var parents:=hero._arm_parent
    var clip: Dictionary=hero.model.clips[CLIPS[index]]
    if snap or _index!=index:
        _time=.0
        _blend=1. if snap or _index<0 else .0
        _index=index
        _source.assign(bones)
        _sample.resize(bones.size())
        for j in range(bones.size()-1,0,-1):
            if parents[j]>=0:
                _source[j].basis=(bones[parents[j]].basis.transposed()*bones[j].basis).orthonormalized()
    _time+=dt*RATE[index]
    _blend=minf(1.,_blend+dt/.39)
    var mix:=smoothstep(.0,1.,_blend)
    var angle: float=[.495,-.35,.147,.0,.046,-.036][index]
    _turn=angle if snap else lerpf(_turn,angle,1.-exp(-dt*9.))
    hero.rotation.y=heading+_turn
    var phase:=fposmod(PHASE[index]+_time/clip.duration,1.)
    # For single greetings and cheers stay around the central gesture.
    if not clip.loop: phase=PHASE[index]+.24*sin(_time*2.39)
    var frames: int=clip.count
    var at: float=phase*(frames if clip.loop else frames-1)
    var a:=floori(at)
    var b:=((a+1)%frames if clip.loop else mini(frames-1,a+1))*bones.size()
    var weight:=at-a
    a*=bones.size()
    var q: PackedVector4Array=clip.q
    var p: PackedVector3Array=clip.p
    for j in bones.size():
        var rotation:=_bone(q[a+j]).slerp(_bone(q[b+j]),weight)
        _sample[j]=rotation
        var parent:=parents[j]
        if parent<0:
            var goal:=Transform3D(Basis(rotation),p[a+j].lerp(p[b+j],weight))
            bones[j]=_source[j].interpolate_with(goal,mix)
        else:
            var local:=(_sample[parent].inverse()*rotation).normalized()
            var prior:=_source[j].basis.get_rotation_quaternion()
            var relative:=prior.slerp(local,mix) if _blend<1. else local
            bones[j]=bones[parent]*Transform3D(Basis(relative),hero._arm_offset[j])
    # Ground only the low shoe. No edits to gameplay IK, stance or velocities.
    if hero.hold:
        var sole:=minf(hero.hold.sole_y(bones,0),hero.hold.sole_y(bones,1))
        if absf(sole)<.16:
            for j in bones.size(): bones[j].origin.y-=sole

func look(hero: Actor,lens: Vector3) -> void:
    var bones:=hero.matrices
    var eye:=bones[5]*hero.model.eye_center
    var to:=eye.direction_to(hero.to_local(lens))
    var frame: Basis=(bones[5].basis*hero.model.inverse[5].basis).orthonormalized()
    var angle:=frame.z.angle_to(to)
    if angle>1.68 or angle<.001: return
    var scale: float=.82*(1.-smoothstep(.65,1.68,angle))
    var swivel:=Basis.IDENTITY.slerp(Basis(Quaternion(frame.z,to)),scale)
    var neck:=Basis.IDENTITY.slerp(swivel,.43)
    bones[4].basis=neck*bones[4].basis
    bones[5].origin=bones[4].origin+neck*(bones[5].origin-bones[4].origin)
    bones[5].basis=swivel*bones[5].basis
