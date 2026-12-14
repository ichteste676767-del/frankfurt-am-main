extends Node
## Only the fixed world tick queries collisions and awards a result. Input
## requests can arrive between ticks or while the previous blow is resolving.
const Person=preload("res://street/leben_person.gd")
const Player=preload("res://play/player.gd")
const Prop=preload("res://play/requisite.gd")
const NAMES:=["Pistole","Shotgun"]
const CAPACITY:=[12,6]
const RELOAD:=[1.12,1.71]
const HANDS:=-1
const PISTOL:=0
const SHOTGUN:=1
const REACH:=2.16
const FIELD:=38.
enum {FREE, BOX, ROB, SHOT}
enum {FLINCH, COUNTER, SURRENDER, FLOOR, RISE}
class Reaction:
    var actor: Person
    var state:=0
    var left:=.0
    var blows:=0
    var landed:=false

var game
var player: Player
var last_female:=false
var prop: Prop
var selected:=HANDS
var rounds:=[12,6]
var loading:=.0
var aiming:=false
var _lock:=.0
var _critical:=false
var _shot_at:=Vector3.ZERO
var _head_hit:=false
var _sight:=.0
var _pending:=FREE
var _action:=FREE
var _clock:=.0
var _contact:=.0
var _duration:=.0
var _combo:=0
var _chain_left:=.0
var _target: Person
var _reactions: Dictionary={}
var _scan:=.0
var _hint:=""
var _kick:=.0
var _side:=1.
var impact:=preload("res://fx/aufprall.gd").new()
var _falling: Dictionary={}
var _hit_time:=.0
var _hit_point:=Vector3.ZERO
var _final_hit:=false

func setup(app) -> void:
    game=app
    player=game.player
    add_child(impact)
    update_body()

func update_body() -> void:
    player.avatar.model.cache_left_punch()
    prop=Prop.new()
    player.avatar.add_child(prop)
    prop.setup(player.avatar)
    stow()

func stow() -> void:
    selected=HANDS
    if _action==SHOT:
        _action=FREE
        _target=null
        _contact=.0
    if _pending==SHOT: _pending=FREE
    loading=.0
    aiming=false
    player.view_yaw=INF
    game.camera.focus_weight=.0
    _sight=.0
    prop.stow()
    _scan=.0

func equip(slot: int) -> bool:
    if not _can_act() or slot<HANDS or slot>SHOTGUN:
        return false
    if slot==HANDS:
        stow()
        return true
    if _action not in [FREE,SHOT] or _pending!=FREE or (_action==SHOT and _contact>.0):
        return false
    if selected==slot:
        return true
    game.encounter.cancel()
    selected=slot
    loading=.0
    _scan=.0
    prop.equip(slot)
    game.funk.sound("wechsel")
    return true

func refill() -> bool:
    if not _can_act() or selected==HANDS or loading>.0 or rounds[selected]==CAPACITY[selected] or _pending!=FREE or _action!=FREE:
        return false
    loading=RELOAD[selected]
    game.funk.sound("wechsel")
    return true

func aim(pressed: bool) -> void:
    if not pressed:
        aiming=false
    elif _can_act() and (selected!=HANDS or equip(PISTOL)):
        aiming=true

