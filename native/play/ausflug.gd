extends Node3D
## A continuous journey. The player's capsule is exchanged for a walking
## boundary in the frame of the deck only while the gangway is reserved.
const Line=preload("res://river/ausflug.gd")
const Company=preload("res://river/ausflug_leute.gd")
const View=preload("res://play/ausflug_blick.gd")
const Player=preload("res://play/player.gd")
const Follow=preload("res://play/camera.gd")
const Support=preload("res://humans/standfuss.gd")
const Shoes=preload("res://world/tram_schuhe.gd")
enum Stage { BOARD, CROSSING, BERTH, ALIGHT }
const CENTRE:=Vector3(.0,Line.FLOOR,.0)
const CHAIR:=Vector3(1.511,.0,2.735)
const APPROACH:=Vector3(.46,.0,2.735)
const DEPARTURE:=1.68
const GATE_TIME:=.817
var game
var player: Player
var cam: Follow
var line:=Line.new()
var crew:=Company.new()
var lens:=View.new()
var sound:=preload("res://river/ausflug_klang.gd").new()
var active:=false
var requested:=false
var stage:=Stage.BERTH
var feet:=CENTRE
var _speed:=Vector3.ZERO
var _ramp:=Vector3.ZERO
var _start:=Vector3.ZERO
var _end:=Vector3.ZERO
var _approach:=.0
var _time:=.0
var _duration:=.0
var _stay:=.0
var _axis:=.0
var _stride:=.0
var _shoe:=0
var _waiting:=.0
var _dock_pending:=false
var _before_actor:=Vector3.ZERO
var _street_feet: Support
var _anchors:=preload("res://play/ausflug_tritt.gd").new()
var _sitting:=.0
var _seat_wanted:=false
var _seat_exit:=false
var _greeted:=false

func setup(app) -> void:
    game=app
    player=game.player
    cam=game.camera
    add_child(line)
    line.setup(game)
    line.ship.add_child(crew)
    crew.setup(line)
    app.departing.connect(leave)
    app.arrived.connect(_arrived)

func _arrived() -> void:
    if active:
        return
    line.locate(player.global_position,true)

func near_door() -> bool:
    if active or player.state!="foot" or game.club.in_club or game.lens_scope.engaged or game.fahren.active or game.boot.active or game.tramfahrt.active or game.sprueche.active:
        return false
    var p:=player.global_position
    var i:=line.nearest(p)
    var q:=line.quays[i]
    if q.position.distance_squared_to(p)>118.:
        return false
    var local:=q.to_local(p)
    var width:=1.597 if local.z<-.83 else (.778 if local.z<7.6 else 1.587)
    if absf(local.x)>width or local.z< -3.48 or local.z>Line.END+.23:
        return false
    return absf(local.y-Line.ramp_height(local.z))<.292 and absf(player.velocity.y)<1.17 and not player._takeoff

func _board() -> void:
    line.locate(player.global_position,true)
    line.embark()
    sound.bind(game.klang.mix)
    game.streit.stow()
    game.encounter.cancel()
    game._use=false
    game._jump=false
    active=true
    requested=false
    stage=Stage.BOARD
    _stay=.0
    _seat_wanted=false
    _seat_exit=false
    _greeted=false
    _sitting=.0
    _dock_pending=false
    _waiting=.0
    _stride=.0
    _speed=Vector3.ZERO
    _time=.0
    _axis=View.yaw(line.hull.basis.z)
    _ramp=line.quays[line.pier].to_local(player.global_position)
    _start=_ramp
    _end=line.quays[line.pier].to_local(line.hull.to_global(CENTRE))
    _duration=maxf(1.61,(_start.distance_to(_end)+.28)/1.82)
    feet=CENTRE
    lens.start(cam,line,player)
    player.collider.disabled=true
    player.state="ausflug"
    player.state_time=.0
    player.velocity=Vector3.ZERO
    player.pace=.0
    player.social_lock=.0
    player.view_yaw=INF
    var actor:=player.avatar
    _before_actor=actor.position
    actor.lock_pose=false
    actor.water_blend=.0
    actor.jump_weight=.0
    actor.lean=.0
    actor.body_motion.ready=false
    Shoes.prepare(actor)
    _street_feet=actor.stand
    if _street_feet:
        actor.stand=_anchors
    if actor.hold:
        actor.hold.reset()
    if actor.stand:
        actor.stand.clear()
    crew.greet()
    var stop: String=Line.STOPS[1-line.pier]
    _subtitle("Mira · MS Pauline","Gude! Komm an Bord. Nächster Halt ist "+stop+".")

