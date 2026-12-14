extends Node3D

## A public interaction target. The director supplies locations and intentions.
## Root motion, collisions, animation and temporary outside control live here.
const Human = preload("res://humans/human.gd")
const Gesture=preload("res://street/feierabend_geste.gd")
const Impact = preload("res://humans/aufprall.gd")
const Phone = preload("res://street/leben_handy.gd")
const Canopy=preload("res://street/schirm.gd")
const Carrier = preload("res://street/leben_einkauf.gd")
const Roller=preload("res://street/feierabend_koffer.gd")
const Vielfalt = preload("res://humans/vielfalt.gd")
const Approach=preload("res://humans/annaeherung.gd")
const Ways = preload("res://street/leben_wege.gd")

var uid: int
var person_id: String
var avatar: Human
var velocity := Vector3.ZERO
var goal := ""
var down := false
var eliminated := false
# Wallet belongs to the pedestrian, even if a fight ends or the player returns.
var robbed := false
var busy: bool:
    get: return down or _event_time>0.

var pos: Vector2
var motion := Vector2.ZERO
var wish := Vector2.ZERO
var course := Vector2.ZERO
var facing := Vector2.DOWN
var gaze := Vector2.ZERO
var speed: float
var pace_factor := 1.
var gait: String
var style: String
var phase: float
var lane: float
var target: Ways.Stop
var route := PackedVector2Array()
var cursor := 0
var rest := .0
var idle := "stand"
var idle_time := .0
var off_angle := .0
var happy := .0
var talking := .0
var relax := .0
var partner
var follows := false
var formation:=false
var hand := 1.
var talk_turn := .0
var turn_length := .0
var shoulder := .0
var speaker := false
var trail := PackedVector2Array()
var blocked := .0
var progress := Vector2.ZERO
var think_time := .0
var next_look := .0
var interest := .0
var interest_at := Vector2.ZERO
var glance := .0
var next_glance := .0
var pass_side := Vector2.ZERO
var rounding:=false
var room:=preload("res://street/leben_durchgang.gd").new()
var conversing:=false
var falling_back := .0
var crossing := .0
var curb := -1
var next_meet := 0.
var neighbours: Array = []
var patrols: Array = []
var tram: Node3D
var flee_time := .0
var alarm := Vector2.ZERO
var quality := 3
var in_view := true
var distance := 0.
var camera_distance := 0.
var _near_lens := false

var joined := .0
var redirect_after := .0
var absicht
var next_outing:=.0
var shared_attention:=Vector3.INF
var last_stop: Ways.Stop
var hang_up:=.0
var regular_gait: String
var escort:=false
var sheltered:=false

var _body: CharacterBody3D
var _collider: CollisionShape3D
var _capsule: CapsuleShape3D
var _canopy: Canopy
var _threshold:=1.
var _phone: Phone
var _bag: Carrier
var _ways: Ways
var _pose_yaw := INF
var _near_capture:=false
var _capture_blend: Approach
var _pose_time := .0
var _passer := Vector2.INF
var _event_time := .0
var _event := ""
var _towards := Vector2.INF
var _retreat := .0
var _slide:=Vector2.ZERO
var _lift:=.0
var _rise_time:=.0
var _air_time:=.0
var _recoil := Vector2.ZERO
var _turn_time := .0
var _turn_anim := ""
var _far_mat: ShaderMaterial
var _top := Vector3.ONE
var _bottom := Vector3.ONE
static var _cloth: Shader

# The player can squeeze between a queue and a tram. In the trailing view
# the lens then cuts straight through people the player has already passed.
# Keep the entire outfit together, including hats, luggage and fresh props.
func clear_lens(eye:Vector3,active:bool) -> void:
    var amount:=.0
    if active and not down and pos.distance_squared_to(Vector2(eye.x,eye.z))<1.53:
        var to_lens:=eye-global_position
        to_lens.y-=clampf(to_lens.y,.22,1.88)
        amount=1.-smoothstep(.59,1.23,to_lens.length())
    if amount==.0 and not _near_lens:
        return
    _near_lens=amount>.0
    for part in find_children("*","GeometryInstance3D",true,false):
        if part.get_parent()==avatar and part.name in [&"body",&"hair",&"crown",&"face",&"Vielfalt"]:
            part.set_instance_shader_parameter("passer_mask",amount)
        else:
            part.transparency=amount