func before_move(dt: float) -> void:
    if selected==HANDS:
        return
    if not _can_act():
        stow()
        return
    var cam=game.camera
    _sight=move_toward(_sight,1. if aiming else .0,dt*6.8)
    cam.focus_weight=smoothstep(.0,1.,_sight)
    prop.seated=in_vehicle()
    player.view_yaw=INF if prop.seated else cam.yaw
    if prop.seated and aiming:
        # The driver still steers with WASD. Hold the player's chosen view
        # instead of fighting the recentering spring on the vehicle camera.
        cam._turn_input=maxf(cam._turn_input,.32)
    var dip:=.0
    if loading>.0:
        loading=maxf(.0,loading-dt)
        dip=sin(PI*loading/RELOAD[selected])
        if loading==.0:
            rounds[selected]=CAPACITY[selected]
            game.funk.sound("wechsel")
    var delta:=wrapf(cam.yaw-player.yaw,-PI,PI)
    var incline: float=cam.pitch
    var target: Vector3=cam.global_position-cam.global_basis.z*8.
    if _action==SHOT and _contact>.0 and _live(_target):
        target=_shot_at
    if cam.mode!=2 and not prop.seated:
        var towards:=target-(player.position+Vector3.UP*player.avatar.height*.795)
        incline=asin(clampf(towards.normalized().y,-1.,1.))
        delta=wrapf(atan2(towards.x,towards.z)-player.yaw,-PI,PI)
    var eye:=player.avatar.to_local(cam.global_position) if cam.mode==2 else Vector3.ZERO
    prop.update(dt,Vector2(delta,incline),cam.mode==2,cam.focus_weight,dip,eye)

func in_vehicle() -> bool:
    if player.state=="drive":
        return game.fahren.active and game.fahren._stage==game.fahren.DRIVE
    return player.state=="boat" and game.boot.active

func helm_view(dt: float) -> void:
    if selected==HANDS or not prop.seated:
        return
    # Keep the centre of the frame clear of the wheel and windscreen.
    # Start with the hull camera each frame so no offset can accumulate.
    var cam: Camera3D=game.camera
    var eyes: bool=game.boot._eyes
    var offset:=Vector3.UP*(.46 if eyes else .91)
    if eyes:
        # A downward look over the gunwale should frame the Main, not
        # the deck. Move to the driver's side only while looking ahead.
        var over_side:=smoothstep(.19,.51,-game.camera.pitch)
        var forward: float=cos(game.camera.yaw-game.boot.yaw)
        offset-=game.boot.hull.global_basis.x*(.84*over_side*smoothstep(.22,.92,forward))
    offset*=smoothstep(.0,1.,prop._lift)
    var gap: float=game.camera._clearance(cam.global_position,cam.global_position+offset)
    cam.global_position+=offset.limit_length(maxf(.0,gap-.015))
    if _sight>.0:
        cam.fov=lerpf(cam.fov,42.5 if eyes else 34.8,1.-exp(-dt*12.*_sight))

func _can_act() -> bool:
    if player.state=="foot":
        return _available()
    return game.screen=="play" and in_vehicle() and not game.club.in_club and not game.sprueche.active

func loadout_key(k: Key) -> bool:
    match k:
        KEY_5: equip(PISTOL)
        KEY_6: equip(SHOTGUN)
        KEY_X: equip(SHOTGUN if selected==PISTOL else PISTOL)
        KEY_0: stow()
        KEY_T: shoot()
        KEY_R:
            if selected!=HANDS:
                refill()
            elif in_vehicle():
                game.hud.notice("5 / 6   Auswählen     T   Schießen",2.)
            else:
                rob()
        _: return false
    return true

func reset() -> void:
    for r: Reaction in _reactions.values():
        var p:=r.actor
        if _live(p):
            if p.down:
                p.react("getup")
            p.release()
    _reactions.clear()
    _falling.clear()
    impact.clear()
    _pending=FREE
    _action=FREE
    _target=null
    _chain_left=.0
    _scan=.0
    _hint=""
    _hit_time=.0
    _kick=.0
    game.camera.h_offset=.0
    game.camera.v_offset=.0
    _lock=.0
    stow()

func _available() -> bool:
    return game.screen=="play" and player.state=="foot" and not game.fahren.active and not game.club.in_club and not game.lens_scope.engaged and not game.sprueche.active

func _request(kind: int) -> bool:
    if _pending!=FREE or (not _can_act() if kind==SHOT else not _available()):
        return false
    if _action!=FREE and (_action!=BOX or _clock<.092):
        return false
    _pending=kind
    return true

