extends RefCounted

## Keep both shoes and the pelvis in world space while the controller
## follows a capsule or a doorway. Only the player queries these surfaces.
const Hold=preload("res://humans/hold.gd")
const Stand=preload("res://humans/standfuss.gd")
const Profile=preload("res://world/trittprofil.gd")
var street: Profile
var _ray:=PhysicsRayQueryParameters3D.new()
var _last:=Vector3.INF
var _sole:=Vector2.INF
var _toes: Array[Vector3]=[Vector3.INF,Vector3.INF]
var _heels: Array[Vector3]=[Vector3.INF,Vector3.INF]
var _normals: Array[Vector3]=[Vector3.UP,Vector3.UP]
var _hip:=.0
var _requests: Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var _normal:=Vector3.UP
var _sleep:=.0
var _profile:=false
var _loaded:=.0
var _nearest:=.0
var crossing:=false
var _door:=Transform3D.IDENTITY
var _boarding:=false
var _descent:=Vector2.ZERO
var _deck_x:=.0
var _trunk:=.0
var curve:=preload("res://humans/schrittkurve.gd").new()

# Door space follows the sprung carriage. The train's collision hull
# cannot tell either shoe which side of the open threshold it is on.
func doorway(frame: Transform3D,active: bool) -> void:
    if active!=crossing:
        clear()
    _door=frame
    crossing=active

func _init() -> void:
    _ray.collision_mask=1
    _ray.hit_back_faces=false

func clear() -> void:
    _last=Vector3.INF
    _sleep=.0

func _floor(space: PhysicsDirectSpaceState3D,at: Vector3,y: float) -> float:
    _ray.from=Vector3(at.x,y+.215,at.z)
    _ray.to=Vector3(at.x,y-.244,at.z)
    var hit:=space.intersect_ray(_ray)
    _normal=hit.get("normal",Vector3.UP)
    if hit.is_empty() or _normal.y<.689:
        _normal=Vector3.UP
        return INF
    return hit.position.y+.002

func _surface(at: Vector3) -> float:
    if crossing:
        var local:=at-_door.origin
        var across:=local.dot(_door.basis.x)
        _nearest=minf(_nearest,across)
        # 2.221 m floor, metal tread and outer yellow lip in tram-kasten.
        if across<1.212:
            var y:=.373 if across<1.112 else .31
            if across>.96 and across<1.03:
                y=.384
            return at.y+(y-local.dot(_door.basis.y))/_door.basis.y.y
    return street.height(Vector2(at.x,at.z),true) if _profile else .0

static func _skin(bone: Transform3D,v: Vector4) -> Vector3:
    return bone.basis*Vector3(v.x,v.y,v.z)+bone.origin*v.w

# Compute clearance of the sole actually worn by this actor. A loaded
# toe and a raised heel must never be treated as one horizontal plate.
# The same two skinning weights as the renderer give the terminal edge.
func _support(h: Hold,pose: Array[Transform3D],world: Transform3D,i: int,heel: Vector3,toe: Vector3,low: float) -> float:
    _nearest=INF
    var foot:=world*pose[h._ids[16+i*4]]
    var tip:=world*pose[h._ids[17+i*4]]
    var arch: Vector3=foot*h._arch[i]
    var ball: Vector3=foot*h._ball[i]
    var mid:=heel.lerp(arch,.5)
    var rise:=maxf(_surface(heel)-heel.y,_surface(toe)-toe.y)
    rise=maxf(rise,_surface(mid)-mid.y)
    rise=maxf(rise,_surface(arch)-arch.y)
    rise=maxf(rise,_surface(ball)-ball.y)
    if not crossing:
        # A slanted kerb can sit under one side of the ball while the
        # centre and front of the same shoe already clear its edge.
        # In bind space +Y runs heel to toe, +Z across the outsole.
        var wing:=foot.basis.z*((h._ball[i].y-h._heel[i].y)*.222)
        var side:=ball.lerp(arch,.05)
        rise=maxf(rise,_surface(side+wing)-side.y-wing.y)
        rise=maxf(rise,_surface(side-wing)-side.y+wing.y)
        var bend:=ball.lerp(toe,.78)
        rise=maxf(rise,_surface(bend)-bend.y)
    var edge:=h._edges[i]
    for j in range(0,edge.size(),2):
        var v:=_skin(foot,edge[j])+_skin(tip,edge[j+1])
        rise=maxf(rise,_surface(v)-v.y)
    return rise+world.origin.y+low