func _subtitle(who: String,words: String,passenger:=false) -> void:
    if game.hide_hud or game.hud._caption_left>.0:
        return
    game.hud.caption(who,words,3.54)
    crew.speak(2.78,passenger)

func _clear_landing() -> Vector3:
    var q:=line.quays[line.pier]
    var space:=get_world_3d().direct_space_state
    var query:=PhysicsShapeQueryParameters3D.new()
    query.collision_mask=1|4
    query.exclude=[player.get_rid()]
    query.shape=player.collider.shape
    # Stay in the central lane between the name board and bollard. Leave
    # room for pedestrians expected to cross the top of the ramp.
    var best:=Vector3.INF
    var score:=-INF
    for z: float in [-2.26,-1.62,-2.969,-3.425,-1.19]:
        for x: float in [.0,.46,-.46]:
            var p:=q.to_global(Vector3(x,.0,z))
            var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.43,p-Vector3.UP*.26,1)
            var hit:=space.intersect_ray(ray)
            if hit.is_empty() or hit.normal.y<.85:
                continue
            p.y=hit.position.y+.012
            query.transform=Transform3D(Basis.IDENTITY,p+player.collider.position)
            if not space.intersect_shape(query,1).is_empty():
                continue
            var free:=1.31
            var at:=Vector2(p.x,p.z)
            for person in game.leben.people:
                free=minf(free,at.distance_to(person.pos+person.motion*.36))
            var value:=free-.09*absf(z+2.26)-.17*absf(x)
            if value>score:
                score=value
                best=q.to_local(p)
            if score>1.16:
                return best
    return best

func _alight() -> void:
    _end=_clear_landing()
    if not _end.is_finite():
        _waiting=.5
        game.hud.notice("Einen Moment, der Anleger ist belegt.",1.8)
        return
    requested=false
    _time=.0
    _speed=Vector3.ZERO
    _start=feet
    # Walk back down the centre aisle, then turn into the open gangway.
    _approach=(absf(_start.x)+absf(_start.z))/1.61
    _ramp=line.quays[line.pier].to_local(line.hull.to_global(CENTRE))
    _duration=_approach+(_ramp.distance_to(_end)+.28)/1.814
    _dock_pending=false
    stage=Stage.ALIGHT
    lens.crossing()

func leave() -> void:
    if active:
        _release(false)

func _release(landing: bool) -> void:
    active=false
    requested=false
    _dock_pending=false
    stage=Stage.BERTH
    _seat_wanted=false
    _sitting=.0
    var actor:=player.avatar
    actor.position=_before_actor
    actor.basis=Basis(Vector3.UP,player.yaw)
    actor.lean=.0
    actor.look_yaw=.0
    actor.look_pitch=.0
    actor.lock_pose=false
    actor.body_motion.ready=false
    actor.play("stand",.18)
    if actor.stand==_anchors:
        actor.stand=_street_feet
    _street_feet=null
    if actor.stand:
        actor.stand.clear()
    if actor.hold:
        actor.hold.reset()
    player.collider.disabled=false
    player.state="foot"
    player.state_time=.0
    player.velocity=Vector3.ZERO
    player.pace=.0
    player._jump_buffer=.0
    player._landing=.0
    player._since_air=.0
    player._takeoff=false
    player._steering=.0
    player._tread=.0
    player.social_lock=.0
    if landing:
        player.saved_ground=player.global_position
        player.velocity=Vector3.DOWN*.31
        player._was_grounded=true
        # The landing is on dry ground, even though navigation was updated
        # over the Main during the last part of the gangway walk.
        game.nav._time=.0
    lens.release(landing)
    sound.clear()
    line.leave()