func attack() -> bool:
    if not _request(BOX):
        return false
    if selected!=HANDS: stow()
    return true

func shoot() -> bool:
    if not _can_act() or loading>.0 or _lock>.0:
        return false
    if selected==HANDS and not equip(PISTOL):
        return false
    if rounds[selected]<=0:
        refill()
        return false
    return _request(SHOT)

func rob() -> bool:
    if selected!=HANDS:
        return false
    return _request(ROB)

func hint() -> String:
    return _hint if _available() and _action==FREE else ""

func _live(p: Variant) -> bool:
    return is_instance_valid(p) and not p.is_queued_for_deletion()

func _clear(a: Vector3,b: Vector3) -> bool:
    var ray:=PhysicsRayQueryParameters3D.create(a,b,1)
    return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _can_reach(p: Person,limit: float) -> bool:
    var a:=player.global_position
    var b:=p.global_position
    if absf(a.y-b.y)>.85 or a.distance_squared_to(b)>limit*limit:
        return false
    return _clear(a+Vector3.UP*1.23,b+Vector3.UP*(.33 if p.down else 1.23))

func _find(kind: int) -> Person:
    var origin:=player.global_position
    var ahead:=Vector3(sin(game.camera.yaw),.0,cos(game.camera.yaw))
    var best:=INF
    var choice: Person
    if kind==SHOT:
        return _pick()
    var limit:=REACH
    var candidates: Array=game.leben.people.duplicate()
    if kind!=ROB:
        candidates.append_array(game.ordnung.remotes)
    for p: Person in candidates:
        if p.eliminated or (p.down and kind!=ROB) or (kind==ROB and (p.robbed or p._event=="getup")):
            continue
        var v:=p.global_position-origin
        if v.length_squared()>limit*limit:
            continue
        var facing:=ahead.dot(v.normalized())
        if facing<(-.12 if kind==ROB and p.down else .14):
            continue
        var cost:=v.length()+(1.-facing)*1.36
        if cost<best and _can_reach(p,limit):
            best=cost
            choice=p
    return choice

# Pick against the on-screen animated silhouette, then test occlusion
# from both viewpoints. Loose assistance is only for the quick action.
func _pick() -> Person:
    var cam: Camera3D=game.camera
    var eye:=cam.global_position
    var axis:=-cam.global_basis.z
    var origin:=player.global_position+Vector3.UP*1.33
    var candidates: Array=game.leben.people.duplicate()
    candidates.append_array(game.ordnung.remotes)
    var choice: Person
    var best:=INF
    var limit:=21. if selected==SHOTGUN else FIELD
    _head_hit=false
    _shot_at=eye+axis*(limit+eye.distance_to(origin))
    for p: Person in candidates:
        if not _live(p) or p.eliminated or not p.visible:
            continue
        var position_: Vector3=p.global_position
        var delta:=position_-player.global_position
        var depth:=delta.dot(axis)
        if depth<.1 or delta.length_squared()>limit*limit:
            continue
        var head:=p.avatar.joint("Head")+Vector3.UP*(.0 if p.down else .083)
        var chest:=p.avatar.joint("Spine").lerp(p.avatar.joint("Hips"),.26)
        var hip:=p.avatar.joint("Hips")
        var along:=(head-eye).dot(axis)
        var head_dist:=head.distance_to(eye+axis*along)
        var direct:=head_dist<.148
        var base:=hip.lerp(chest,.2) if p.down else hip-Vector3.UP*.47
        var top:=head.lerp(chest,.39)
        var ray:=Geometry3D.get_closest_points_between_segments(eye,eye+axis*(limit+8.),base,top)
        var dist:=ray[0].distance_to(ray[1])
        var radius:=(.36 if selected==SHOTGUN else .26)+.002*depth
        var near_line:=direct or dist<radius
        if not near_line and (aiming or depth>12. or dist>1.15 or absf(axis.y)>.35 or delta.normalized().dot(axis)<.955 or absf(delta.y)>1.1):
            continue
        var point: Vector3=head if direct else ray[1] if near_line else chest
        var score:=along if near_line else 100.+dist*7.+along*.24
        if score>=best or not _clear(eye,point) or not _clear(origin,point):
            continue
        best=score
        choice=p
        _head_hit=direct
        _shot_at=point
    return choice

