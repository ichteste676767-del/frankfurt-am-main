extends RefCounted
## Brief, local witness performances. No second crowd, police report or
## damage event. Give up ownership as soon as another scene takes a person.
const Person=preload("res://street/leben_person.gd")
const Support=preload("res://play/nachtleben_folgen_hilfe.gd")
const Ways=preload("res://street/leben_wege.gd")
enum {HELP,CALL,FILM,RUN}
class Witness:
    var actor: Person
    var victim: Person
    var role: int
    var clip: String
    var left: float
    var car: bool
    var voice:=""
    var stamp: float
    var check:=.0
    var focus:=Vector3.ZERO

var _cast: Array[Witness]=[]
var _quiet:=.0
var _voices:=.0

func _live(p) -> bool:
    return is_instance_valid(p) and not p.is_queued_for_deletion() and p.visible

func _owns(w: Witness) -> bool:
    var p:=w.actor
    return _live(p) and not p.down and p.busy and p._event==w.clip and p.avatar._fade_start==w.stamp

func clear() -> void:
    for w in _cast:
        if _owns(w):
            w.actor.release()
    _cast.clear()
    _quiet=.0
    _voices=.0

func _see(p: Person,at: Vector3) -> bool:
    var eye:=p.global_position+Vector3.UP*1.44
    var ray:=PhysicsRayQueryParameters3D.create(eye,at,1)
    return p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _danger(game,at: Vector3) -> bool:
    if not game.fahren.active:
        return false
    var car=game.fahren.car
    var offset: Vector3=car.pose.affine_inverse()*at
    var path: float=car.speed*.72
    return absf(offset.y)<1.6 and absf(offset.x)<car.half_width+1.05 and \
        absf(offset.z-clampf(offset.z,minf(.0,path),maxf(.0,path)))<car.half_length+1.05

func _play(w: Witness,clip: String,span: float) -> void:
    var p:=w.actor
    w.clip=clip
    w.left=span
    p.react(clip,span+.34,w.focus)
    w.stamp=p.avatar._fade_start
    p.avatar.smile=.0
    p.avatar.fear=.86 if clip=="startle" else .45
    p.avatar.speak=.0
    if clip in ["crouch_talk","help_up"]:
        p.avatar.impact_pose=Support.new(p,w.victim)

func notice(game,victim: Person) -> void:
    if _quiet>.0 or _cast.size()>=5:
        return
    var at:=victim.global_position
    var roles: Dictionary={}
    for w in _cast:
        if _owns(w):
            roles[w.role]=true
    var radius:=14. if victim.eliminated else 11. if victim.down else 8.5
    var extra:=0
    for p: Person in game.leben.nearby(at,radius):
        if p==victim or not _live(p) or p.busy or p.eliminated or p.crossing>.0:
            continue
        if absf(p.global_position.y-at.y)>1.3:
            continue
        # The primary startle already sent the inner ring running. Only
        # reconsider people who just saw THIS incident, never other escapees.
        if p.flee_time>.0 and (p.alarm.distance_squared_to(victim.pos)>.25 or p.flee_time<2.48+.39*(p.uid%5)):
            continue
        if not _see(p,at+Vector3.UP*1.25):
            continue
        var distance:=p.pos.distance_to(victim.pos)
        var exposed: bool=_danger(game,p.global_position) or (game.leben.ways.cell(p.pos)&192)==Ways.ROAD
        if exposed or distance<1.38:
            if p.flee_time<=.0:
                p.flee(at,4.2)
            continue
        var role:=RUN
        if not p._bag:
            if victim.down and not roles.has(HELP) and distance<3.65:
                role=HELP
            elif not roles.has(CALL) and distance<10.:
                role=CALL
            elif victim.down and not victim.eliminated and not roles.has(FILM) and p.uid%3!=0:
                role=FILM
        if role==RUN and extra>=2:
            if victim.down and p.flee_time<=.0:
                p.flee(at,3.+.54*(p.uid%6))
            continue
        if p.partner:
            game.leben.everyday.split(p)
        game.leben.everyday.unreserve(p)
        p.route.clear()
        p.rest=.0
        p.next_meet=18.
        var w:=Witness.new()
        w.actor=p
        w.victim=victim
        w.role=role
        w.car=game.fahren.active
        w.focus=at
        _play(w,"startle",.48+.085*(p.uid%5)+distance*.035)
        _cast.append(w)
        roles[role]=true
        if role==RUN:
            extra+=1
        if _cast.size()>=5:
            break
    _quiet=.52