func setup(key: int,id: String,where: Vector2,ways: Ways,level: int,rng: RandomNumberGenerator) -> void:
    uid=key
    _threshold=.075+1.238*fposmod(key*.61803398875,1.)
    name="Passant_%d_%s" % [uid,id]
    person_id=id
    _ways=ways
    pos=where
    progress=where
    position=ways.floor_at(pos)
    phase=rng.randf()*TAU
    lane=rng.randf_range(-.86,1.52)
    off_angle=rng.randf_range(-.43,.43)
    next_look=rng.randf_range(.35,2.75)
    next_meet=rng.randf_range(3.,16.)
    talk_turn=rng.randf_range(2.,4.)
    relax=rng.randf_range(.93,1.07)
    avatar=Gesture.new()
    avatar.street_actor=Human.Silhouette.enabled and Vielfalt.catalog().has(id)
    add_child(avatar)
    quality=level
    avatar.setup(person_id,quality,phase)
    avatar.blend_arms(true)
    # Subtle variation in stature. Motion speed accounts for the scaling.
    avatar.scale=Vector3.ONE*rng.randf_range(.977,1.027)
    set_walk("walk",1.)

func dress(top: Vector3,bottom: Vector3) -> void:
    _top=top
    _bottom=bottom
    avatar.variation(top,bottom)
    Vielfalt.dress(self)

# The atlas carries the same sewn material zones as the near mesh. In
# particular a swinging hand never inherits the colour of the trousers.
func _far_clothing() -> void:
    if _far_mat or not avatar.parts.has("far"):
        return
    if not _cloth:
        _cloth=preload("res://humans/fern.gdshader")
    _far_mat=ShaderMaterial.new()
    _far_mat.shader=_cloth
    if avatar.street_actor:
        preload("res://humans/annaeherung_atlas.gd").bind(_far_mat,avatar.model.info)
    _far_mat.set_shader_parameter("diffuse_map",avatar.model.materials.far.albedo_texture)
    _far_mat.set_shader_parameter("has_zones","_part" in avatar.model.info.surfaces.far.custom)
    _far_mat.set_shader_parameter("stature",avatar.height)
    _far_mat.set_shader_parameter("top_tint",_top)
    _far_mat.set_shader_parameter("bottom_tint",_bottom)
    avatar.parts.far.material_override=_far_mat
    if avatar.street_actor:
        avatar.parts.far.set_instance_shader_parameter("wet",avatar.wetness)

func shopping() -> void:
    _bag=Carrier.new()
    avatar.left_loaded=true
    avatar.add_child(_bag)
    _bag.setup(uid)

func luggage() -> void:
    if _bag:
        return
    _bag=Roller.new()
    avatar.left_loaded=true
    avatar.add_child(_bag)
    _bag.setup(uid)

func ongoing_call(now: float) -> void:
    regular_gait=gait
    gait="phonewalk"
    hang_up=now+8.45+3.12*sin(phase)

func set_walk(clip: String,tempo: float) -> void:
    hang_up=.0
    gait=clip if avatar.model.clips.has(clip) else "walk"
    speed=avatar.natural_speed(gait)*tempo*avatar.scale.y

func release() -> void:
    if down and _event!="getup":
        return
    _event_time=0.
    conversing=false
    down=false
    _event=""
    _retreat=0.
    _towards=Vector2.INF
    avatar.lock_pose=false
    avatar.fear=0.
    avatar.anger=0.
    avatar.speak=0.
    think_time=.0