func key(k: Key) -> bool:
    if not active:
        if k not in [KEY_E,KEY_F] or not near_door():
            return false
        _board()
        return true
    match k:
        KEY_E,KEY_F:
            if stage==Stage.ALIGHT:
                return true
            requested=not requested
            if line.underway and requested:
                line.brake=false
            if requested and not line.underway:
                _seat_wanted=false
        KEY_V,KEY_C:
            if stage in [Stage.CROSSING,Stage.BERTH]:
                lens.mode(k)
                lens.deck(.0,Vector2.ZERO,.0,_sitting,crew.people,true)
                cam.reset_physics_interpolation()
        KEY_I:
            if stage in [Stage.CROSSING,Stage.BERTH] and not _dock_pending:
                _seat_wanted=not _seat_wanted
        KEY_SPACE:
            if stage==Stage.BERTH and not requested:
                _schedule()
            elif line.underway and (line.brake or line.remaining()>14.):
                line.brake=not line.brake
        KEY_H,KEY_TAB,KEY_Y,KEY_Z,KEY_K:
            return false
    return true

func _schedule() -> void:
    stage=Stage.CROSSING
    _time=.0
    _stay=DEPARTURE
    if not requested:
        sound.chime(line,true)

func _helm(dt: float) -> void:
    if stage==Stage.BOARD:
        line.gate(minf(1.,line.opened+dt/GATE_TIME))
    elif stage==Stage.CROSSING and not line.underway:
        if requested:
            stage=Stage.BERTH
            _stay=.0
        else:
            _stay=maxf(.0,_stay-dt)
            line.gate(clampf(_stay/GATE_TIME,.0,1.))
            if _stay<=.0:
                line.depart()
    if stage==Stage.BERTH:
        _waiting=maxf(.0,_waiting-dt)
        line.gate(minf(1.,line.opened+dt/GATE_TIME))
        _dock_pending=requested and line.opened>=1.
        if _dock_pending:
            _seat_wanted=false
            if _sitting<=.0 and _waiting<=.0:
                _alight()

func step(dt: float,move:=Vector2.ZERO) -> void:
    if dt<=.0:
        return
    if not active:
        # Keep the docked ship alive in the district and inexpensive when
        # elsewhere in the city, without advancing it while paused.
        if not line.tick(dt,false,player.global_position):
            crew.hide_all()
            return
        crew.update(dt,cam.global_position,player.avatar.eyes_world(),false)
        crew.settle_shadows()
        return
    _time+=dt
    player.state_time+=dt
    _helm(dt)
    var crossing:=line.underway
    line.tick(dt,true,player.global_position)
    if crossing and not line.underway:
        stage=Stage.BERTH
        _time=.0
        _stay=.0
        crew.greet()
        sound.chime(line,false)
    sound.tick(line,cam.global_position,dt)
    var next:=View.yaw(line.hull.basis.z)
    var turn:=wrapf(next-_axis,-PI,PI)
    _axis=next
    player.yaw+=turn
    var old:=player.global_position
    var last:=feet
    var entering:=stage==Stage.BOARD
    var on_deck:=stage==Stage.CROSSING or stage==Stage.BERTH
    var v: Vector3
    if on_deck:
        _walk(dt,move)
        player.global_position=line.ship.to_global(feet)
        v=line.ship.global_basis*(feet-last)/dt
    else:
        _cross(entering)
        v=(player.global_position-old)/dt
    player.velocity=(player.global_position-old)/dt
    _pose(dt,v,on_deck,turn)
    crew.update(dt,cam.global_position,player.avatar.eyes_world(),true)
    if on_deck or _ramp.z>Line.END:
        crew.shadow(player.avatar)
    crew.settle_shadows()
    if on_deck:
        lens.deck(dt,move,turn,_sitting,crew.people)
    else:
        lens.gangway(dt,entering,_ramp.z,_time/_duration)
        if _time>=_duration:
            if entering:
                feet=CENTRE
                _schedule()
            else:
                _release(true)

