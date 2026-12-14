extends "res://humans/human.gd"
## Moving catch. Calibrate fingers to the individual model, track the
## rider, absorb the weight, then pull the bag in against the stomach.
const Palm=preload("res://play/marktleute_hand.gd")
const Bag=preload("res://rad/post/tasche.gd")
var anchor:=Vector3.ZERO
var reach:=.0
var mail:=Vector3.ZERO
var delivered:=false
var writing:=false
var upset:=false
var _block:StaticBody3D
var _left:Palm
var _right:Palm
var _bag:Bag
var _from:Transform3D
var _air:=.0
var _duration:=.0
var _ready_hand:=.0
var _brace:=.0
var _ink:=.0
var _angle:=.0
var _delay:=.0
var _think:=.0

func cast_at(face:String,site:Vector3,rider:Vector3,side:int) -> void:
    anchor=site
    _angle=atan2(rider.x-site.x,rider.z-site.z)
    global_transform=Transform3D(Basis(Vector3.UP,_angle),site)
    setup(face,0,.387+side*.211)
    variation(Vector3(1.47,.85,.66) if side==0 else Vector3(.69,1.3,1.21),Vector3(.74,.79,.88))
    _left=Palm.new(self,false)
    _right=Palm.new(self,true)
    _block=StaticBody3D.new()
    _block.collision_layer=4
    _block.collision_mask=0
    var shell:=CollisionShape3D.new()
    var capsule:=CapsuleShape3D.new()
    capsule.height=height*.93
    capsule.radius=.239
    shell.shape=capsule
    shell.position.y=height*.49
    _block.add_child(shell)
    add_child(_block)
    play("wave",.0,1.07,true)
    advance(.016)
    reset_physics_interpolation()

func take(bag:Bag,bad:bool) -> void:
    _bag=bag
    _from=_bag.global_transform
    delivered=true
    upset=bad
    _duration=clampf(.27+anchor.distance_to(_from.origin)*.073,.34,.63)
    _air=.0
    _ready_hand=1.
    play("stand",.24,.81)

func remove() -> void:
    _block.collision_layer=0
    hide()
    queue_free()

func tick(dt:float,rider:Vector3,signal_given:bool,wet:float) -> void:
    var gap:=rider.distance_to(anchor)
    var flying:=delivered and _air<_duration+.04
    if gap>44. and not flying:
        _delay+=dt
        if _delay<.094: return
        dt=_delay
        _delay=.0
    set_detail(0 if gap<17. else 1 if gap<30. else 2)
    wetness=wet
    _think+=dt
    if gap>1. and gap<35. and (not delivered or _air>_duration+.13):
        var aim:=atan2(rider.x-anchor.x,rider.z-anchor.z)
        var span:=wrapf(aim-_angle,-PI,PI)
        var turn:=span-clampf(span,-.21,.21)
        if not delivered or gap<6.:
            _angle+=clampf(turn,-dt*2.7,dt*2.7)
            rotation.y=_angle
    var here:=anchor+Vector3.UP*(height*.64)
    attention=rider+Vector3.UP*1.52 if gap<31. else Vector3.INF
    if delivered:
        _air+=dt
        var settling:=_air-_duration
        _brace=smoothstep(-.075,.38,settling)
        _ink=move_toward(_ink,1. if writing else .0,dt*4.)
        if settling>.4 and (settling<.95 or writing or gap>6.):
            attention=here+global_basis.z*.38
        speak=.78 if settling>.08 and settling<3.42 else .0
        smile=.0 if upset else .57
        anger=.28 if upset else .0
    else:
        _ready_hand=move_toward(_ready_hand,1. if signal_given and gap<12. else .0,dt*4.8)
        var wave:=gap>5. and gap<31. and fmod(_think,5.3)<2.53 and _ready_hand<.08
        var next:="wave" if wave else "stand"
        if clip!=next: play(next,.32,1.02 if wave else .84,true)
        smile=.36 if signal_given else .13
    reach=move_toward(reach,_ready_hand,dt*(5.2 if delivered else 3.9))
    advance(dt)
    if delivered:
        var target:=global_transform*Transform3D(Basis(Vector3.UP,PI*.5),mail)
        var t:=minf(1.,_air/_duration)
        if t<1.:
            # Ballistic coast ends at the *current* palm centre.
            target=_from.interpolate_with(target,t)
            target.origin.y+=4.905*_air*(_duration-_air)
            target.basis=target.basis*Basis(Vector3.RIGHT,-.21*sin(PI*t))
        _bag.global_transform=target

func adjust_pose(_pose:Array[Transform3D]) -> void:
    if reach<.001 or not _left: return
    var bob:=.007*sin(clock*3.1)
    var recoil:=.039*sin(PI*_brace)
    var lift:=.012*sin(clock*7.7)*_ink
    mail=Vector3(.0,height*lerpf(.69,.626,_brace)-recoil+bob+lift,lerpf(.493,.312,_brace)-recoil)
    _left.reach(self,mail+Vector3(.132,-.039,.0),Vector3(-.2,.09,1.),Vector3.LEFT,reach,.18)
    var hold:=mail+Vector3(-.132,-.039,.0)
    var write:=mail+Vector3(-.01+.035*sin(12.*clock),.157,.012*sin(27.*clock))
    _right.reach(self,hold.lerp(write,_ink),Vector3(.2,.09,1.).lerp(Vector3(.97,-.21,.26),_ink),
        Vector3.RIGHT.lerp(Vector3.DOWN,_ink),reach,.18+.48*_ink)
    if _ink<.01 and reach>.99:
        mail=(_left.palm+_right.palm)*.5+Vector3.UP*.039
