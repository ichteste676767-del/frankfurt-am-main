extends RefCounted
## Sit where the cushion is, then get back to the same patch of floor.
## The two captured actions include a 42 cm step in the hips. The game
## follows a physical root, so that step must not also move the camera.
const Shoes=preload("res://world/tram_schuhe.gd")

var first_angle: float
var towards: float
var seated: float
var pivot: float
var start: Vector3
var stop: Vector3
var ground: Vector3
var height: float
var delta: Vector3
var footrest: float
var support: float
var aisle:=Vector3.ZERO
var cushion_front:=Vector3.ZERO
var lounge_entry:=Vector3.ZERO
var last_adjustment:=Vector3.ZERO

func begin(p,chair: Dictionary) -> void:
    var h=p.avatar
    first_angle=p.yaw
    seated=chair.yaw
    start=p.global_position
    ground=chair.point
    height=chair.seat
    footrest=maxf(.0,height-.498) if height>.63 else .0
    support=.135 if p.subject=="kaan" else .123
    aisle=Vector3.ZERO
    last_adjustment=Vector3.ZERO
    if chair.get("id","") in ["cafe_left","cafe_right"]:
        # A round table leaves one gap at the side of each café sofa.
        # Start the turn there, regardless of the initial view direction.
        var face:=Basis(Vector3.UP,seated)
        aisle=face.x*signf((chair.access-ground).dot(face.x))
        cushion_front=face.z
        lounge_entry=chair.access+aisle*.058-face.z*.027
    # In a booth the first step goes along the bench, at a window
    # stool the player steps forward. Turn the knees clear of the table.
    var away:=(start if aisle.is_zero_approx() else lounge_entry)-ground
    var access:=wrapf(atan2(away.x,away.z)-seated,-PI,PI)
    var swing:=clampf(access,-1.47,1.47)
    if absf(access)>2.38:
        swing=signf(access)*(PI-absf(access))*.33
    towards=seated+swing
    var turn:=wrapf(towards-first_angle,-PI,PI)
    pivot=clampf(.174+absf(turn)*.104,.219,.51)
    delta=Vector3(sin(seated),0.,cos(seated))*.027
    stop=ground+delta+Vector3.UP*(height+support-h.model.clips.sit.p[0].y)
    h.lock_pose=false
    h.lean=.0
    if absf(turn)<.71:
        h.play("stand",.19)
    else:
        var spin:=("turnL" if turn>.0 else "turnR")+("180" if absf(turn)>2.01 else "")
        h.play(spin,.128,clampf(h.duration(spin)/(pivot+.19),.88,1.82),true)

func _path(s: float) -> Vector3:
    var near:=start.lerp(stop,s)
    if not aisle.is_zero_approx():
        near+=(lounge_entry-start)*(1.-s)*smoothstep(.0,.265,s)
    near.y=lerpf(start.y,stop.y,smoothstep(.082,.89,s))
    return near

func _clearance(s: float,entry_time: float,t: float,exiting: bool,short_step: bool) -> Vector3:
    if aisle.is_zero_approx(): return Vector3.ZERO
    if exiting:
        # Unfold knees and clear the rim beside the table before standing.
        var carry:=last_adjustment*(1.-smoothstep(.0,.22,t))
        return carry+aisle*.17*smoothstep(.055,.438,t)*(1.-smoothstep(.667,1.14,t))
    var sidestep:=.081*smoothstep(.04,.44,s)*(1.-smoothstep(.53,1.,s))
    last_adjustment=aisle*sidestep
    if short_step:
        # This take steps back earlier. Keep both shins in front of the
        # leather and lower the pelvis only after the feet have pivoted.
        var over:=smoothstep(.244,.773,entry_time)*(1.-smoothstep(.974,1.236,entry_time))
        last_adjustment+=(cushion_front*.229+aisle*.171)*over
    return last_adjustment

func drive(p,dt: float,t: float,exiting: bool,look: float) -> bool:
    var h=p.avatar
    var blend:=.0
    var rest:=.0
    var seated_time:=t-pivot
    var spin:=wrapf(towards-first_angle,-PI,PI)
    if exiting:
        # A gentle shoulder turn as the feet find their way around the
        # table. Transfer weight to the feet before leaving the seat.
        rest=1.-smoothstep(.143,1.291,t)
        p.yaw=lerp_angle(seated,towards,smoothstep(.12,1.087,t))
        if t>=1.396:
            h.play("stand",.299,.906)
        blend=1.-smoothstep(1.396,1.695,t)
    else:
        if seated_time>=.0 and seated_time<1.028:
            h.play("sit_down",.175,1.63)
        elif seated_time>=1.028 and h.clip=="sit_down":
            h.play("sit",.298,.889)
        var at:=first_angle+spin*smoothstep(.0,pivot+.112,t)
        p.yaw=lerp_angle(at,seated,smoothstep(.171,.925,seated_time))
        blend=smoothstep(.0,.175,seated_time)
        rest=smoothstep(.04,pivot+1.013,t)
    var fixed:=smoothstep(.631,1.,rest)
    p.global_position=_path(rest)+_clearance(rest,seated_time,t,exiting,p.subject=="jessi")
    h.rotation.y=p.yaw
    var attention:=wrapf(look-p.yaw,-PI,PI)
    h.look_yaw=lerpf(h.look_yaw,clampf(attention*.43,-.66,.66)*rest,1.-exp(-dt*5.7))
    h.locomotion(dt,Vector3.ZERO,.0,Vector3.ZERO,false)
    h.advance(dt)
    # Retain the side-to-side weight shift of the take but register the
    # sagittal displacement to the bench. Do so in the actual blended pose.
    var root: Vector3=h.matrices[0].origin
    var chair_z: float=h.model.clips.sit.p[0].z
    var slide:=lerpf(.0,chair_z*fixed-root.z,blend)
    var cushion:=ground.y+height+support
    var lift:=maxf(.0,cushion-p.global_position.y-root.y)*fixed
    h.position=h.basis.z*slide+Vector3.UP*lift
    var floor_y:=lerpf(start.y,ground.y+footrest,smoothstep(.06,.79,rest))
    Shoes.ground(h,floor_y-h.global_position.y,minf(1.,blend+fixed))
    if exiting and t>=1.77:
        h.position=Vector3.ZERO
        h.look_yaw=.0
        h.look_pitch=.0
        p.global_position=start
        p.yaw=towards
        p.velocity=Vector3.ZERO
        p.collider.disabled=false
        p.state="foot"
        p.state_time=.0
        return true
    return false
