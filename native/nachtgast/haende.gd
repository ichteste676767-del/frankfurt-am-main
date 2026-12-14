extends Node3D
## One two-bone solve on the original scans. Return the unmodified samples
## to locomotion; only the live skinning palette receives the gesture.
const Human=preload("res://humans/human.gd")
const Palm=preload("res://play/schmaus_hand.gd")
const Tumbler=preload("res://nachtgast/geripptes.gd")
const CLINK:=1.03
const LENGTH:=3.46
var actors:Array[Human]=[]
var cups:Array[Tumbler]=[]
var right:Array[Palm]=[]
var left:Array[Palm]=[]
var holding:=false
var serving:=false
var sip:=.0
var squeezed:=.0
var _grip:=.0
var _reach:=.0
var _tap:=[.0,.0]
var _touch:=[.0,.0]
var contacts:=[Vector3.ZERO,Vector3.ZERO]
var max_error:=.0
var mouth_error:=.0

func setup(guest:Human,host:Human) -> void:
    for body in [guest,host]:
        actors.append(body)
        right.append(Palm.new(body,true))
        left.append(Palm.new(body,false))
        var glass:=Tumbler.new()
        add_child(glass)
        cups.append(glass)

func pour(my_drink:String,round_number:int) -> void:
    cups[0].fill("tonic" if round_number==1 else "apfel")
    cups[1].fill(my_drink)
    serving=true
    sip=.0
    holding=false

func stop() -> void:
    holding=false
    serving=false
    _reach=.0
    _grip=.0
    for cup in cups: cup.hide()

func play_note(mine:bool) -> void:
    _tap[1 if mine else 0]=.31

func _send(body:Human,hand:Palm) -> void:
    for j in range(hand.chain[0]-1,hand.chain[2]+1):
        RenderingServer.skeleton_bone_set_transform(body.skeleton,j,body.matrices[j]*body.model.inverse[j])
    for j in hand.chain[3]:
        RenderingServer.skeleton_bone_set_transform(body.skeleton,j,body.matrices[j]*body.model.inverse[j])

static func mouth(h:Human) -> Vector3:
    var aim:Basis=(h.matrices[5].basis*h.model.inverse[5].basis).orthonormalized()
    return h.matrices[5]*h.model.eye_center+aim*Vector3(.0,-.067,.012)

func _glass(i:int,w:float,dt:float,tapping:bool) -> void:
    var body:=actors[i]
    var hand:=right[i]
    var cup:=cups[i]
    var source:=body.matrices.duplicate()
    var t:=sip-float(i)*.089
    var up:=smoothstep(1.49,2.095,t)*(1.-smoothstep(2.58,3.22,t))
    var toast:=smoothstep(.42,CLINK,sip)*(1.-smoothstep(CLINK+.082,1.58,sip))
    var tip:=smoothstep(2.02,2.43,t)*(1.-smoothstep(2.51,2.84,t))*.726
    var depleted:=smoothstep(2.22,2.56,t)
    var local:=Basis(Vector3.RIGHT,-tip)
    var centre:=Vector3(-.158+.014*sin(body.clock*1.14),body.height-.527+.018*cos(body.clock*1.87),.287)
    var clink:=actors[0].global_position.lerp(actors[1].global_position,.5)
    clink.y+=minf(actors[0].height,actors[1].height)-.385
    var partner:=actors[1-i]
    var line:=body.global_position.direction_to(partner.global_position)
    clink-=line*.038
    centre=centre.lerp(body.to_local(clink),toast)
    var edge:=mouth(body)
    centre=centre.lerp(edge-local*Tumbler.EDGE,up)
    centre.z+=sin(PI*up)*.081
    var pose:=Transform3D(local,centre)
    var grip:=Vector3(-.046,.001,0)
    hand.hold(body,pose*grip,local*Vector3(.44,.0,1.),Vector3.RIGHT,w,.511*w)
    _send(body,hand)
    if w>.998:
        max_error=maxf(max_error,hand.error)
        if up>.999:
            mouth_error=maxf(mouth_error,edge.distance_to(pose*Tumbler.EDGE))
    pose.origin=hand.palm-local*grip
    cup.global_transform=body.global_transform*pose
    cup.visible=w>.115
    cup.scale=Vector3.ONE*smoothstep(.09,.42,w)
    _tap[i]=maxf(.0,_tap[i]-dt)
    var hit:=sin(_tap[i]*PI/.31)
    var ripple:=sin(t*22.)*exp(-absf(t-CLINK)*6.)+.27*hit
    cup.tilt(tip,1.-depleted*.202,ripple)
    _touch[i]=move_toward(_touch[i],1. if tapping else .0,dt*3.3)
    if _touch[i]>.001:
        var other:=left[i]
        var aim:=pose*Vector3(.118-.04*hit,.046+.027*(1.-hit),-.001)
        other.reach(body,aim,Vector3(-1.,-.39,.12),Vector3(.17,-1.,-.08),smoothstep(.0,1.,_touch[i]) * w,.147)
        _send(body,other)
    body.matrices=source

func _clasp(i:int,w:float) -> void:
    var body:=actors[i]
    var hand:=left[0] if i==0 else right[1]
    var source:=body.matrices.duplicate()
    var along:=actors[0].global_position.direction_to(actors[1].global_position)
    var side:=Vector3.UP.cross(along).normalized()
    var point:=actors[0].global_position.lerp(actors[1].global_position,.5)+side*.174
    var pressure:=sin(PI*squeezed)
    # One hand is offered, the second is laid on top. Separate the two
    # sets of knuckles front to back so only the pads meet. Share wrist
    # roll with the forearm under both jackets.
    var sign_:=1. if i==0 else -1.
    point.y+=1.161+.013*cos(actors[0].clock*2.08)+.043*pressure
    point-=Vector3.UP*(.023-.0021*pressure)*sign_
    point-=along*.026*sign_
    var normal:=Vector3(-.153,sign_,.0).normalized()
    hand.hold(body,body.to_local(point),Vector3(.0,-.18*sign_,1.),normal,w,(-.113+.104*pressure)*w)
    contacts[i]=body.to_global(hand.palm)
    if w>.998: max_error=maxf(max_error,hand.error)
    _send(body,hand)
    body.matrices=source

func tick(dt:float,tapping:bool) -> void:
    if serving: sip+=dt
    squeezed=maxf(.0,squeezed-dt*1.43)
    _grip=move_toward(_grip,1. if holding else .0,dt*1.21)
    _reach=move_toward(_reach,1. if serving else .0,dt*(1.97 if serving else 2.67))
    for i in 2:
        if _reach>.002:
            _glass(i,smoothstep(.0,1.,_reach),dt,tapping)
        elif _grip>.002:
            _clasp(i,smoothstep(.0,1.,_grip))
            cups[i].hide()
        else:
            cups[i].hide()