static func _ease(t: float) -> float:
    var s:=clampf(t,.0,1.)
    const R:=.073
    if s<R:
        return s*s/(2.*R*(1.-R))
    if s>1.-R:
        return 1.-(1.-s)*(1.-s)/(2.*R*(1.-R))
    return (s-R*.5)/(1.-R)

func _cross(entering: bool) -> void:
    var q:=line.quays[line.pier]
    var centre:=q.to_local(line.hull.to_global(CENTRE))
    if not entering and _time<_approach:
        var metres:=_time*1.61
        feet.x=move_toward(_start.x,.0,metres)
        feet.z=move_toward(_start.z,.0,maxf(.0,metres-absf(_start.x)))
        feet.y=Line.floor_height(feet.z)
        player.global_position=line.ship.to_global(feet)
        _ramp=centre
        return
    var origin:=_start if entering else centre
    var stretch:=_duration if entering else _duration-_approach
    var progress:=_ease((_time-(.0 if entering else _approach))/stretch)
    _ramp=origin.lerp(_end,progress)
    if entering:
        var reach:=clampf(maxf(.491,-origin.z+.045),.491,2.71)
        _ramp.x=origin.x*(1.-smoothstep(.0,reach,_ramp.z-origin.z))
    else:
        _ramp.x=_end.x*smoothstep(.35,absf(_end.z),-_ramp.z)
    var local:=_ramp
    local.y=Line.ramp_height(local.z)
    if entering:
        var lift:=_start.y-Line.ramp_height(_start.z)
        local.y+=lift*(1.-smoothstep(.0,.56,_ramp.z-_start.z))
    else:
        local.y=lerpf(local.y,_end.y,smoothstep(.25,absf(_end.z),-_ramp.z))
    var shore:=q.to_global(local)
    var aboard:=line.hull.to_local(shore)
    aboard.y=Line.FLOOR
    var ship:=line.ship.to_global(aboard)
    player.global_position=shore.lerp(ship,smoothstep(Line.END-.21,Line.END+.44,local.z))
    feet=aboard

static func _width(z: float) -> float:
    # Rounded shoulders on the two pairs of benches leave a centre aisle.
    # The forward guard closes the bow ahead of the winch and mooring line.
    var t:=absf(z-2.735)
    var aisle:=lerpf(.47,1.778,smoothstep(.78,1.343,t))
    var bow:=1.778-2.2*pow(maxf(.0,z/7.9),3.85)
    return minf(aisle,bow)

func _walk(dt: float,move: Vector2) -> void:
    if move.length_squared()>.102 and _seat_wanted:
        _seat_wanted=false
    if _sitting>.0 or _seat_wanted:
        _seat(dt)
        return
    var intent:=line.ship.global_basis.inverse()*cam.movement(move)
    intent.y=.0
    _speed=_speed.move_toward(intent*1.94,dt*(6.78 if move.is_zero_approx() else 5.37))
    var target:=feet+_speed*dt
    target.z=clampf(target.z,-.995,5.824)
    var margin:=_width(target.z)
    if absf(target.x)>margin:
        if absf(feet.x)>margin+.002:
            target.z=feet.z
            margin=_width(target.z)
        target.x=clampf(target.x,-margin,margin)
    feet=Vector3(target.x,Line.floor_height(target.z),target.z)

func _seat(dt: float) -> void:
    _speed=Vector3.ZERO
    if _seat_wanted and _sitting<=.0:
        var target:=Vector2(.0,CHAIR.z)
        if absf(feet.x)>.381 and absf(feet.z-CHAIR.z)>.043:
            target.y=feet.z
        if absf(feet.z-CHAIR.z)<.043:
            target.x=APPROACH.x
        var next:=Vector2(feet.x,feet.z).move_toward(target,dt*1.49)
        feet=Vector3(next.x,Line.floor_height(next.y),next.y)
        if next.distance_squared_to(Vector2(APPROACH.x,APPROACH.z))>.0001:
            return
    _sitting=clampf(_sitting+dt*(.732 if _seat_wanted else -.802),.0,1.)
    if _sitting>=1. and not _greeted:
        _greeted=true
        var remark:="Die beste Bank in Frankfurt, oder?"
        if line.fleet._climate.x>.51:
            remark="Auf dem Hinweg war die Bank noch trocken."
        elif line.fleet._climate.y<.14:
            remark="Im Dunkeln gefällt mir die Stadt vom Wasser aus am besten."
        _subtitle("Lale",remark,true)
    var amount:=smoothstep(.075,.96,_sitting)
    feet=APPROACH.lerp(CHAIR,amount)
    feet.y=Line.floor_height(feet.z)

