extends RefCounted
## Unterhaltungen bestehender Passanten. Keine zusätzlichen Figuren, keine
## Wegpunkte. Die Straßensimulation behält Ziele und Bewegungsabläufe.
const Person=preload("res://street/leben_person.gd")
const Crowd=preload("res://street/leben.gd")
const Voices=preload("res://play/nachtleben_kiez_stimmen.gd")
const NAMES:=preload("res://play/nachtleben_rouge.gd").NAMES
enum {OFF, OVERHEARD, QUESTION, REPLY, LAST_WORD}
var game
var _rng:=RandomNumberGenerator.new()
var _deck: Array[int]=[]
var _last:=-1
var _until:={}
var _scan:=.0
var _state:=OFF
var active: bool:
    get: return _state!=OFF
var joined: bool:
    get: return _state>=QUESTION
var _actors: Array[Person]=[]
var _pose:=["",""]
var _scene: Dictionary
var _answer: Array
var _line:=""
var _speaker:=0
var _beat:=0
var _left:=.0
var _voice:=.0
var _lock:=.0
var _sight:=.0
var _close:=false
var _heard:=false
var _place:=-1
var _age:=.0
var _eyes:=[Vector3.INF,Vector3.INF]

func setup(app) -> void:
    game=app
    if app.manual:
        _rng.seed=1966
    else:
        _rng.randomize()

func _next() -> Dictionary:
    # Jeder Dialog kommt einmal dran, auch über Gebietswechsel hinweg.
    if _deck.is_empty():
        for i in Voices.SCENES.size():
            _deck.insert(_rng.randi_range(0,i),i)
        if _deck[-1]==_last:
            _deck.reverse()
    _last=_deck.pop_back()
    return Voices.SCENES[_last]

func _eligible(p: Person,at: Vector3) -> bool:
    if not is_instance_valid(p) or p.is_queued_for_deletion() or p.busy or p.eliminated or p.flee_time>0.:
        return false
    if not NAMES.has(p.person_id) or p==game.encounter.near or _until.get(p.uid,.0)>game.elapsed:
        return false
    if p.crossing>0. or p.motion.length_squared()>4. or p._bag or p.avatar.clip in Person.Phone.HOLD:
        return false
    if (game.leben.ways.cell(p.pos)&192)!=0 or not Crowd.quarter(p.pos):
        return false
    return absf(at.y-p.global_position.y)<.9 and at.distance_squared_to(p.global_position)>1.21

func _visible(p: Person) -> bool:
    var eye: Vector3=game.player.global_position+Vector3.UP*1.5
    var ray:=PhysicsRayQueryParameters3D.create(eye,p.global_position+Vector3.UP*1.38,1)
    return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _front() -> Vector3:
    return Vector3(sin(game.camera.yaw),.0,cos(game.camera.yaw))

func _find(at: Vector3) -> void:
    for uid in _until.keys():
        if _until[uid]<=game.elapsed:
            _until.erase(uid)
    var ahead:=_front()
    var best:=-INF
    var nearby: Array[Person]=[]
    for p: Person in game.leben.nearby(at,11.):
        if not _eligible(p,at) or ahead.dot(at.direction_to(p.global_position))<.08:
            continue
        for q in nearby:
            if (p.partner and p.partner!=q) or (q.partner and q.partner!=p) or p.person_id==q.person_id:
                continue
            var gap:=p.pos.distance_to(q.pos)
            if gap<.91 or gap>2.65 or not game.leben.ways.clear(p.pos,q.pos,5,false):
                continue
            var offset: Vector3=(p.global_position+q.global_position)*.5-at
            var score:=offset.normalized().dot(ahead)*5.-offset.length()-gap+(2. if p.partner else .0)
            if score>best and _visible(p) and _visible(q):
                best=score
                _actors.assign([p,q])
        nearby.append(p)
    if _actors.is_empty():
        return
    if _rng.randf()<.5:
        _actors.reverse()
    for actor in _actors:
        _until[actor.uid]=game.elapsed+115.
    _scene=_next()
    var mid:=(_actors[0].global_position+_actors[1].global_position)*.5
    _place=game.nav.nearest(mid,36.) if "nav" in game else -1
    _beat=0
    _heard=false
    _state=OVERHEARD
    _ambient()
    _sight=.0

func interlocutor() -> Person:
    if joined and _owns(0) and _owns(1):
        return _actors[_speaker]
    return null

func _owns(i: int) -> bool:
    if not is_instance_valid(_actors[i]):
        return false
    var p:=_actors[i]
    # Eine neue, kürzere Reaktion kann dieselbe Geste sein.
    return not p.is_queued_for_deletion() and not p.eliminated and not p.down \
        and p.flee_time<=.0 and p._event==_pose[i] and p._event_time>30.

