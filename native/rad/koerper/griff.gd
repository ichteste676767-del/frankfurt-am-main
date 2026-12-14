extends RefCounted

## One hand in handlebar space. Map the real knuckle fan to the bar,
## then fold the phalanges around its front. The opposing thumb comes
## underneath from behind. Store the result in wrist space once at fit.
const Bike=preload("res://rad/masse.gd")
var wrist:=Transform3D.IDENTITY
var fingers:Array[Transform3D]=[]
var lever:Array[Transform3D]=[]
var brake:=.0
var hand:int
var side:float
var weight:=.0
var goal:=Transform3D.IDENTITY

func _init(rest: Array[Transform3D],j: int,s: float) -> void:
    hand=j
    side=s
    var centre:=rest[j+7].origin.lerp(rest[j+10].origin,.5)
    var z:=rest[j].origin.direction_to(centre)
    var x:=(rest[j+4].origin-rest[j+13].origin).slide(z).normalized()
    var reference:=Basis(x,z.cross(x),z)
    var flat:=Basis(-side*Vector3.RIGHT,-side*Vector3.UP,Vector3.BACK)
    var aim:=Basis(Vector3.RIGHT,.22)*flat*reference.transposed()
    var to_bar:=Transform3D(aim,Vector3(.0,.031,.016)-aim*centre)
    wrist=to_bar*rest[j]
    var inv:=wrist.inverse()
    for digit in 5:
        _curve(rest,j+1+digit*3,to_bar,inv,digit,false,fingers)
    for digit in [1,2]:
        _curve(rest,j+1+digit*3,to_bar,inv,digit,true,lever)

func _curve(rest:Array[Transform3D],first:int,to_bar:Transform3D,inv:Transform3D,digit:int,
        braking:bool,chain:Array[Transform3D]) -> void:
    var root:=to_bar*rest[first]
    var offset:=root.origin
    var thumb:=digit==0
    # The little finger starts further behind the bar. Close it over
    # the same cylinder without lengthening any of the links.
    var bend:=Vector3(-side*.044,-.001,-.032) if thumb else Vector3(offset.x,-.003,.032)
    var under:=Vector3(-side*.041,-.031,-.010) if thumb else Vector3(offset.x,-.030,.010)
    if braking:
        bend=Vector3(offset.x,.012,.046)
        under=Vector3(offset.x,-.012,.052)
    var turn:=Basis.IDENTITY
    for k in 3:
        var a:=to_bar*rest[first+k]
        var next:=offset
        if k<2:
            var span:=to_bar.basis*(rest[first+k+1].origin-rest[first+k].origin)
            var direction:=offset.direction_to(bend if k==0 else under)
            turn=Basis(Quaternion(span.normalized(),direction))
            next+=direction*span.length()
        else:
            turn=Basis(Vector3.RIGHT,-.49 if thumb else .27 if braking else .51)*turn
        chain.append(inv*Transform3D(turn*a.basis,offset))
        offset=next

func target(steer: float,roll: float) -> Transform3D:
    var bar:=Basis(Bike.FORK,steer)*Basis(Vector3.UP,side*atan(.277))*Basis(Vector3.RIGHT,roll)
    return Transform3D(bar,Bike.handle(side,steer))*wrist

func wrap(pose: Array[Transform3D],old_hand: Transform3D) -> void:
    var root:=pose[hand]
    if weight>=.99999:
        for i in 15:
            pose[hand+1+i]=root*fingers[i]
        # Cover the lever with the first two fingers while braking. Keep
        # ring and little finger wrapped around the moving bar.
        if brake>.001:
            for i in 6:
                var j:=hand+4+i
                var moved:=root*fingers[i+3].interpolate_with(lever[i],brake)
                if i%3!=0:
                    var parent:=pose[j-1].origin
                    var span:=lever[i].origin.distance_to(lever[i-1].origin)
                    moved.origin=parent+parent.direction_to(moved.origin)*span
                pose[j]=moved
        return
    var start:=root*old_hand.inverse()
    var curl:=smoothstep(.50,1.,weight)
    var parent:=root.origin
    for i in 15:
        var j:=hand+1+i
        var closed:=root*fingers[i]
        var joint:=(start*pose[j]).interpolate_with(closed,curl)
        if i%3!=0:
            var length:=fingers[i].origin.distance_to(fingers[i-1].origin)
            joint.origin=parent+parent.direction_to(joint.origin)*length
        pose[j]=joint
        parent=joint.origin
