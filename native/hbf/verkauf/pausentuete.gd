extends Node3D
## A paper bag carried between the four counters. The hand layer is local to
## the hall and rendered after locomotion. Preserve the sample used for the
## next step, including the player's arm and finger interpolation history.
const Palm=preload("res://play/marktleute_hand.gd")
const Prop=preload("res://hbf/verkauf/gegenstand.gd")
const Human=preload("res://humans/human.gd")
const HANDLE:=Vector3(0,.229,0)
var item: Prop
var hand: Palm
var carrier: Human
var last:=Vector3.INF
var velocity:=Vector3.ZERO
var swing:=Vector3.ZERO
var rate:=Vector3.ZERO
var lift:=.0
var contact:=.0

func stow() -> void:
    if visible: hide()
    last=Vector3.INF
    swing=Vector3.ZERO
    velocity=Vector3.ZERO
    rate=Vector3.ZERO
    lift=.0

func carry(game,dt: float,light) -> void:
    if game.player.state!="foot" or game.streit.selected!=game.streit.HANDS or game.player.social_lock>.0 or game.camera.mode==2:
        stow()
        return
    var h: Human=game.player.avatar
    if not item:
        item=Prop.new()
        add_child(item)
        item.build("tüte")
        item.material_override=light.finish(.73,.0,.0)
        item.position=-HANDLE
    if carrier!=h:
        carrier=h
        hand=Palm.new(h,false)
        stow()
    lift=minf(1.,lift+dt*4.)
    var original:=h.matrices
    h.matrices=original.duplicate()
    var weight:=smoothstep(.0,1.,lift)
    var wrist:=h.matrices[hand.chain[2]].origin
    var mark:=Vector3(.341+absf(wrist.z)*.11,h.height*.428+.022*cos(h.clock*3.1),.101+.36*wrist.z)
    hand.reach(h,mark,Vector3(-.42,-.89,.12),Vector3(-.91,.37,.09),weight,.86)
    for j in range(hand.chain[0]-1,hand.chain[2]+1):
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])
    for j in hand.chain[3]:
        RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])
    var grip:=h.to_global(hand.palm)
    h.matrices=original
    # Short damped pendulum about the knot. A teleport resets its history.
    var step:=clampf(dt,.001,.05)
    if last.is_finite() and last.distance_squared_to(grip)<.7:
        var movement:=(grip-last)/step
        var dv:=(movement-velocity).limit_length(2.)
        rate-=Vector3(dv.z,.0,-dv.x)*.5
        rate-=(swing*52.+rate*7.4)*step
        swing=(swing+rate*step).limit_length(.47)
        velocity=movement
    else:
        velocity=Vector3.ZERO
        rate=Vector3.ZERO
        swing=Vector3.ZERO
    last=grip
    global_transform=Transform3D(Basis.from_euler(swing)*h.global_basis*Basis(Vector3.UP,PI*.5),grip)
    contact=grip.distance_to(item.to_global(HANDLE))
    if not visible:
        show()
        reset_physics_interpolation()