func leave() -> void:
    for i in _actors.size():
        if is_instance_valid(_actors[i]) and not _actors[i].is_queued_for_deletion():
            if _actors[i].avatar.attention==_eyes[i]:
                _actors[i].avatar.attention=Vector3.INF
        if _owns(i):
            _actors[i].avatar.smile=.0
            _actors[i].release()
    _actors.clear()
    _state=OFF
    _scan=.0
    _close=false

func _finish() -> void:
    if _state==LAST_WORD and _answer[5] and _owns(0) and _owns(1):
        # Einer bleibt noch einen Moment stehen. Den anderen übernimmt sofort
        # wieder die Wegfindung, auch wenn beide vorher zusammen unterwegs waren.
        var stays:=_actors[_speaker]
        if stays.partner==_actors[1-_speaker]:
            game.leben.everyday.split(stays)
        for p in _actors:
            p.next_meet=24.
            p.rest=.0
        var away:=_actors[1-_speaker].global_position
        leave()
        stays.react("think",2.4,away)
    else:
        leave()
    _scan=_rng.randf_range(9.,19.)

func _say(index: int,words: String,clip: String) -> void:
    _age=.0
    _speaker=index
    _line=words
    _left=12. if _state==QUESTION else clampf(1.42+words.length()*.052,2.7,4.7)
    _voice=clampf(words.length()*.054,1.15,_left-.33)
    _lock=.24
    for i in 2:
        var p:=_actors[i]
        var target: Vector3=_actors[1-i].global_position
        if i==index and _state in [QUESTION,REPLY]:
            target=game.player.global_position
        _pose[i]=clip if i==index else ("arms_crossed" if clip=="angry" else "listen")
        p.react(_pose[i],60.,target)
        p.conversing=true
        p.avatar.speak=.68 if i==index else .0
        p.avatar.smile=.61 if _pose[i]=="laugh" else .0
        p.avatar.anger=.57 if _pose[i]=="angry" else .0
    _look()
    if clip=="angry" or clip=="laugh":
        # Nur ein Seitenblick, kein Anhalten unbeteiligter Fußgänger.
        for other: Person in game.leben.nearby(_actors[index].global_position,4.):
            if not other.busy and other.flee_time<=.0 and other.interest<=.0 and not other.partner:
                other.interest_at=_actors[index].pos
                other.interest=.91
                break

func _ambient() -> void:
    var local: Array=_scene.local
    var line: String=local[2] if _place==local[0] and _beat==local[1] else _scene.talk[_beat]
    _say(_beat%2,line,_scene.clips[_beat])

func _look() -> void:
    # Die zweite Person dreht sich erst nach der ersten zum Spieler. Bei
    # einer Antwort prüft sie dann den Gesichtsausdruck des Gegenübers.
    for i in 2:
        var actor:=_actors[i]
        var partner:=_actors[1-i]
        var at:=partner.global_position
        var eyes:=at+Vector3.UP*(partner.avatar.height*partner.avatar.scale.y-.13)
        var to_player:=_state==QUESTION and (i==_speaker or _age>.34)
        if _state==REPLY:
            to_player=_age<(.82 if i!=_speaker else 1.65)
        if to_player:
            at=game.player.global_position
            eyes=at+Vector3.UP*1.56
        if _pose[_speaker]=="text" and _age>.32:
            # Bei der Nachricht schauen beide auf dasselbe Display.
            var phone:=_actors[_speaker]
            if is_instance_valid(phone._phone) and phone._phone.visible:
                eyes=phone._phone.global_position
            else:
                eyes=phone.global_position+phone.global_basis*Vector3(.1,1.14,.34)
        if _state==OVERHEARD and actor.room.notice>.0:
            var guest: Vector3=game.player.global_position
            var toward:=Vector2(guest.x,guest.z)-actor.pos
            var chest:=Vector2(sin(actor.rotation.y),cos(actor.rotation.y))
            if chest.dot(toward.normalized())>-.13:
                eyes=guest+Vector3.UP*1.56
        actor._towards=Vector2(at.x,at.z)
        _eyes[i]=eyes
        actor.avatar.attention=eyes

func _listen() -> void:
    var p:=_actors[_speaker]
    p.avatar.speak=.0
    # Die Sprechclips öffnen den Mund auch ohne manuelles Sprachsignal.
    if _pose[_speaker] in ["talk","talk2","laugh"]:
        p.avatar.smile*=.48
        _pose[_speaker]="listen"
        p.react("listen",60.,_actors[1-_speaker].global_position)
        p.conversing=true
    if _pose[_speaker]=="angry":
        p.avatar.anger=.28