# Look along the swinging shoe's motion, including narrow rails which
# might have passed under the heel by the end of one full lookahead.
func _preview(heel: Vector3,toe: Vector3,lead: Vector3,low: float,ground: float) -> float:
    var step:=lead/6.
    var tip:=toe+(toe-heel)*.16
    var ahead:=ground
    var back:=maxf(.0,heel.y-low)
    var front:=maxf(.0,toe.y-low)
    for j in range(1,7):
        var shift:=step*j
        # A heel already high above the paving during toe-off can
        # clear a kerb without raising the forefoot a second time.
        var top:=maxf(_surface(tip+shift)-front,_surface(heel+shift)-back)
        if top>ground:
            ahead=maxf(ahead,lerpf(top+.008,ground,smoothstep(1.,6.5,j)))
    return ahead

func _threshold(i: int,low: float,level: float,dt: float) -> float:
    # While climbing, flex the free knee *before* the front edge reaches
    # the sill. The supporting heel stays down until the transfer.
    var cabin:=_door.origin.y+.373
    var goal:=level
    var pressure:=_loaded
    if _boarding:
        # A first step can still land on the platform. Start the big
        # lift only on the approach to the doorway, and let the trailing
        # shoe push off as the front knee takes the load.
        var lead:=(1.-smoothstep(1.16,1.97,_nearest))*(1.-smoothstep(1.57,1.73,_deck_x))
        var trail:=1.-smoothstep(.926,1.26,_deck_x)
        if _deck_x<1.32 and _nearest>1.21:
            lead=.0
        goal=maxf(goal,cabin*maxf(lead*(1.-_loaded),trail))
    else:
        # Keep the trailing shoe on the deck while the front knee
        # extends. Start each descent only once its heel clears the lip.
        if _nearest<1.11:
            _descent[i]=.0
            var carry:=smoothstep(.99,1.12,_deck_x)*(1.-smoothstep(1.275,1.36,_deck_x))
            pressure=maxf(pressure,carry*(1.-smoothstep(.91,1.07,_nearest)))
        else:
            _descent[i]+=dt
        goal=maxf(level,cabin*(1.-smoothstep(.0,.183,_descent[i])))
    return goal+.001-minf(maxf(.0,low-.002)*pressure,.055)

# Turn both foot bones around a single low pivot. Ankle translation is
# handed to the leg solver along with the remaining height adjustment.
func _align(pose: Array[Transform3D],j: int,world: Transform3D,mid: Vector3,low: float,normal: Vector3) -> Vector3:
    var local:=world.basis.inverse()*normal
    var axis:=Vector3.UP.cross(local)
    var tilt:=minf(.30,acos(clampf(local.y,-1.,1.)))*(1.-smoothstep(.028,.12,low))
    if tilt<.0005 or axis.length_squared()<.0000001:
        return Vector3.ZERO
    var turn:=Basis(axis.normalized(),tilt)
    var center:=world.affine_inverse()*mid
    center.y=low
    var ankle:=pose[j+2].origin
    pose[j+2].basis=turn*pose[j+2].basis
    pose[j+3].origin=turn*(pose[j+3].origin-ankle)+ankle
    pose[j+3].basis=turn*pose[j+3].basis
    return turn*(ankle-center)+center-ankle