func _pose(dt: float,velocity: Vector3,on_deck: bool,turn: float) -> void:
    var v:=Vector3(velocity.x,.0,velocity.z)
    var speed:=v.length()
    var walking:=speed>.112 and _sitting<=.0
    var outside:=lens.view==View.View.FILM
    var gaze:=_axis if outside else cam.yaw
    if not on_deck:
        var axis:=line.quays[line.pier].basis.z
        gaze=View.yaw(axis if stage==Stage.BOARD else -axis)
    var direction:=View.yaw(v) if walking else gaze
    if _sitting>.0:
        direction=_axis-PI*.5
    elif stage==Stage.BOARD:
        direction=lerp_angle(direction,_axis,smoothstep(_duration-.812,_duration-.075,_time))
    var old:=player.yaw
    if _sitting>.0 or walking or absf(wrapf(direction-old,-PI,PI))>1.076 or not on_deck:
        player.turn_to(direction,dt,7.64 if walking else 4.93)
    player.pace=speed if walking else .0
    var h:=player.avatar
    h.position=_before_actor
    var basis:=Basis(Vector3.UP,player.yaw)
    var level:=line.ship.global_basis*line.hull.basis.transposed()
    h.basis=level*basis if on_deck or _ramp.z>Line.END else basis
    h.look_yaw=.0 if outside else clampf(wrapf(gaze-player.yaw,-PI,PI),-.813,.813)
    h.look_pitch=.0 if outside else cam.pitch*.51
    h.lean=clampf(-line._accel*.031+line._trim.z*.72+turn*.177,-.078,.078)
    h.lock_pose=false
    if _sitting>.0:
        if _sitting>=1.:
            h.play("sit",.18,.87)
            _seat_exit=true
        else:
            var exit:=not _seat_wanted and _seat_exit
            h.play("stand_up" if exit else "sit_down",.167)
            h.lock_pose=true
            h.elapsed=(.112+.628*(1.-_sitting) if exit else .706*_sitting)*h.duration()
    else:
        _seat_exit=false
        var clip:=("quickwalk" if speed>1.337 else "walk") if walking else "stand"
        var rate:=clampf(speed/maxf(.25,h.natural_speed(clip)),.51,1.433) if walking else .94
        h.play(clip,.156,rate)
    var local:=basis.transposed()*v if walking else Vector3.ZERO
    h.locomotion(dt,local,wrapf(player.yaw-old,-PI,PI)/dt,local,walking)
    h.body_motion.ready=false
    _anchors.deck(on_deck or _ramp.z>Line.END,line.ship.global_transform)
    h.advance(dt)
    if _sitting>.0:
        var t:=smoothstep(.014,.847,_sitting)
        var at:=line.ship.to_local(h.joint("Hips"))
        var seat:=Vector3(CHAIR.x-.046,feet.y+.571,CHAIR.z)
        var hips:=Vector3(lerpf(APPROACH.x,seat.x,t),at.y,CHAIR.z)
        hips.y=lerpf(at.y,seat.y,smoothstep(.46,.79,_sitting))
        h.position+=line.ship.global_basis*(hips-at)*smoothstep(.0,.204,_sitting)
        Shoes.ground(h,-h.position.y,smoothstep(.136,.51,_sitting))
    elif not on_deck and _ramp.z>-.52 and _ramp.z<Line.SLOPE+.51:
        _ramp_contact()
    if walking:
        _stride+=speed*dt
        if _stride>.724:
            _stride-=.724
            _shoe=(_shoe+1)%5
            var mix=game.klang.mix
            if mix and mix.sounds.has("steg0"):
                mix.play("steg"+str(_shoe),.096,.956+.018*_shoe)