func _state(p: Person,kind: int,time: float) -> Reaction:
    if not _reactions.has(p.uid):
        _reactions[p.uid]=Reaction.new()
    var r: Reaction=_reactions[p.uid]
    r.actor=p
    r.state=kind
    r.left=time
    r.landed=false
    if p.partner:
        game.leben.everyday.split(p)
    game.leben.everyday.unreserve(p)
    p.route.clear()
    p.rest=.0
    p.motion=Vector2.ZERO
    p.avatar.smile=.0
    p.avatar.speak=.0
    p.avatar.attention=Vector3.INF
    return r

func _begin(kind: int) -> void:
    _pending=FREE
    _target=_find(kind)
    if kind==ROB and not _target:
        game.hud.notice("Geh näher an eine Person mit Bargeld.",1.55)
        return
    game.encounter.cancel()
    _action=kind
    _clock=.0
    var clip:="push"
    var rate:=1.52
    _combo=(_combo%3)+1 if kind==BOX and _chain_left>.0 else 1
    _chain_left=.96 if kind==BOX else .0
    match kind:
        BOX:
            if _combo==2:
                player.avatar.model.cache_left_punch()
            clip="punch_left" if _combo==2 else "punch"
            rate=2.28 if _combo==2 else 1.74 if _combo==3 else 2.08
            _duration=.97/rate
            _contact=.405/rate
        ROB:
            clip="crouch" if _target.down else "push"
            _duration=.86
            _contact=.49
            if not _target.down:
                _state(_target,SURRENDER,1.26)
                _target.react("hands_up",1.56,player.global_position)
                _target.avatar.fear=1.
        SHOT:
            _duration=.58 if selected==SHOTGUN else .205
            _contact=maxf(.016,.14*(1.-prop._lift))
            _lock=_duration
            return
    player.play_event(clip,_duration+.012,.14 if clip=="crouch" else .067)
    player.avatar.rate=rate

func _face(dt: float) -> void:
    var yaw: float=game.camera.yaw
    if _action==SHOT:
        return
    if _live(_target):
        var delta:=_target.global_position-player.global_position
        delta.y=.0
        yaw=atan2(delta.x,delta.z)
        # Match the stride of the recorded action, using the player capsule
        # to keep its short advance on the near side of a wall or car.
        var gap:=maxf(.0,delta.length()-1.09)
        if gap>.01:
            player.move_and_collide(delta.normalized()*minf(gap,dt*4.85))
    player.turn_to(yaw,dt,17.)
    player.avatar.rotation.y=player.yaw

func _startle(p: Person) -> void:
    var at:=p.global_position
    for q: Person in game.leben.people:
        if q==p or q.busy or q.flee_time>.0 or q.global_position.distance_squared_to(at)>29.:
            continue
        if _clear(at+Vector3.UP*1.36,q.global_position+Vector3.UP*1.36):
            q.flee(at,2.7+.39*(q.uid%5))

func _payout(p: Person) -> void:
    if p.robbed or not _can_reach(p,REACH+.15):
        return
    p.robbed=true
    last_female=p.avatar.model.info.female
    _startle(p)
    game.street_event("rob",100*(8+absi(hash(str(p.uid)+p.person_id))%35))