func _help(game,w: Witness) -> bool:
    var p:=w.actor
    var v:=w.victim
    if not v.down or _danger(game,v.global_position):
        return false
    w.focus=v.global_position
    var gap:=p.pos.distance_to(v.pos)
    if gap>4.5 or not _see(p,w.focus+Vector3.UP*.43):
        return false
    if v._event=="getup":
        if gap>1.55 or w.clip!="crouch_talk":
            return false
        var span:=maxf(.1,v.avatar.duration("getup")-v.avatar.elapsed)
        _play(w,"help_up",span)
        p.avatar.rate=p.avatar.duration("help_up")/span
        w.voice=""
    elif gap>1.18:
        if w.clip=="walk":
            return false
        var stop:=v.pos+v.pos.direction_to(p.pos)*.96
        if not game.leben.ways.clear(p.pos,stop,7,false):
            return false
        # Use Person's collision-checked action step, including separation
        # from other bodies. A blocked approach never snaps to the patient.
        var length:=p.pos.distance_to(stop)
        _play(w,"walk",length/1.28+.13)
        p._recoil=p.pos.direction_to(stop)
        p._retreat=length
    else:
        _play(w,"crouch_talk",8.2)
        p.avatar.speak=.55
        if w.car:
            w.voice="nb_gaff_w1" if p.avatar.model.info.female else "nb_gaff_m2"
    return true

func _next(game,w: Witness) -> bool:
    var p:=w.actor
    if w.clip in ["crouch_talk","help_up"]:
        return false
    if w.role==HELP:
        return _help(game,w)
    if w.clip!="startle":
        return false
    var suffix:="w" if p.avatar.model.info.female else "m"
    if w.role==CALL:
        _play(w,"phone",6.4)
        if not w.car or suffix=="m":
            w.voice="nb_ruf_"+suffix
    elif w.role==FILM:
        _play(w,"photo",4.8)
        w.voice="nb_film_"+suffix
    else:
        return false
    return true

func tick(game,dt: float) -> void:
    _quiet=maxf(.0,_quiet-dt)
    _voices=maxf(.0,_voices-dt)
    for i in range(_cast.size()-1,-1,-1):
        var w:=_cast[i]
        if not _owns(w):
            _cast.remove_at(i)
            continue
        var p:=w.actor
        w.left-=dt
        w.check-=dt
        var unsafe:=false
        if w.check<=.0:
            w.check=.12
            unsafe=_danger(game,p.global_position) or p.global_position.distance_squared_to(game.player.global_position)<1.65
            if w.role==HELP and w.clip!="startle" and _live(w.victim):
                unsafe=unsafe or _danger(game,w.victim.global_position)
        var finished:=not _live(w.victim)
        if not unsafe and not finished and w.role==HELP:
            if not w.victim.down:
                finished=true
            elif w.clip=="crouch_talk" and w.victim._event=="getup":
                finished=not _help(game,w)
        if unsafe or finished or (w.left<=.0 and not _next(game,w)):
            _cast.remove_at(i)
            if unsafe or w.role==RUN:
                p.flee(game.player.global_position if unsafe else w.focus,4.5+.43*(p.uid%5))
            else:
                p.release()
                p.interest_at=Vector2(w.focus.x,w.focus.z)
                p.interest=2.2
                p.next_look=2.5
            continue
        if w.clip=="photo":
            p._towards=w.victim.pos
        if w.voice!="" and _voices<=.0 and w.left>1.65 and not game.funk.busy() and game.hud._caption_left<=.0 \
            and game.ordnung.arrest_progress()==.0 and p.global_position.distance_squared_to(game.player.global_position)<100.:
            if game.say_line(w.voice,1):
                p.avatar.speak=.68
                _voices=6.
            w.voice=""
