extends RefCounted
## Phrasierung für die vier Soli in der Loge. Die vorhandenen Gesten geben
## die Einsätze vor. Viertelschlag, Beugung, Drehung und Seitenneigung in Grad.
const SCORE:=[
    # Samira führt die hohe Armkurve über die Schulter bis zum ausgestreckten Arm.
    [Vector4(0,0,0,0),Vector4(3,-5,9,-4),Vector4(6.1,-8,-13,8),
     Vector4(8.8,5,-11,6),Vector4(10.9,17,8,-9),Vector4(12.4,14,14,-4),
     Vector4(14.9,-6,-9,7),Vector4(18,3,-15,2),Vector4(22.8,0,0,0),
     Vector4(37.4,0,0,0),Vector4(41.1,10,12,-7),Vector4(43.6,-7,-13,7),
     Vector4(45.8,-4,-14,9),Vector4(49.5,15,-9,5),Vector4(52.4,9,13,-8),
     Vector4(55,-6,5,-4),Vector4(59,5,-8,3),Vector4(63,0,0,0)],
    # Amara setzt den offenen Fächer mit zwei versetzten Schulterakzenten fort.
    [Vector4(0,0,0,0),Vector4(2.5,9,12,-6),Vector4(5,-4,-16,9),
     Vector4(8.7,-6,8,-4),Vector4(10.8,11,-14,8),Vector4(12.4,14,-4,3),
     Vector4(13.8,6,9,-7),Vector4(15,13,16,-6),Vector4(17.6,-5,-11,6),
     Vector4(19.8,7,-7,3),Vector4(22.8,0,0,0),Vector4(37.4,0,0,0),
     Vector4(39.2,-4,-14,8),Vector4(41.2,5,8,2),Vector4(43.5,17,-12,-6),
     Vector4(45.7,-5,14,8),Vector4(47.6,9,11,-5),Vector4(49.5,8,-10,4),
     Vector4(52.4,-6,-15,7),Vector4(57.5,5,7,-3),Vector4(63,0,0,0)],
    # Jade hält die Silhouette unter dem erhobenen Arm und löst sie spät auf.
    [Vector4(0,0,0,0),Vector4(4.4,8,-16,8),Vector4(6.1,8,-16,8),
     Vector4(9,-7,13,-5),Vector4(12.4,4,17,-10),Vector4(14.6,13,17,-8),
     Vector4(17,9,-14,6),Vector4(19.8,-5,-10,7),Vector4(22.8,0,0,0),
     Vector4(37.4,0,0,0),Vector4(39.4,14,-8,5),Vector4(41.2,4,9,1),
     Vector4(43.5,-7,-11,-4),Vector4(45.7,-7,-11,-4),Vector4(47.6,9,6,-6),
     Vector4(50,14,14,-8),Vector4(53,8,-10,5),Vector4(56,-4,-4,2),
     Vector4(60.2,4,9,-5),Vector4(63,0,0,0)],
    # Nadia zieht den Bogen vom Schlüsselbein zur angebotenen Hand langsam aus.
    [Vector4(0,0,0,0),Vector4(2.5,6,-9,3),Vector4(5.5,-5,12,-7),
     Vector4(8.8,-6,9,-6),Vector4(12.4,16,10,6),Vector4(14.8,17,-7,7),
     Vector4(17.6,3,-16,1),Vector4(19.8,-6,-7,-6),Vector4(22.8,0,0,0),
     Vector4(37.4,0,0,0),Vector4(39.4,6,-13,6),Vector4(43.6,-6,12,-7),
     Vector4(47.4,2,15,-4),Vector4(50.6,16,7,5),Vector4(52.3,18,-6,7),
     Vector4(55.2,-5,-12,6),Vector4(59.5,4,6,-3),Vector4(63,0,0,0)]
]
const GLANCES:=[Vector2(10.9,49.5),Vector2(12.4,43.5),Vector2(14.6,50.),Vector2(13.8,51.7)]
const SEAT:=Vector3(.0,1.224,2.252)

static func _cue(score: Array,t: float) -> Vector3:
    if t<=.0:
        return Vector3.ZERO
    var last: Vector4=score[0]
    for next: Vector4 in score:
        if t<next.x:
            var angles:=last.lerp(next,smoothstep(last.x,next.x,t))
            return Vector3(angles.y,angles.z,angles.w)*(PI/180.)
        last=next
    return Vector3.ZERO

static func _quat(q: Vector4) -> Quaternion:
    return Quaternion(q.x,q.y,q.z,q.w)

static func _turn(q: Quaternion,v: Vector4) -> Vector4:
    var r:=(q*_quat(v)).normalized()
    return Vector4(r.x,r.y,r.z,r.w)