func _hit(p: Person,powered: bool,lethal:=false) -> void:
    var officer:=p.uid<0
    var prone:=p.down and p._event=="knockdown"
    _hit_point=p.global_position+Vector3.UP*(.33 if prone else 1.25)
    _hit_time=.31
    _final_hit=lethal
    var carry:=p.motion
    var r:=_state(p,FLINCH,.73)
    r.blows+=1
    var fall:=powered or r.blows>=2+int(p.uid%3==0)
    if fall:
        r.state=FLOOR
        r.left=5.1+.36*(absi(p.uid)%6)
        if not prone:
            p.collapse(player.global_position,carry,powered)
            _falling[p.uid]=p
        if lethal:
            p.eliminated=true
            _reactions.erase(p.uid)
    else:
        p.react("stumble",.98,player.global_position,.19)
        p.avatar.rate=1.79
    p.avatar.fear=.81
    last_female=p.avatar.model.info.female
    _startle(p)
    _kick=.105 if fall else .064
    _side=-1. if _combo==2 else 1.
    var kind:="out" if lethal else "down" if fall else "hit"
    if officer:
        game.ordnung.interrupted(p)
        kind="cop_"+kind
    game.street_event(kind)

func vehicle_contact(p: Person,direction: Vector3,strength: float) -> void:
    if not _live(p) or p.eliminated:
        return
    var officer:=p.uid<0
    var fall:=strength>=2.15 or p.down
    var final_blow:=strength>=8.25
    if p.down and not final_blow:
        return
    var r:=_state(p,FLOOR if fall else FLINCH,6.45 if fall else .78)
    r.blows=1
    if not p.down or p._event=="getup":
        p.car_reaction(direction,strength,fall)
        if fall:
            _falling[p.uid]=p
    if final_blow:
        p.eliminated=true
        _reactions.erase(p.uid)
    if officer:
        game.ordnung.interrupted(p)
    p.avatar.fear=.95
    last_female=p.avatar.model.info.female
    _startle(p)
    _side=signf(direction.dot(game.fahren.car.left))
    _kick=clampf(.039+.013*strength,.052,.19)
    game.fahren.bump(strength)
    var event:="impact_out" if final_blow else "impact_down" if fall else "impact"
    game.street_event(("cop_" if officer else "")+event)

func _resolve() -> void:
    if _action==SHOT:
        var heavy:=selected==SHOTGUN
        var p:=_pick()
        var start:=player.position+Vector3.UP*1.33
        var ray:=PhysicsRayQueryParameters3D.create(start,_shot_at,1)
        var result:=player.get_world_3d().direct_space_state.intersect_ray(ray)
        rounds[selected]-=1
        prop.fire()
        _critical=false
        if p and result.is_empty():
            var direct:=_head_hit
            _hit(p,true,true)
            _hit_point=_shot_at
            _critical=direct
            if direct and heavy:
                p.avatar.sever()
            var force:=start.direction_to(_shot_at)
            impact.spray(_shot_at,force,heavy)
            if not p._slide.is_zero_approx():
                p._slide*=1.53 if heavy else .84
            if not _falling.has(p.uid):
                impact.mark(p.avatar.joint("Hips"),.89)
        else:
            if _splash(start,result.get("position",_shot_at)):
                game.klang.mix.play("steg1",.15,1.26)
            elif not result.is_empty():
                impact.burst(result.position,false)
            game.ordnung.raise_heat(8.)
        _kick=.119 if heavy else .046
        _side=.39
        game.funk.sound("shotgun" if heavy else "pistole")
    elif _live(_target):
        if _action==ROB:
            _payout(_target)
        elif not _target.down and _can_reach(_target,1.67):
            _hit(_target,false)

# The Main has a moving surface, not a solid physics floor. Use the same
# wave field as swimming and the ship wakes. A quay or bridge stops the ray.
func _splash(start: Vector3,end: Vector3) -> bool:
    var water=game.city.river
    if end.y>water.LEVEL+.36 or start.y<water.LEVEL-.36 or end.y>=start.y:
        return false
    var t:=clampf(inverse_lerp(start.y,end.y,water.LEVEL),.0,1.)
    var at:=start.lerp(end,t)
    if not water.water_at(at):
        return false
    t=inverse_lerp(start.y,end.y,water.surface_at(at))
    if t<.0 or t>1.:
        return false
    at=start.lerp(end,t)
    if not water.water_at(at):
        return false
    water.splash(at,Vector3.DOWN*6.4)
    return true

