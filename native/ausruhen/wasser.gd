extends RefCounted
## Operate the actual mixer from the narrow service side, then cup the
## stream and bring both palms to the cheeks. Nothing is unequipped.
const Palm=preload("res://play/marktleute_hand.gd")
const Actor=preload("res://humans/swimmer.gd")
const Flat=preload("res://wohnung/wohnung.gd")
const LEVER:=Vector3(-5.637,.912,-2.375)
const JET:=Vector3(-5.76,.704,-2.16)
var touch:=.0
var cup:=.0
var splash:=.0
var _dir:=[Vector3.ZERO,Vector3.ZERO]
var _frame:=[Basis.IDENTITY,Basis.IDENTITY]
var _time:=.0

func reset() -> void:
    touch=.0
    cup=.0
    splash=.0
    _time=.0

func apply(h:Actor,rig) -> void:
    if rig.bath<.001: return
    var dt:=clampf(h.clock-_time,.0,.1)
    _time=h.clock
    var a:float=rig.tap
    var w:float=rig.wash
    touch=smoothstep(.0,.449,a)*(1.-smoothstep(.644,1.,a))
    var bend:=smoothstep(.0,.219,w)*(1.-smoothstep(.397,.684,w))
    cup=smoothstep(.0,.25,w)*(1.-smoothstep(.887,1.,w))
    # Lead the release with the elbows. Passing directly from the cheeks
    # to hanging arms would fold the wrists back through the shoulders.
    var release:=smoothstep(.734,.917,w)
    var carry:=smoothstep(.393,.634,w)*(1.-release)
    splash=smoothstep(.545,.647,w)*(1.-smoothstep(.751,.865,w))
    rig.wash_face=splash
    var pose:=h.matrices
    var base:=pose[0].origin
    var amount:float=maxf(touch,cup)
    var tilt:float=.121*rig.bath+touch*.378+bend*.877+(cup-bend)*.265
    var drop:float=(.118 if rig.jessi else .162)*bend+.061*touch+.05*splash
    var lower:=Vector3(.0,-drop,-.036*bend)
    var lean:=Basis.from_euler(Vector3(tilt,-.046*cup,.026*sin(h.clock*1.72)))
    for i in pose.size():
        if i>=h.slots.LeftUpLeg and i<=h.slots.RightToeBase: continue
        pose[i]=Transform3D(lean*pose[i].basis,lean*(pose[i].origin-base)+base+lower)
    for side in 2:
        var j:int=h.slots.LeftUpLeg if side==0 else h.slots.RightUpLeg
        var root:=pose[j].origin
        var foot:=pose[j+2].origin
        var shift:=base+lower+lean*(root-base)-root
        for k in range(j,j+4): pose[k].origin+=shift
        var s:=1. if side==0 else -1.
        foot.y=rig.ankle[side]
        rig._leg(h,side,foot,Vector3(s*.32,.0,1.),Basis.IDENTITY,maxf(amount,rig.bath))
    rig._look(h,Vector3(.624+.188*bend+.076*splash,-.093+.29*touch,.0),rig.bath)
    var face:Vector3=pose[5]*h.model.eye_center
    var cheek:Basis=(pose[5].basis*h.model.inverse[5].basis).orthonormalized()
    var lever:=h.to_local(Flat.ORIGIN+LEVER+Vector3(.006,.025-.027*smoothstep(.432,.613,a),-.018))
    var jet:=h.to_local(Flat.ORIGIN+JET)
    for side in 2:
        var s:=1. if side==0 else -1.
        var hand:Palm=rig.hands[side]
        if touch>.0:
            if side==1:
                hand.reach(h,lever,Vector3(.381,-.246,1.),Vector3.UP*-.91,touch,.267)
            else:
                hand.reach(h,Vector3(.218,.775,.13),Vector3(-.263,-1.,.51),Vector3.LEFT,touch*.76,.055)
        if cup<.001:
            _dir[side]=Vector3.ZERO
            continue
        var collect:=jet+Vector3(.035*s,.009*sin(w*43.+s),-.006)
        var lift:=face+cheek*Vector3(.067*s,-.056-.034*smoothstep(.696,.829,w),.057)
        var target:=collect.lerp(lift,carry)
        target.z+=.094*sin(carry*PI)
        target=target.lerp(Vector3(.223*s,.918,.352),release)
        var along:=Vector3(-.274*s,.043,1.).lerp(cheek*Vector3(-.183*s,1.,.023),carry)
        var palm:=Vector3(-s*.623,1.,-.438).lerp(cheek*Vector3(-.69*s,.0,-1.),carry)
        hand.reach(h,target,along,palm,cup,.184)
        # When raising a palm, the forearm can become nearly opposite its
        # standing axis. Parallel transport its roll through this singularity.
        var j:int=hand.chain[1]
        var axis:=pose[j].origin.direction_to(pose[j+1].origin)
        if not _dir[side].is_zero_approx():
            var previous:Basis=Basis(Quaternion(_dir[side],axis))*_frame[side]
            var mix:=exp(-dt*11.4)*smoothstep(.05,.69,cup)
            pose[j].basis=pose[j].basis.slerp(previous,mix).orthonormalized()
        _dir[side]=axis
        _frame[side]=pose[j].basis