# Die ganze Armkette nur um die Schulter drehen, wenn die zusätzliche Beuge
# eine Hand zum Oberschenkel führt. Unterarm, Finger und Handwurzel bleiben
# zueinander in der aufgenommenen Ausrichtung.
static func _clear(p: PackedVector3Array,a: int,leg: int,delta: Quaternion,offset: Vector3) -> Quaternion:
    var shoulder:=delta*p[a]+offset
    var correction:=Quaternion.IDENTITY
    for pass_ in 3:
        var clear:=true
        for i in 2:
            var tip:=a+(2 if i==0 else 11)
            var target:=shoulder+correction*(delta*(p[tip]-p[a]))
            var base:=Geometry3D.get_closest_point_to_segment(target,p[leg],p[leg+1])
            var need:=(.137 if i==0 else .128)-target.distance_to(base)
            if need>.0:
                var ray:=target-shoulder
                var out:=base.direction_to(target)*need*smoothstep(.0,.009,need)
                correction=Quaternion(ray.normalized(),(ray+out).normalized())*correction
                clear=false
        if clear:
            break
    return correction

static func arrange(dancer,index: int) -> void:
    var score: Array=SCORE[index]
    var beats: Vector2=GLANCES[index]
    var j: Dictionary=dancer.joints
    var p: PackedVector3Array=dancer.positions
    var q: PackedVector4Array=dancer.rotations
    var chest_bind: Quaternion=dancer.inverse[j.Spine].basis.get_rotation_quaternion()
    var head_bind: Quaternion=dancer.inverse[j.Head].basis.get_rotation_quaternion()
    for frame in dancer.frames:
        var t: float=64.*frame/dancer.frames
        # Die abgestützte Passage und die Schleifennaht bleiben unverändert.
        if t<.24 or t>63.6 or (t>=23.3 and t<=37.):
            continue
        var n: int=frame*dancer.count
        var low: int=n+j.Spine02
        var chest: int=n+j.Spine
        var neck: int=n+j.neck
        var head: int=n+j.Head
        var body:=(_quat(q[chest])*chest_bind).normalized()
        var face:=(_quat(q[head])*head_bind).normalized()
        var inverse:=body.inverse()
        # Der untere Rücken beginnt. Brustkorb und Kinn folgen nacheinander.
        var base:=body*Quaternion.from_euler(_cue(score,t)*.43)*inverse
        var roll:=base*body*Quaternion.from_euler(_cue(score,t-.25)*.57)*inverse
        var follow:=_cue(score,t-.53)*Vector3(.24,.21,.56)
        var chin:=body*Quaternion.from_euler(follow)*inverse
        var pivot:=p[low]+base*(p[chest]-p[low])
        var offset:=pivot-roll*p[chest]
        var neck_pos:=roll*p[neck]+offset
        var look:=1.-smoothstep(.26,1.65,minf(absf(t-beats.x),absf(t-beats.y)))
        if look>.0:
            var front:=chin*face*Vector3.BACK
            var aim: Vector3=(roll*p[head]+offset).direction_to(SEAT)
            var focus:=smoothstep(.5,.91,front.dot(aim))*look
            chin=Quaternion.IDENTITY.slerp(Quaternion(front.normalized(),aim),.64*focus)*chin
        # Bei einer tiefen Verbeugung folgt das Kinn dem Brustkorb früher.
        var twist:=(roll*body).angle_to(chin*face)
        chin=chin.slerp(roll,smoothstep(.9,1.22,twist))
        var nod:=roll.slerp(chin,.58)
        p[head]=neck_pos+nod*(p[head]-p[neck])
        p[neck]=neck_pos
        q[neck]=_turn(nod,q[neck])
        q[head]=_turn(chin,q[head])
        for bone in range(low,chest):
            p[bone]=p[low]+base*(p[bone]-p[low])
            q[bone]=_turn(base,q[bone])
        p[chest]=pivot
        q[chest]=_turn(roll,q[chest])
        for side in 2:
            var arm: int=n+(j.LeftArm if side==0 else j.RightArm)
            var leg: int=n+(j.LeftUpLeg if side==0 else j.RightUpLeg)
            var last: int=n+(j.LeftFinger42 if side==0 else j.RightFinger42)
            var bust: int=n+(j.BustL if side==0 else j.BustR)
            var turn:=_clear(p,arm,leg,roll,offset)*roll
            var shift:=roll*p[arm]+offset-turn*p[arm]
            for joint in range(arm,last+1):
                p[joint]=turn*p[joint]+shift
                q[joint]=_turn(turn,q[joint])
            for joint in [arm-1,bust]:
                p[joint]=roll*p[joint]+offset
                q[joint]=_turn(roll,q[joint])
    dancer.positions=p
    dancer.rotations=q