## An empty clip delegates the visible pose to the caller. A fall holds its
## last frame until react("getup"). All other actions automatically release.
func react(clip: String,seconds := -1.,towards := Vector3.INF,retreat := 0.) -> void:
    if eliminated:
        return
    if down and clip!="getup" and clip!="knockdown":
        return
    if absicht:
        absicht.cancel()
    _event=clip
    _event_time=seconds if seconds>0. else avatar.duration(clip)
    # Short replies from the street encounter can move their feet.
    # Permanent scene actors, props, impacts and externally posed actors
    # retain their own anchors. Kiez explicitly enables its two speakers.
    conversing=_event_time<30. and retreat<=.0 and clip in ["listen","nod","wave","talk2","talk","think","laugh","shrug","arms_crossed"]
    _towards=Vector2(towards.x,towards.z) if towards.is_finite() else Vector2.INF
    _retreat=maxf(0.,retreat)
    _recoil=(pos-_towards).normalized() if _towards.is_finite() else -facing
    flee_time=.0
    interest=.0
    glance=.0
    pass_side=Vector2.ZERO
    wish=Vector2.ZERO
    course=Vector2.ZERO
    crossing=.0
    avatar.lock_pose=false
    _turn_time=.0
    if clip=="knockdown":
        down=true
        _event_time=INF
        motion=Vector2.ZERO
    if clip!="":
        avatar.play(clip,.088 if clip in ["stumble","startle","knockdown","getup"] else .19,1.,true)

# Preserve lateral momentum and the existing heading when the feet lose
# contact. Once the hips are low the recorded take must stay planted.
func collapse(origin: Vector3,carry: Vector2,powered: bool) -> void:
    var away:=(pos-Vector2(origin.x,origin.z)).normalized()
    var turn:=wrapf(atan2(-away.x,-away.y)-rotation.y,-PI,PI)
    var side:=sin(float(uid)*2.39996)
    var yaw:=rotation.y+clampf(turn,-.48,.48)+side*.17
    facing=Vector2(sin(yaw),cos(yaw))
    react("knockdown")
    avatar.rate=1.09+.085*side
    _slide=away*(3.68 if powered else 2.43)+carry.limit_length(3.)*.8+away.orthogonal()*(side*.81)

# Match the knockdown take to the direction of contact. The horizontal
# impulse decays on the walkable surface. The short arc ends at the floor.
func car_reaction(direction: Vector3,strength: float,fall: bool) -> void:
    var along:=Vector2(direction.x,direction.z).normalized()
    facing=-along
    var intensity:=smoothstep(1.7,14.,strength)
    if fall:
        react("knockdown",-1.,global_position-direction)
        avatar.rate=1.21+.46*intensity
        _slide=along*lerpf(4.7,16.3,intensity)
        _air_time=lerpf(.18,.51,intensity)
        _rise_time=.0
        _lift=1.23*_air_time*_air_time
        avatar.impact_pose=Impact.new(avatar.slots,global_basis.inverse()*direction,intensity,_air_time)
    else:
        react("stumble",.82,global_position-direction)
        avatar.rate=1.5
        _slide=along*3.1

func flee(origin: Vector3,seconds := 5.) -> void:
    if down:
        return
    if absicht:
        absicht.cancel()
    release()
    room.clear()
    alarm=Vector2(origin.x,origin.z)
    flee_time=seconds
    route.clear()
    rest=.0
    crossing=.0
    _turn_time=.0
    interest=.0
    glance=.0
    pass_side=Vector2.ZERO
    next_meet=seconds+9.
    avatar.fear=.86

func _physical(active: bool) -> void:
    if not active:
        if _body and _body.collision_layer:
            _body.collision_layer=0
        return
    if not _body:
        _body=CharacterBody3D.new()
        _body.name="Abstand"
        _body.collision_mask=1
        add_child(_body)
        _capsule=CapsuleShape3D.new()
        _capsule.radius=.259
        _capsule.height=clampf(avatar.height*avatar.scale.y-.08,1.51,1.86)
        _collider=CollisionShape3D.new()
        _collider.shape=_capsule
        _body.add_child(_collider)
    _body.collision_layer=4
    var prone := down and (_event=="knockdown" and avatar.elapsed>.82 or _event=="getup" and avatar.elapsed<1.27)
    _collider.position.y=.275 if prone else _capsule.height*.5
    _collider.rotation.x=PI*.5 if prone else .0

