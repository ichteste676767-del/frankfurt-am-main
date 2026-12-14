extends RefCounted

## A running jump over an individual piece of street furniture. The body
## keeps its normal, full size collision capsule and slides every tick.
## Its lower end follows the feet as the knees fold. The animation solves
## the shorter path of the pelvis and the planted palm independently.
const Indoor=preload("res://world/innenraum.gd")
const Street=preload("res://world/strasse.gd")
const Pose=preload("res://humans/parkour.gd")
const PUSH_TIME:=.092

var kind: String
var origin: Vector3
var along: Vector3
var palm:=Vector3.INF
var side:=1.
var crest:=.0
var near:=.0
var far:=.0
var speed:=.0
var rise:=.0
var cross_time:=.0
var drop:=.0
var duration:=.0
var elapsed:=.0
var _lift:=.0
var _launch:=.0
var _release:=.0
var _push:=.0
var _floor:=.0
var pose: Pose

static func attempt(player,velocity: Vector3,wish: Vector3,last_stride:=Vector3.ZERO):
    if wish.length_squared()<.45 or is_finite(player.view_yaw) or player.avatar.carrying>.01 or not player.avatar.hold:
        return null
    var run:=wish.normalized()
    var pace:=maxf(velocity.dot(run),player.pace)
    if last_stride.dot(run)>.006 and last_stride.normalized().dot(run)>.91:
        pace=maxf(pace,2.4)
    if pace<1.85 or player.forward().dot(run)<.94 or velocity.dot(run)<velocity.length()*.89:
        return null
    var at: Vector3=player.global_position
    var sectors: Dictionary=player.district.sectors
    if absf(at.y)>.26 or not sectors.has("strasse") or Indoor.depth(sectors,at)>.001:
        return null
    var state: PhysicsDirectSpaceState3D=player.get_world_3d().direct_space_state
    var start:=at+Vector3.UP*.43
    var reach:=lerpf(1.38,2.1,smoothstep(2.7,5.75,pace))
    var hit:=state.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+run*reach,player.collision_mask))
    if hit.is_empty() or not hit.collider is StaticBody3D:
        return null
    var surface: StaticBody3D=hit.collider
    var sector:=surface.get_parent()
    if sector!=sectors.strasse and sector!=sectors.get("platz"):
        return null
    var node:=surface.shape_owner_get_owner(surface.shape_find_owner(hit.shape)) as CollisionShape3D
    if not node:
        return null
    var path:=new()
    path.origin=at
    path.along=run
    path.speed=clampf(pace*.935,3.54,5.4)
    if not path._survey(node,sector==sectors.get("platz"),player.radius):
        return null
    if not path._clear(player,state):
        return null
    path.pose=Pose.new(player.avatar,path)
    return path

# The bench has one coarse solid covering seat AND back. Only the top
# slat at local z=-.348 is a real handhold. The plaza uses the same scan
# with the box centre 2 cm behind its pivot. Never plant on leaves or on
# an empty bin opening. Ignore bicycles, signs and all architectural walls.
func _survey(node: CollisionShape3D,plaza: bool,radius: float) -> bool:
    var frame:=node.global_transform
    var offset:=frame.affine_inverse()*origin
    var axis:=frame.basis.transposed()*along
    var left:=Vector3.UP.cross(along)
    var width:=.0
    var margin:=.18
    var t:=.0
    if node.shape is BoxShape3D:
        var size: Vector3=node.shape.size
        if plaza:
            if not size.is_equal_approx(Vector3(1.995,.799,.663)):
                return false
            kind="bank"
        else:
            for key in ["bank","beet","buegel","kasten"]:
                var dims: Array=Street.SHAPES[key]
                if size.is_equal_approx(Vector3(dims[0],dims[1],dims[2])):
                    kind=key
                    break
        if kind.is_empty():
            return false
        if kind=="kasten" and absf(axis.x)>absf(axis.z):
            frame.basis=frame.basis*Basis(Vector3.UP,PI*.5)
            offset=frame.affine_inverse()*origin
            axis=frame.basis.transposed()*along
            size=Vector3(size.z,size.y,size.x)
        var forward:=absf(axis.z)
        if forward<.7:
            return false
        t=-offset.z/axis.z
        width=size.x*.5
        var half:=size.z*.5/forward
        near=t-half
        far=t+half
        var middle:=offset.x+t*axis.x
        if absf(middle)>width-.055:
            return false
        margin/=forward
        crest=size.y*.5-offset.y
        if kind=="beet":
            # Variable leafy crown above the measured rim.
            crest=maxf(crest,1.065-origin.y)
        else:
            var rail_z:=.0
            if kind=="bank":
                rail_z=-.328 if plaza else -.348
                crest=.862-origin.y
                width=.795
            elif kind=="buegel":
                crest=.818-origin.y
                width=.306
            var crossing:=offset.x+axis.x*(t+rail_z/axis.z)
            if absf(crossing)>width+.116:
                return false
            var local_left:=left.dot(frame.basis.x)
            side=-signf(crossing*local_left) if absf(crossing)>.035 else -1.
            var grip:=clampf(crossing+side*.238/local_left,-width+.032,width-.032)
            if kind=="kasten":
                grip=clampf(grip,-width+.064,width-.064)
            palm=frame*Vector3(grip,crest+offset.y,rail_z)
    elif not plaza and node.shape is CylinderShape3D:
        var cyl:=node.shape as CylinderShape3D
        if is_equal_approx(cyl.height,1.04) and is_equal_approx(cyl.radius,.25):
            kind="korb"
        elif is_equal_approx(cyl.height,.88) and is_equal_approx(cyl.radius,.11):
            kind="poller"
        else:
            return false
        t=-offset.dot(axis)
        if absf((frame.origin-origin).dot(left))>cyl.radius+.005:
            return false
        near=t-cyl.radius
        far=t+cyl.radius
        crest=cyl.height*.5-offset.y+(.03 if kind=="poller" else .0)
    else:
        return false
    if near<.2 or crest<.56 or crest>1.18 or far-near>1.:
        return false
    # The round end of the capsule clears the corner before its centre
    # passes it. A very late take-off spends more of its impulse vertically.
    _launch=maxf(.0,minf(near-margin,(near-margin*radius/.18)*1.5))
    _release=far+margin+.045
    _lift=crest+.058
    if kind=="bank":
        _lift=maxf(_lift,Street.SHAPES.bank[1]-origin.y+.058)
    rise=maxf(.238,_launch/speed)
    # When the jump was pressed against the edge there is almost no
    # space to accelerate. Build horizontal speed over the arm push.
    _push=maxf(.0,speed-2.5*_launch/rise)
    cross_time=(_release-_launch+.5*_push*PUSH_TIME)/speed
    return true