func counter(p: Person,amount: int) -> void:
    if not _available():
        return
    _action=FREE
    _pending=FREE
    _target=null
    _chain_left=.0
    _kick=.123
    _side=-1.
    stow()
    player.play_event("stumble",.38,.053)
    player.avatar.rate=2.1
    last_female=p.avatar.model.info.female
    game.hurt(amount)

func _response(r: Reaction,dt: float) -> void:
    var p:=r.actor
    r.left-=dt
    if r.state in [FLOOR,RISE] and p.down:
        # After the first part of the fall, retain its heading through
        # recovery. The pedestrian's earlier route may face the other way.
        p.facing=Vector2(sin(p.rotation.y),cos(p.rotation.y))
        if p.avatar.elapsed>.27:
            p.avatar.look_yaw=.0
            p.avatar.look_pitch=.0
    if r.state==COUNTER and not r.landed:
        p._towards=Vector2(player.global_position.x,player.global_position.z)
        if r.left<.43:
            r.landed=true
            if _available() and _can_reach(p,1.73):
                counter(p,10+p.uid%6)
                return
    if r.left>.0:
        return
    match r.state:
        FLOOR:
            if game.fahren.active:
                var car=game.fahren.car
                var offset: Vector3=car.pose.affine_inverse()*p.global_position
                if absf(offset.y)<1.5 and absf(offset.x)<car.half_width+.45 and absf(offset.z)<car.half_length+.57:
                    r.left=.32
                    return
            p.react("getup")
            r.state=RISE
            r.left=p.avatar.duration("getup")+.025
            return
        FLINCH:
            if p.uid>=0 and p.uid%2==0 and _available() and _can_reach(p,1.73):
                p.react("punch",.85,player.global_position)
                p.avatar.rate=1.48
                p.avatar.anger=1.
                p.avatar.fear=.0
                r.left=.71
                r.state=COUNTER
                return
    _reactions.erase(p.uid)
    if p.uid<0:
        # The get-up animation may already have released the officer. Do
        # not cancel another reaction started in the following frame.
        if r.state!=RISE or p._event=="getup":
            p.release()
    else:
        p.flee(player.global_position,4.4+p.uid%4)

func _landing_effects(dt: float) -> void:
    for key in _falling.keys():
        var p: Person=_falling[key] if is_instance_valid(_falling[key]) else null
        if not p or not p.down or p.is_queued_for_deletion() or p.avatar.elapsed>2.2:
            _falling.erase(key)
            continue
        var hip:=p.avatar.joint("Hips")
        if hip.y-p.global_position.y>.32 and p.avatar.elapsed<1.15:
            continue
        _falling.erase(key)
        hip.y=p.global_position.y+.065
        impact.burst(hip,true)
        if p.eliminated:
            var neck:=p.avatar.joint("neck")
            impact.mark(neck,1.18 if p.avatar._severed else .81)
        game.klang.mix.play("steg1",.155,.62,hip)
        game.klang.mix.play("sitz",.176,.73,hip)
    impact.tick(dt,game.camera)