func _distance() -> float:
    var at: Vector3=game.player.global_position
    return at.distance_to((_actors[0].global_position+_actors[1].global_position)*.5)

func _facing() -> bool:
    var at: Vector3=game.player.global_position
    var mid:=(_actors[0].global_position+_actors[1].global_position)*.5
    return _front().dot(at.direction_to(mid))>.38

func _can_hear() -> bool:
    return game.hud._caption_left<=.0 and not game.funk.busy()

func tick(dt: float,free: bool,focused: bool) -> void:
    if not active:
        _scan-=dt
        if _scan<=.0 and free and not focused:
            _scan=.64
            var at: Vector3=game.player.global_position
            if Crowd.quarter(Vector2(at.x,at.z)) and _can_hear():
                _find(at)
        if not active:
            return
    if not free or not _owns(0) or not _owns(1) or (not joined and focused):
        _finish()
        return
    var distance:=_distance()
    if distance>(4.9 if joined else 12.5):
        _finish()
        return
    _sight-=dt
    if _sight<=.0:
        _sight=.22
        if not _visible(_actors[0]) or not _visible(_actors[1]):
            _finish()
            return
    _close=distance<=4.2 and _facing()
    _left-=dt
    _age+=dt
    _lock-=dt
    if _voice>.0:
        _voice-=dt
        if _voice<=.0:
            _listen()
    _look()
    if _age>.35:
        var witness:=_actors[1-_speaker]
        if _pose[_speaker]=="laugh":
            witness.avatar.smile=.32
        elif _pose[_speaker]=="angry":
            witness.avatar.anger=.23
    if _state==OVERHEARD and _beat==2 and _can_hear():
        _heard=true
    if _left>.0:
        return
    if _state==OVERHEARD and _beat<3:
        _beat+=1
        _ambient()
    elif _state==REPLY:
        _state=LAST_WORD
        _say(1-_speaker,_answer[4],"shrug" if _answer[5] else "talk2")
    else:
        _finish()

func key(k: Key,free: bool) -> bool:
    if not active or not free or not _owns(0) or not _owns(1):
        return false
    if not joined:
        if k!=KEY_8 or not _close or not _can_hear() or _distance()>4.2 or not _facing():
            return false
        if not _visible(_actors[0]) or not _visible(_actors[1]):
            return false
        _state=QUESTION
        _say(0,_scene.ask,"talk2")
        return true
    if k==KEY_E:
        _finish()
        return true
    if k not in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_7,KEY_8,KEY_B]:
        return false
    if _state==QUESTION and _lock<=.0 and k in [KEY_1,KEY_2,KEY_3] and (k!=KEY_3 or _heard):
        if _distance()>4.9 or not _visible(_actors[0]) or not _visible(_actors[1]):
            _finish()
            return true
        _answer=_scene.answers[k-KEY_1]
        _state=REPLY
        _say(_answer[1],_answer[3],_answer[2])
    return true

func draw(d) -> bool:
    if not active or not _owns(0) or not _owns(1) or (not joined and not _can_hear()):
        return false
    var actor:=_actors[_speaker]
    var tint: Color=d.AMBER if _speaker==0 else d.AQUA
    var label: String=NAMES[actor.person_id]
    var line:="„"+_line+"“"
    var keys:=""
    if _state==QUESTION:
        for i in (3 if _heard else 2):
            keys+="[%d]  %s     "%[i+1,_scene.answers[i][0]]
        keys+="[E]  Gehen"
    elif joined:
        keys="[E]  Gehen"
    elif _close:
        keys="[8]  Nachhaken" if _heard else "[8]  Einmischen"
    elif _distance()>4.2:
        keys="Zum Einmischen näher ran   ·   %d m"%ceili(_distance())
    else:
        keys="Zum Einmischen zu den beiden drehen"
    var indent: float=d.width(label,15,true)+16.
    var w: float=maxf(indent+d.width(line,16,true),d.width(keys,15,true))+34.
    var h:=43. if keys.is_empty() else 70.
    var pos:=Vector2((d.size.x-w)*.5,d.size.y*.754-h).round()
    d.draw_rect(Rect2(pos,Vector2(w,h)),Color("0b161de8"))
    d.words(label,pos+Vector2(17,27),15,tint,true)
    d.words(line,pos+Vector2(17+indent,27),16,d.LIGHT,true)
    if keys!="":
        d.words(keys,pos+Vector2(17,54),15,d.AQUA,true)
    if game.camera is Camera3D:
        var head:=actor.global_position+Vector3.UP*(actor.avatar.height+.17)
        if game.camera.is_position_in_frustum(head):
            var point: Vector2=game.camera.unproject_position(head)
            d.draw_circle(point,5.,d.INK)
            d.draw_circle(point,3.,tint)
    return joined