func detail(level: int,onscreen: bool,near_player: bool,close_mesh:=false) -> void:
    _physical(near_player)
    if quality!=level:
        quality=level
        avatar.set_detail(level,close_mesh)
        Vielfalt.detail(self)
        if not avatar.street_actor:
            _pose_time=maxf(.05,_pose_time)
    elif close_mesh!=avatar.street_close:
        avatar.set_detail(level,close_mesh)
    if level==2:
        _far_clothing()
    in_view=onscreen

func initial_pose() -> void:
    if wish.length_squared()>.01:
        motion=course
        facing=motion.normalized()
    if not facing.is_zero_approx():
        rotation.y=atan2(facing.x,facing.y)
    gaze=Vector2.ZERO
    _pose(.001)
    avatar.seek(fposmod(phase/TAU,1.)*avatar.duration())
    avatar.advance(.001)
    if _bag:
        _bag.sync(avatar,.0)
    _sync_phone()
    reset_physics_interpolation()

# The surveyed clearance grid includes parking spaces occupied at load.
# On impact a car may already have left its bay. Test actual solids and
# the landing surface during the slide, even outside the pavement grid.
func _slide_clear(at: Vector2) -> bool:
    var space:=get_world_3d().direct_space_state
    var next:=Vector3(at.x,global_position.y,at.y)
    var direction:=global_position.direction_to(next)
    if direction.is_zero_approx():
        return true
    var centre:=Vector3.UP*.43
    var along:=PhysicsRayQueryParameters3D.create(global_position+centre,next+centre+direction*.24,1)
    if not space.intersect_ray(along).is_empty():
        return false
    var ground:=space.intersect_ray(PhysicsRayQueryParameters3D.create(next+Vector3.UP*.29,next-Vector3.UP*.27,1))
    return not ground.is_empty() and ground.normal.y>.77

func _can_step(at: Vector2) -> bool:
    if tram and tram.blocks(at,.37) and not tram.blocks(pos,.37):
        return false
    if not _slide.is_zero_approx():
        return _slide_clear(at)
    var c := _ways.cell(at)
    if (c&63)<4:
        return (_ways.cell(pos)&63)<4 and _slide_clear(at)
    # Stay on our own pavement during a passing manoeuvre.
    if (c&192)==Ways.ROAD and (_ways.cell(pos)&192)!=Ways.ROAD and flee_time<=.0:
        if cursor>=route.size() or (_ways.cell(route[cursor])&192)!=Ways.ROAD:
            return follows
    return true

func _move(delta: Vector2,player: Vector2,dt: float) -> Vector2:
    var next := pos+delta
    if not _can_step(next):
        # Keep the forward part of an oblique approach along a wall.
        var left := Vector2(delta.x,.0)
        var right := Vector2(.0,delta.y)
        if absf(left.x)<absf(right.y):
            left=right
            right=Vector2(delta.x,.0)
        if _can_step(pos+left):
            next=pos+left
        elif _can_step(pos+right):
            next=pos+right
        else:
            return pos
    # Only a separation correction can invalidate the step we just
    # checked. This also avoids a second identical tram or slide query.
    var checked:=next
    if next.distance_squared_to(player)<.443:
        var away := (next-player).normalized()
        if room.target.is_finite() or room.settled>.0:
            # The capsules are still solid. Allow the shoulder gap to
            # compress instead of towing a pedestrian along at sprint
            # speed. Keep the sideways part of the attempted stride.
            var gap:=clampf(pos.distance_to(player)+dt*.18,.573,.636)
            if next.distance_squared_to(player)<gap*gap:
                next=player+gap*away
        else:
            next=player+.667*away
            if next.distance_squared_to(pos)>.0036:
                next=pos+(next-pos).limit_length(.06)
    for other in neighbours:
        if not is_instance_valid(other):
            continue
        var relative: Vector2=next-other.pos
        var minimum := .86 if other.down or down else .655
        if relative.length_squared()>=minimum*minimum:
            continue
        var gap := relative.length()
        if gap<.0001:
            return pos
        next+=relative*((minimum-gap)/gap)
    # Officers have their own lifecycle. Read their live positions and
    # separate bodies even if a pursuit starts between two path updates.
    for officer in patrols:
        if officer==self:
            continue
        var separation: Vector2=next-officer.pos
        var limit:=.86 if down or officer.down else .69
        if separation.length_squared()<limit*limit:
            if separation.is_zero_approx():
                return pos
            next=officer.pos+separation.normalized()*limit
    if next!=checked:
        # A second neighbour must not push the first correction back
        # through the player. A planted foot is safer than an overlap.
        if next.distance_squared_to(player)<.319 and next.distance_squared_to(player)<pos.distance_squared_to(player):
            return pos
        if not _can_step(next):
            return pos
    return next

