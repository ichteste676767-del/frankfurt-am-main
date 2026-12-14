extends RefCounted
## Add a short touch to the actor's freshly sampled pose. The city owns the
## next pose, so even a warp, body swap or a jump can interrupt the action.
const Human=preload("res://humans/human.gd")
var side:=1.
var held:=.0
var time:=1.
var power:=.0
var target:=Vector3.ZERO
var reach:=Vector3.ZERO
var guard:=.0
var block:=.0

func clear() -> void:
    held=.0
    time=1.
    guard=.0
    block=.0

func wind(local: Vector3,amount: float,foot:=.0) -> void:
    if held<=.0:
        side=1. if local.x>.04 else -1.
    if foot!=.0: side=foot
    time=1.
    held=amount
    target=local

func start(local: Vector3,strength: float) -> void:
    if held<=.0:
        side=1. if local.x>.025 else -1.
    held=.0
    time=.0
    power=strength
    target=local

func advance(dt: float) -> void:
    time+=dt

func _leg(a: Human,s: float,ankle: Vector3,pitch: float,weight: float) -> void:
    var name_:="Left" if s>.0 else "Right"
    var slots:=a.slots
    var foot: int=slots[name_+"Foot"]
    var toe: int=slots[name_+"ToeBase"]
    var chain:=[slots[name_+"UpLeg"],slots[name_+"Leg"],foot,[toe]]
    var before:=a.matrices[foot]
    var toes:=a.matrices[toe]
    var q:=before.origin.lerp(ankle,weight)
    a._chain(chain,q,Vector3(.32*s,.05,1.))
    # Heel pivots around the shin, toes follow the foot rigidly.
    var basis:=Basis(Vector3.RIGHT,pitch*weight)*before.basis
    a.matrices[foot].basis=basis
    a.matrices[toe]=a.matrices[foot]*before.affine_inverse()*toes

func _arm(a: Human,s: float,goal: Vector3,weight: float) -> void:
    var name_:="Left" if s>.0 else "Right"
    var shoulder: int=a.slots[name_+"Arm"]
    var elbow: int=a.slots[name_+"ForeArm"]
    var hand: int=a.slots[name_+"Hand"]
    a._chain([shoulder,elbow,hand,range(hand+1,hand+16)],a.matrices[hand].origin.lerp(goal,weight),Vector3(s*.32,-.53,-.42))

func _lean(a: Human,turn: Basis,lower:=.0) -> void:
    var hip:=a.matrices[0].origin
    var change:=Transform3D(turn,hip-turn*hip-Vector3.UP*lower)
    # The legs are solved after the torso lean, with both soles still driven
    # by the original sampled pose. Never scale the skeleton or its joints.
    for i in int(a.slots.LeftUpLeg):
        a.matrices[i]=change*a.matrices[i]
    if lower>.0:
        a.matrices[a.slots.LeftUpLeg].origin.y-=lower
        a.matrices[a.slots.RightUpLeg].origin.y-=lower

func _defend(a: Human) -> void:
    var k:=a.height/1.8
    var weight:=maxf(guard,block)
    var lean:=clampf(reach.x,-.82,.82)*block
    var low:=1.-smoothstep(.38,.72,reach.y)
    _lean(a,Basis.from_euler(Vector3(.19*weight,.0,-.44*lean)),(.104*weight+.082*block*low)*k)
    for s: float in [-1.,1.]:
        var at_ball:=s*lean>.0
        var near:=block if at_ball else .0
        var ankle:=Vector3(s*.275,.123,s*.071)*k
        ankle.x+=near*clampf(reach.x-ankle.x,-.26,.26)
        ankle.z+=near*.115
        ankle.y+=near*low*clampf(reach.y-.16,.0,.22)
        _leg(a,s,ankle,.0,weight)
        var goal:=Vector3(s*.423,.89,.26)*k
        var meet:=Vector3(clampf(reach.x,-.72,.72),maxf(.49,reach.y),.389)
        goal=goal.lerp(meet,near*(1.-low))
        _arm(a,s,goal,weight)

func apply(a: Human,upload:=false) -> void:
    var duration:=.198+.221*power
    var striking:=held>.0 or time<duration
    if not striking and guard+block<.001: return
    if not striking:
        _defend(a)
        return
    var prep:=smoothstep(.012,.32,held)
    var u:=clampf(time/duration,.0,1.) if held<=.0 else .0
    var follow:=sin(PI*pow(u,.66)) if held<=.0 else .0
    var strength:=lerpf(.61,1.,power)
    var weight:=prep if held>.0 else strength*(1.-smoothstep(.28,1.,u))
    var k:=a.height/1.8
    var s:=side
    var ankle:=Vector3(clampf(target.x,-.285,.285),clampf(target.y+.013,.126,.42),clampf(target.z-.236,.052,.374))
    ankle.x=lerpf(ankle.x,s*.136,.24)
    if held>.0:
        ankle=Vector3(s*.258,.14+.237*held,-.174-.36*held)*k
    else:
        ankle+=Vector3(s*.058,.114+.268*power,.141+.254*power)*follow*k
    var shift:=(-.19*prep+.21*follow)*s
    _lean(a,Basis.from_euler(Vector3(.089,shift,.127*s)*weight))
    _leg(a,s,ankle,.32*prep-.29*follow,weight)
    # Counterbalance on the supporting side as the knee comes through.
    _arm(a,-s,Vector3(-s*.578,1.139,.177+.172*prep)*k,weight*.87)
    _arm(a,s,Vector3(s*.369,.939,-.269*follow+.194*prep)*k,weight*.69)
    if upload:
        for i in a.matrices.size():
            RenderingServer.skeleton_bone_set_transform(a.skeleton,i,a.matrices[i]*a.model.inverse[i])