func tick(dt: float) -> void:
    if impact.active>.0 or not _falling.is_empty():
        _landing_effects(dt)
    _hit_time=maxf(.0,_hit_time-dt)
    _lock=maxf(.0,_lock-dt)
    _chain_left=maxf(.0,_chain_left-dt)
    if not _can_act() or (player.state!="foot" and (_action in [BOX,ROB] or _pending in [BOX,ROB])):
        if selected!=HANDS: stow()
        _action=FREE
        _pending=FREE
        _target=null
        _hint=""
    elif _pending!=FREE and _action==FREE:
        if player.is_on_floor() or (_pending==SHOT and in_vehicle()):
            _begin(_pending)
        else:
            _pending=FREE
    if _action!=FREE:
        _clock+=dt
        if _contact>.0:
            _face(dt)
            if _clock>=_contact:
                _contact=.0
                _resolve()
        if _clock>=_duration:
            _action=FREE
            _target=null
            _scan=.0
            if selected!=HANDS and rounds[selected]==0:
                refill()
    if not _reactions.is_empty():
        # A health callback may respawn the player and clear this collection.
        for key in _reactions.keys():
            var r: Reaction=_reactions.get(key)
            if r==null:
                continue
            if _live(r.actor):
                _response(r,dt)
            else:
                _reactions.erase(key)
    if _kick>.0:
        _kick*=exp(-dt*17.)
        if _kick<.001:
            _kick=.0
        var gain: float=game.camera.movement_amount*_kick
        game.camera.h_offset=gain*_side*.5
        game.camera.v_offset=gain*cos(48.*_kick)
    if game.camera.mode==2 and (_action!=FREE or selected!=HANDS):
        game.camera.set_cull_mask_value(12,true)
    _scan-=dt
    if _scan<=.0:
        _scan=.115
        _hint=""
        if _available():
            if selected!=HANDS:
                _hint="Rechts  Zielen    Links / T  Schießen    R  Nachladen    0  Wegstecken"
            else:
                var p:=_find(ROB)
                if p:
                    _hint="R  Durchsuchen" if p.down else "Q  Boxen    R  Ausrauben"
                else:
                    _hint="5  Pistole    6  Shotgun"

func draw_overlay(display) -> void:
    if not _can_act():
        return
    if in_vehicle() and display._caption_left<=.0:
        var short: String="T   Schießen" if selected==HANDS else "0   Wegstecken"
        var full: String="5 / 6   Auswählen     T   Schießen" if selected==HANDS else "R   Nachladen     0   Wegstecken"
        var label: String=full if display.size.x>1030. else short
        if selected!=HANDS or player.state_time<9.:
            var x: float=display.size.x*.974-display.width(label,14,true)
            display.words(label,Vector2(x,display.size.y*.955-(158. if game.fahren.active else 86.)),14,display.LIGHT,true,true)
    if selected!=HANDS:
        var mid: Vector2=display.size*.5
        var step: float=5.+(4. if selected==SHOTGUN else 1.)*(1.-_sight)+prop._recoil*9.
        display.draw_circle(mid,2.4,Color(.0,.0,.0,.72))
        display.draw_circle(mid,1.3,Color.WHITE)
        for k in 4:
            var axis:=Vector2.from_angle(k*PI*.5)
            var a: Vector2=mid+step*axis
            display.draw_line(a,a+axis*5.,Color(.0,.0,.0,.57),3.,true)
            display.draw_line(a,a+axis*5.,Color.WHITE,1.4,true)
    if _hit_time<=.0 or game.camera.is_position_behind(_hit_point):
        return
    var centre: Vector2=game.camera.unproject_position(_hit_point)
    var screen: Vector2=game.camera.get_viewport().get_visible_rect().size
    centre*=Vector2(display.size)/screen
    var life:=_hit_time/.31
    var ink:=Color("fa4935" if _critical and _final_hit else "fff4e5",smoothstep(.0,.56,life))
    for k in 4:
        var ray:=Vector2.from_angle(PI*.25+k*PI*.5)
        var a:=centre+ray*(11.-life*6.)
        var b:=a+ray*(4.+4.*life)
        display.draw_line(a,b,Color(.02,.01,.03,ink.a*.6),4.,true)
        display.draw_line(a,b,ink,2.,true)
    if _combo>1 and not _final_hit:
        display.words("%d×"%_combo,centre+Vector2(18.,-7.),17,ink,true,true)