func _rotate(dt: float,axis: Vector2,reacting: bool) -> void:
    if axis.length_squared()<.001:
        return
    var moving := motion.length_squared()>.021
    var turn := wrapf(atan2(axis.x,axis.y)-rotation.y,-PI,PI)
    if absf(turn)>1.04 and not moving and not reacting and _turn_time<=0. and flee_time<=.0:
        _turn_time=.46 if absf(turn)<2.19 else .73
        _turn_anim=("turnL" if turn>.0 else "turnR")+("180" if absf(turn)>2.19 else "")
    var cap := 5.65 if flee_time>.0 else 4.12 if moving or reacting else 3.25
    if conversing:
        cap=2.86 if room.target.is_finite() else 3.45
    var step := clampf(turn*(1.-exp(-dt*(9.4 if moving else 7.3))),-dt*cap,dt*cap)
    rotation.y+=step
    if not reacting:
        avatar.lean=clampf(-step*motion.length()*.016/maxf(.001,dt),-.12,.12)

func integrate(dt: float,player: Vector2) -> void:
    _passer=player
    _turn_time-=dt
    var aim := facing
    var walking := course.length_squared()>.002
    # People in conversation keep their torso open to the other speaker.
    # A short side/back step uses the matching take instead of a U-turn.
    var reacting:=busy
    if reacting and not conversing:
        room.clear()
    var step:=room.advance(pos,dt)
    var giving:=not step.is_zero_approx()
    var sidestep := (rest>.0 or crossing>.0) and not reacting and flee_time<=.0
    if not walking and not sidestep and wish.length_squared()>.01 and not formation:
        # While braking for a gap, stay aligned with the last stride.
        # The route beyond the obstacle can face a very different way.
        aim=motion if motion.length_squared()>.09 else Vector2.ZERO
    if blocked>.59 and not reacting and flee_time<=.0 and course.length_squared()<.34:
        # A tentative step by a wall is footwork, not a new destination.
        if not sidestep and not formation:
            aim=Vector2.ZERO
        sidestep=true
    var demand := course
    if reacting:
        _event_time-=dt
        if _towards.is_finite() and (not down or avatar.elapsed<.27):
            aim=_towards-pos
            if _event!="":
                avatar.look_yaw=clampf(wrapf(atan2(aim.x,aim.y)-rotation.y,-PI,PI),-.73,.73)
                avatar.look_pitch=.0
        if _event_time<=.0:
            release()
        reacting=busy
        demand=Vector2.ZERO
    elif walking and not sidestep and not giving:
        aim=course
        if formation:
            var deviation:=facing.angle_to(course)
            var bend:=smoothstep(.15,.91,course.length())
            aim=facing.rotated(clampf(deviation,-.91,.91)*bend*.8)
    if giving:
        sidestep=true
        demand=step
    if down and _event=="knockdown" and (avatar.elapsed>.52 or avatar.impact_pose and avatar.elapsed>.18):
        facing=Vector2(sin(rotation.y),cos(rotation.y))
        avatar.look_yaw=move_toward(avatar.look_yaw,.0,dt*3.)
    else:
        _rotate(dt,aim,reacting)
    if walking and not reacting and not sidestep:
        var angle := wrapf(atan2(course.x,course.y)-rotation.y,-PI,PI)
        demand*=1.-smoothstep(.46,1.86,absf(angle))
        if demand.length_squared()>.04:
            _turn_time=.0
    var accel := 5.7 if reacting or flee_time>.0 else 3.18 if sidestep or demand.length_squared()<motion.length_squared() else 2.26
    if giving:
        accel=4.2+smoothstep(1.04,1.67,room.pace)*3.9
    motion=motion.move_toward(demand,dt*accel)
    var delta := motion*dt
    if _retreat>.0:
        var back := minf(_retreat,dt*(1.9 if down else 1.28))
        _retreat-=back
        delta+=_recoil*back
    if _air_time>.0:
        _rise_time+=dt
        var t:=minf(1.,_rise_time/_air_time)
        avatar.position.y=4.*_lift*t*(1.-t)*(1.-.28*smoothstep(.81,1.,t))
        if t>=1.:
            _air_time=.0
    if not _slide.is_zero_approx():
        var drag:=3.6 if _air_time>.0 else 6.1
        var keep:=exp(-dt*drag)
        delta+=_slide*((1.-keep)/drag)
        _slide*=(keep if _slide.length_squared()>.01 else .0)
    if delta.length_squared()>.00000001:
        var actual := _move(delta,player,dt)
        if _retreat<=.0 and (not reacting or giving):
            # A contact correction is not propulsive velocity. Do not
            # accelerate an idle walker into a sprint after a close pass.
            motion=((actual-pos)/maxf(dt,.001)).limit_length(motion.length())
        pos=actual
        var y := move_toward(position.y,_ways.height(pos),dt*.97)
        position=Vector3(pos.x,y,pos.y)
    velocity=Vector3(motion.x,0.,motion.y)
    if not reacting and flee_time>.0:
        flee_time=maxf(.0,flee_time-dt)
        if flee_time==.0:
            route.clear()
            avatar.fear=.0
            think_time=.0