func place(h: Hold,pose: Array[Transform3D],world: Transform3D,space: PhysicsDirectSpaceState3D,dt: float,stand: Stand=null) -> void:
    var y:=world.origin.y
    var change:=world.origin-_last
    var fresh:=not _last.is_finite() or change.length_squared()>.35*.35
    _last=world.origin
    if fresh:
        curve.clear()
        _hip=y
        _normals[0]=Vector3.UP
        _normals[1]=Vector3.UP
    elif _sleep>.0 and change.length_squared()<.000017 and h.weight<.01 and not crossing:
        _sleep-=dt
        curve.clear()
        return
    if not crossing and stand and stand.free_step:
        curve.follow(h,pose,change,dt)
    else:
        curve.clear()
    _profile=street!=null and absf(y)<.53 and street.focus(world.origin)
    var target:=y
    if crossing:
        _deck_x=(world.origin-_door.origin).dot(_door.basis.x)
        if fresh:
            _boarding=_deck_x>1.14
            _trunk=pose[0].origin.y
            _descent=Vector2.ZERO
        # The capsule follows the camera ramp. Lower centre of mass as
        # the leading foot clears the step, then push up on the return.
        var run:=smoothstep(.89,1.36,_deck_x) if _boarding else smoothstep(.935,1.445,_deck_x)
        _trunk=lerpf(_trunk,pose[0].origin.y,1.-exp(-dt*13.))
        var settle:=clampf(_trunk-pose[0].origin.y,-.033,.033)
        target=lerpf(_door.origin.y+.374,.0,run)+settle*smoothstep(.69,.94,_deck_x)*(1.-smoothstep(1.44,1.69,_deck_x))
    var flat:=true
    var incline:=false
    var pressure:=.0
    var rise:=.0
    var ceiling:=INF
    for i in 2:
        var j:=h._ids[14+i*4]
        var heel:=world*h.heel_at(pose,i)
        var toe:=world*h.toe_at(pose,i)
        var velocity:=(toe-_toes[i]+heel-_heels[i])/maxf(.002,2.*dt) if not fresh else Vector3.ZERO
        velocity.y=.0
        _toes[i]=toe
        _heels[i]=heel
        var low:=h.sole_y(pose,i)
        var normal:=Vector3.UP
        var level:=y
        _loaded=lerpf(1.,smoothstep(.21,.82,h.contacts[i]),smoothstep(.04,.55,h.weight))
        var final_step:=stand.release[i] if stand and h.weight>.0 and h._stopped>.0 else .0
        _loaded*=1.-final_step
        var strong:=_loaded*(1.-smoothstep(.018,.049,low))
        if not crossing:
            var rear:=_floor(space,heel,y)
            var back_normal:=_normal
            var front:=_floor(space,toe,y)
            if not is_finite(rear):
                rear=front if is_finite(front) else y
            if not is_finite(front):
                front=rear
            # A slope turns the shoe with the surface, in pitch and
            # roll. Across a sharp lip both normals are vertical.
            var slope:=minf(back_normal.y,_normal.y)<.9996 and absf(front-rear)<.093
            level=(front+rear)*.5 if slope else maxf(front,rear)
            if slope:
                normal=(back_normal+_normal).normalized()
                level-=clampf(low,.0,.031)*_loaded
                incline=true
            if h.weight>.1 and _loaded<.6 and velocity.length_squared()>.21:
                var lead:=(velocity*.086).limit_length(.29)
                var ahead:=_floor(space,toe+lead,y)
                if ahead>level+.044 and ahead<level+.201 and _normal.y>.98:
                    level=ahead+.013
            if level>y:
                level-=minf(level-y,maxf(.0,low-.021))*.73
        var bound:=-INF
        var lead:=(velocity*.139).limit_length(.59) if _loaded<.91 else Vector3.ZERO
        if final_step>.0:
            lead=stand.destination[i].limit_length(.59)
        var detail:=_profile and (crossing or absf(level)<.03) and street.shoe(heel,toe,lead)
        if crossing or detail:
            var top:=_support(h,pose,world,i,heel,toe,low)
            if crossing:
                level=_threshold(i,low,top,dt)
                if _nearest<1.11:
                    normal=_door.basis.y
                bound=top+.001-low
            elif top>.003 or lead.length_squared()>.0004:
                # A loaded sole bears on the actual surface. Leave
                # swing clearance without duplicating the recorded arc.
                var obstacle:=top
                if _loaded<.91 and lead.length_squared()>.0004:
                    var swing:=(1.-_loaded)*maxf(final_step,smoothstep(.25,1.15,velocity.length()))
                    obstacle=lerpf(top,_preview(heel,toe,lead,y+low,top),swing)
                if obstacle>.004:
                    level=maxf(level,obstacle+.001-low+clampf(low*.42,.0,.029)*(1.-strong))
                    bound=top+.0007-low
                if top>.004:
                    rise+=strong*maxf(.0,top-y)
        pressure+=strong
        var old:=level if fresh else _sole[i]
        var speed:=2.46 if level>old else 1.72
        if crossing:
            speed=3.36
        elif _profile and absf(y)<.026:
            speed=1.38 if level>old else 1.33
            level=lerpf(old,level,1.-exp(-dt*37.))
        _sole[i]=maxf(bound,move_toward(old,level,dt*speed))
        _normals[i]=normal if fresh else _normals[i].lerp(normal,1.-exp(-dt*29.)).normalized()
        var settle:=_align(pose,j,world,heel.lerp(toe,.5),low,_normals[i])
        _requests[i]=settle
        if absf(_sole[i]-y)>=.003 or settle!=Vector3.ZERO or crossing:
            flat=false
        elif not _profile:
            continue
        var top:=pose[j].origin
        var knee:=pose[j+1].origin
        var span:=pose[j+2].origin+settle-top
        var reach:=top.distance_to(knee)+knee.distance_to(pose[j+2].origin)-.002
        var room:=sqrt(maxf(.0,reach*reach-span.x*span.x-span.z*span.z))
        var limit:=_sole[i]+span.y+room
        var trailing:=1.-_loaded if normal.y<.9996 else maxf(1.-strong,smoothstep(.0,.052,low))
        ceiling=minf(ceiling,lerpf(limit,maxf(y+.11,limit),trailing))
    if flat and absf(_hip-y)<.003:
        _hip=y
        _sleep=.16
        return
    _sleep=.0
    if crossing:
        _hip=move_toward(_hip,target,dt*1.82)
    else:
        target+=.72*rise/maxf(1.,pressure)
        target=clampf(minf(target,ceiling),y-.148,y+.119)
        # Follow a continuous grade immediately, smoothing the residual
        # movement of the pelvis. Lagging behind a descent leaves the
        # leg too short to plant the leading heel.
        if incline and not fresh and absf(change.y)<.024:
            _hip+=change.y
        _hip=clampf(move_toward(_hip,lerpf(_hip,target,1.-exp(-dt*19.)),dt*1.52),y-.159,y+.18)
        if incline:
            _hip=minf(_hip,maxf(target+.001,_hip-dt*.72))
    var lift:=_hip-y
    for j in pose.size():
        pose[j].origin.y+=lift
    for i in 2:
        var j:=h._ids[14+i*4]
        var request:=_requests[i]
        request.y+=_sole[i]-_hip
        var span:=pose[j+2].origin-pose[j].origin
        var reach:=pose[j].origin.distance_to(pose[j+1].origin)+pose[j+1].origin.distance_to(pose[j+2].origin)-.0018
        var box:=span+request
        # Release the trailing foot before stretching a shin or sliding
        # the planted heel to reach down over the lip.
        request.y=maxf(request.y,-span.y-sqrt(maxf(.0,reach*reach-box.x*box.x-box.z*box.z)))
        Stand._place(pose,j,request,.0018)