func _ramp_contact() -> void:
    var h:=player.avatar
    if not h.hold:
        return
    var frame:=line.quays[line.pier].global_transform.affine_inverse()*h.global_transform
    for side in 2:
        var heel:=frame*h.hold.heel_at(h.matrices,side)
        var toe:=frame*h.hold.toe_at(h.matrices,side)
        var floor_y:=maxf(Line.ramp_height(heel.z),Line.ramp_height(toe.z))
        var shift:=clampf(floor_y-Line.ramp_height(_ramp.z),-.107,.174)
        var first: int=h.slots.LeftUpLeg if side==0 else h.slots.RightUpLeg
        Support._place(h.matrices,first,Vector3.UP*shift)
        for j in range(first,first+4):
            RenderingServer.skeleton_bone_set_transform(h.skeleton,j,h.matrices[j]*h.model.inverse[j])

func draw(d) -> void:
    if not active:
        return
    var boarding:=stage==Stage.BOARD
    var berth:=stage==Stage.BERTH
    var disembark:=stage==Stage.ALIGHT
    var stop: String=Line.STOPS[line.pier if berth or disembark else 1-line.pier]
    var action:="Ausstieg merken" if not requested else "Ausstieg aufheben"
    if boarding: action="Einsteigen" if not requested else "Wieder aussteigen"
    elif berth: action="Aussteigen"
    elif disembark: action="Landgang"
    elif line.brake: action="Fotohalt" if line.speed<.08 else "Abbremsen"
    elif not line.underway: action="Leinen los"
    var w:=maxf(246.,d.width(stop,17,true)+117.)
    var p:=Vector2(d.size.x*.974-w,d.size.y*.955-81.)
    var ink: Color=d.AMBER if requested or berth else d.AQUA
    d.draw_rect(Rect2(p,Vector2(w,81.)),d.INK)
    d.draw_rect(Rect2(p+Vector2(12.,10.),Vector2(55.,24.)),Color("10615f"))
    d.words("MAIN",p+Vector2(19.,28.),14,d.LIGHT,true)
    d.words(stop,p+Vector2(78.,28.),17,d.LIGHT,true)
    var at:=p+Vector2(12.,59.)
    if not boarding and not disembark and not line.brake and (_stay<=.0 or requested):
        at.x+=d._key("E",at,ink)+9.
    d.words(action,at,14,ink,true)
    if line.underway:
        var metres:="%d m"%ceili(line.remaining())
        d.words(metres,p+Vector2(w-12.-d.width(metres,13),59.),13,d.LIGHT)
        d.draw_rect(Rect2(p+Vector2(0.,78.),Vector2(w*line.station/line.legs[line.pier].length,3.)),ink)
    if boarding or disembark or d._caption_left>.0:
        return
    var left: float=d.size.x*.026+224.
    var space: float=p.x-left-33.
    var compact:=space<557.
    var options: Array=[]
    if berth or line.underway and (line.brake or line.remaining()>14.):
        var cue:="Weiter" if line.brake else "Halt"
        if not compact:
            cue="Weiterfahren" if line.brake else "Fotohalt"
        options.append(["Leertaste","Ablegen" if berth else cue])
    var back:="Deck" if compact else "Schulter"
    options.append(["C",back if lens.view==View.View.FILM else ("Film" if compact else "Filmfahrt")])
    options.append(["I","Aufstehen" if _seat_wanted else ("Sitzen" if compact else "Hinsetzen")])
    options.append(["V",back if lens.view==View.View.EYES else "Augenhöhe"])
    var used:=-24.
    for i in options.size():
        var row: Array=options[i]
        var width: float=maxf(24.,d.width(row[0],13,true)+14.)+33.+d.width(row[1],15)
        if used+width>space:
            options.resize(i)
            break
        used+=width
    if not options.is_empty():
        left+=roundf(.5*(space-used))+8.
        var base:=roundf(d.size.y*.955-13.)
        d.draw_rect(Rect2(left-12.,base-26.,used+24.,39.),Color(d.INK,.87))
        d._legend(options,left,base)