func _pose(dt: float) -> void:
    if busy:
        return
    var pace := motion.length()
    var clip := idle if rest>.0 else "stand"
    var tempo := relax
    var adjusting:=rest>.0 and (room.target.is_finite() or room.settled>.0)
    var call:=gait in ["phonewalk","textwalk"] and rest<=.0 and flee_time<=.0
    if pace>.19 and not adjusting:
        clip=gait
        if flee_time>.0:
            clip="run" if pace>3.32 else "run2"
        elif not call and pace<.69 and speed>1.18:
            clip="stroll"
        elif not call and pace>1.59 and speed<1.23:
            clip="quickwalk"
        elif gait in ["jog","g_jog","run2"] and pace<1.46:
            clip="quickwalk"
        tempo=clampf(pace/maxf(.28,avatar.natural_speed(clip)*avatar.scale.y),.46,1.37)
    elif call:
        clip="phone" if gait=="phonewalk" else "text"
    elif _turn_time>.0:
        clip=_turn_anim
        tempo=1.28
    elif crossing>.0:
        clip="stand"
    if _bag and pace<=.19 and clip in ["arms_crossed","hands_hips","photo","text","think","talk","shrug","laugh"]:
        clip="talk2" if talking>.1 else "listen" if partner else "stand"
    var fade:=.215 if pace>.19 else .289
    if avatar.finish_step>.01:
        fade=.392
    avatar.play(clip,fade,tempo)
    avatar.look_yaw=gaze.x
    avatar.look_pitch=gaze.y
    # The street director only chooses a route a few times a second.
    # Follow the remaining angle continuously as the pelvis turns below
    # the head, leaving room for the turn already present in the take.
    if quality<2 and rest<=.0 and crossing<=.0 and glance<=.0 and interest<=.0 and not shared_attention.is_finite() and not room.target.is_finite() and course.length_squared()>(.34 if blocked>.59 else .04) and clip not in Phone.HOLD:
        var bend:=angle_difference(rotation.y,atan2(course.x,course.y))
        var lead:=clampf(bend*.59,-.57,.57)
        avatar.look_yaw=lerpf(gaze.x,lead,smoothstep(.12,.59,absf(bend)))
    avatar.speak=talking
    avatar.smile=happy
    avatar.fear=move_toward(avatar.fear, .73 if flee_time>.0 else .0,dt*1.76)
    if room.brush>.0:
        # A check in the stride, a small flinch and a pause mid-sentence.
        # No new clip or event ownership just for brushing shoulders.
        avatar.speak*=1.-smoothstep(.19,.62,room.brush)
        avatar.smile*=1.-room.brush
        avatar.fear=maxf(avatar.fear,room.brush*(.32+.14*sin(phase)))