func _clear(player,state: PhysicsDirectSpaceState3D) -> bool:
    var ground:=origin+along*(_release+speed*sqrt(_lift/10.75))
    var sectors: Dictionary=player.district.sectors
    if Indoor.depth(sectors,ground)>.001 or (player.river and player.river.water_at(ground)):
        return false
    # Check both shoes and the run-out. A kerb is fine, an unsupported
    # canal edge or the top of another obstacle isn't.
    var lateral:=Vector3.UP.cross(along)*.19
    for point: Vector3 in [ground,ground+lateral,ground-lateral,ground+along*.48]:
        var hit:=state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.31,point-Vector3.UP*.31,player.collision_mask))
        if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<.92:
            return false
        var dy: float=hit.position.y-origin.y
        if point==ground:
            _floor=dy
        if absf(dy)>.188 or absf(dy-_floor)>.148:
            return false
    drop=sqrt((_lift-_floor)/10.75)
    duration=rise+cross_time+drop
    # Test the complete route with the player's actual collision mask,
    # including low ceilings and a second solid just past the far edge.
    var tr: Transform3D=player.global_transform
    for i in range(1,13):
        var phase:=i/4.
        var time:=rise*minf(phase,1.)+cross_time*clampf(phase-1.,.0,1.)+drop*maxf(phase-2.,.0)
        var dest:=sample(time)+Vector3.UP*(.03*maxf(.0,phase-2.))
        if player.test_move(tr,dest-tr.origin):
            return false
        tr.origin=dest
    # Also reserve the space used by the split legs and the free arm.
    tr.origin=origin+along*_launch+Vector3.UP*_lift
    for sign_x in [-1.,1.]:
        var outer:=tr.translated(lateral*(2.85*sign_x))
        if player.test_move(outer,along*(_release-_launch+.41)):
            return false
    return true

func sample(time: float) -> Vector3:
    if time<rise:
        var u:=time/rise
        var blend:=minf(speed*rise-_launch,1.5*_launch)
        var travel:=_launch*u-blend*u*u*(1.-u)
        return origin+along*travel+Vector3.UP*(_lift*u*(2.-u))
    var across:=time-rise
    var height:=_lift
    if across<cross_time:
        height+=.064*sin(PI*across/cross_time)
    else:
        var t:=(across-cross_time)/drop
        height=lerpf(_lift,_floor,t*t)
    var push_time:=minf(across,PUSH_TIME)
    var forward:=_launch+speed*across-_push*push_time*(1.-.5*push_time/PUSH_TIME)
    return origin+along*forward+Vector3.UP*height

func drive(dt: float) -> Vector3:
    var previous:=sample(elapsed)
    elapsed+=dt
    pose.time=elapsed
    return (sample(elapsed)-previous)/dt

# The chase rig follows the weight of the torso, not the height of
# the shoe envelope. Leave a little more lift on an unsupported jump.
func focus_height() -> float:
    var u:=clampf(elapsed/duration,.0,1.)
    var high:=crest+(.36 if palm.is_finite() else .55)-.94
    return origin.y+_floor*u+clampf(high*.72,.165,.49)*sin(PI*u)