func _watch() -> Vector3:
    if quality>=2 or not in_view or busy or flee_time>.0 or crossing>.0 or avatar.clip in Phone.HOLD:
        return Vector3.INF
    if (glance>.0 or room.notice>.0) and _passer.is_finite():
        var forward:=Vector2(sin(rotation.y),cos(rotation.y))
        if forward.dot(_passer-pos)>.0:
            return Vector3(_passer.x,global_position.y+1.62,_passer.y)
    if shared_attention.is_finite():
        return shared_attention
    if rest>.0 and interest<=.0 and is_instance_valid(partner) and not partner.down and partner.quality<2:
        return partner.avatar.eyes_world()
    return Vector3.INF

# Keep motion and gestures on the presentation clock. Idle poses run at
# their existing rates, with a different phase per walker. Accumulate real
# elapsed time through changes in detail to preserve the gait phase.
func _pose_due() -> bool:
    var interval:=.0
    if quality==3:
        interval=.45
    elif avatar._force_pose or busy:
        return true
    elif not in_view:
        interval=.19
    elif quality==0 or motion.length_squared()>.018 or _turn_time>.0:
        return true
    else:
        interval=.05 if quality==2 else .025
    return fposmod(avatar.clock+phase,interval)+_pose_time>=interval

func animate(dt: float,rain: float) -> void:
    _pose_time+=dt
    if avatar.street_actor:
        if not _pose_due():
            return
    elif quality==3 and _pose_time<.45 or not in_view and _pose_time<.19 and not busy:
        return
    elif quality==2 and _pose_time<.0499 and not busy:
        return
    elif quality==1 and _pose_time<.0249 and not busy:
        return
    var elapsed := _pose_time
    _pose_time=.0
    _pose(elapsed)
    avatar.street_attention=_watch()
    var use_cover:=rain>_threshold and not ((busy and _event not in ["talk2","nod","listen"]) or down or flee_time>.0 or style=="sport") and avatar.clip not in Phone.HOLD
    if use_cover and not _canopy:
        _canopy=Canopy.new()
        avatar.add_child(_canopy)
        _canopy.setup(uid)
    if _canopy:
        avatar.carrying=move_toward(avatar.carrying,1. if use_cover else .0,elapsed*2.83)
    avatar.wetness=maxf(rain*(1.-.72*avatar.carrying),avatar.wetness-elapsed*.029)
    var spin:=wrapf(rotation.y-_pose_yaw,-PI,PI)/maxf(.001,elapsed) if is_finite(_pose_yaw) else 0.
    _pose_yaw=rotation.y
    # Match the full captured trajectory only at conversational and street
    # distance. Beyond that the measured gait loop still follows ground speed.
    # Keep a hysteresis band so walkers do not change steps at every turn.
    var close:=camera_distance<(18. if avatar.hold and avatar.hold.weight>.0 else 15.) and (in_view or distance<6.)
    var hands_busy:=avatar.clip in Phone.HOLD and (rest<=.0 or motion.length_squared()>.04 or not avatar.hold)
    var hold_motion:=close and not (down or _bag or hands_busy) and quality<2 and avatar.clip not in ["oldwalk","g_pockets","g_jog"]
    # A greeting can interrupt the middle of a stride. Finish decelerating
    # and pivoting on the loaded shoe while the upper body starts the reply.
    var greet:=busy and (conversing or _event in ["listen","talk2","nod","wave","laugh","shrug"]) and _retreat<=.0
    if greet:
        avatar.lean=move_toward(avatar.lean,.0,elapsed*.72)
    if room.brush>.0:
        avatar.lean=room.hand*room.brush*.128
    var yielding:=room.target.is_finite() and close and quality<2
    var planting:=room.settled>.0 and close and quality<2 and (greet or rest>.0)
    if yielding or planting:
        hold_motion=true
    var grounded:=hold_motion and avatar.hold and avatar.hold.weight>.001
    var finishing:=(grounded or yielding) and (greet or not busy and rest>.0)
    if avatar.clip in Phone.HOLD and (yielding or avatar.hold and avatar.hold.weight>.001):
        # Keep the wrist registered to the handset as the legs take over
        # and all the way through the fade back to the walking call.
        avatar.finish_step=1.
    elif yielding and finishing and not grounded:
        # Starting from rest, keep a phone, folded arms or a gesture on the
        # original take. Only the pelvis and legs need to change clips.
        avatar.finish_step=1.
    elif finishing and (busy or motion.length_squared()<.04 or yielding or planting):
        avatar.finish_step=move_toward(avatar.finish_step,1.,elapsed*3.86)
    elif grounded and not busy:
        # A player can walk away halfway through a wave. Hand the moving
        # wrist back to the gait progressively, even if HOLD never stopped.
        avatar.finish_step=move_toward(avatar.finish_step,.0,elapsed*2.24)
    else:
        avatar.finish_step=.0
    if close!=_near_capture:
        _near_capture=close
        _capture_blend=null
        if quality==1 and avatar.street_actor and in_view and avatar.clock>.08 and not (busy or down or flee_time>.0) and (not close or hold_motion):
            var change:=Approach.new()
            if change.begin(avatar,close,elapsed,motion.length()/avatar.scale.y):
                _capture_blend=change
    if _capture_blend and (busy or down or flee_time>.0 or quality>=2 or not in_view or not _capture_blend.active(avatar)):
        _capture_blend=null
    if (not busy or finishing) and not down and (motion.length_squared()>.04 or avatar.hold or yielding):
        var inverse:=Basis(Vector3.UP,-rotation.y)
        var goal:=pos.direction_to(room.target)*room.pace if yielding else course
        var tracking:=hold_motion or _capture_blend!=null
        avatar.locomotion(elapsed,inverse*Vector3(motion.x,.0,motion.y)/avatar.scale.y,spin,
            inverse*Vector3(goal.x,.0,goal.y)/avatar.scale.y,tracking and (finishing or rest<.005 or motion.length_squared()>.04))
        if _capture_blend and not _capture_blend.blend(avatar,elapsed,motion.length()/avatar.scale.y):
            _capture_blend=null
    elif avatar.hold:
        avatar.hold.step(elapsed,Vector3.ZERO,.0,Vector3.ZERO,false)
    if not avatar.street_posture and in_view and quality<2 and camera_distance<16.:
        avatar.street_posture=Human.Posture.new(avatar.slots,avatar.model,phase)
    if avatar.street_posture:
        avatar.street_posture.prepare(self,elapsed,_bag!=null)
    if avatar is Gesture:
        avatar.gesture(elapsed,not busy and flee_time<=.0 and in_view)
    avatar.advance(elapsed,avatar.street_actor)
    if _canopy:
        _canopy.sync(avatar,elapsed,velocity)
    if _bag and quality<3:
        _bag.sync(avatar,elapsed)
    _sync_phone()

func _sync_phone() -> void:
    if quality<2 and avatar.clip in Phone.HOLD:
        if not _phone:
            _phone=Phone.new()
            avatar.add_child(_phone)
        _phone.sync(avatar)
    elif _phone:
        _phone.visible=false
