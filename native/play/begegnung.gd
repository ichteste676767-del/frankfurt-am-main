extends RefCounted
## A short, interruptible encounter. The player retains camera and motion
## control. Paired walkers keep their route, incomplete routes are never
## presented as walking directions.
const Person=preload("res://street/leben_person.gd")
const Ways=preload("res://street/leben_wege.gd")
const HELLO:=["Gude!","Ei, hallo!","Na, alles gut?","Grüß dich!","Servus.","Gude, wie geht’s?"]
var game
var near: Person
var speaking: Person
var repeat: Dictionary={}
var remaining:=.0
var answer:=""
var _line:=""
var _latency:=.0
var pending:=.0
var cooldown:=.0
var _can_ask:=false
var _flirt:=false
var _speaker:=""
var _reaction:=""
var _teased: Dictionary={}
const SECOND_LOOK:={
    "vivien":"Ich mag’s direkt. Willst du mit mir flirten oder endlich tanzen? Im Rouge läuft beides.",
    "katja":"Den Blick kenn ich. Erst was trinken, dann knutschen? Heute entscheide ich nach dem ersten Song.",
    "aylin":"Mich gibt’s nicht auf der Getränkekarte. Aber wenn du dich traust, zeig mir deinen Hüftschwung.",
    "bianca":"Ich bin im Rouge auf der Bühne. Nach der Show entscheide ich, wer mich nach Hause begleitet.",
    "greta":"Mir ist egal, wie dick dein Konto ist. Bring mich zum Lachen und wir reden über Frühstück.",
    "naomi":"Sag mir lieber ins Ohr, was du willst. Hier hört doch die halbe Taunusstraße mit."
}
var _recommendation:=-1
const LOCAL_TIPS:={
    0:"Am Römer kannst du draußen sitzen. Gleich vor den Fachwerkhäusern.",
    1:"Geh zum Eisernen Steg. Von da siehst du die ganze Skyline.",
    2:"Zum Hühnermarkt geht’s durch die kleinen Gassen hinterm Römer.",
    3:"Auf der Zeil, bei der großen Glasfront. Da ist immer was los.",
    4:"An der Hauptwache kommst du unten durch die Passage.",
    5:"Von der Alten Brücke aus siehst du die Maininsel richtig gut.",
    7:"Bei Mara am Römer gibt’s Frankfurter Kranz. Den musst du probieren.",
    8:"Durst? Beim Mainkauf auf der Zeil gibt’s kalte Apfelschorle.",
    9:"Das Cabaret Rouge? In der Taunusstraße im Bahnhofsviertel. Achte auf das rote Licht."
}
var _scan:=.0
var _focus:=CameraAttributesPractical.new()
var _amount:=.0

func setup(owner_) -> void:
    game=owner_
    game.departing.connect(cancel)
    game.camera.attributes=_focus
    _focus.dof_blur_far_enabled=false
    _focus.dof_blur_near_enabled=false
    _focus.dof_blur_amount=.0

func focus(dt: float,actor: Node3D,shop:=false) -> void:
    # Far blur is limited to close conversations. Measure eye depth along
    # the lens axis. Neither motion, menus nor normal street views are blurred.
    var can: bool=game.optik.style!=0 and game.quality>0 and not game.lens_scope.engaged
    var c: Camera3D=game.camera
    var strength:=.0
    if can and is_instance_valid(actor) and (shop or game.player.pace<.47):
        var eyes: Vector3=actor.global_position+Vector3.UP*1.57 if shop else actor.avatar.joint("Head")+Vector3.UP*.061
        var depth: float=(eyes-c.global_position).dot(-c.global_basis.z)
        var end:=2.86 if shop or game.camera.mode==2 else 3.78
        if depth>.57 and depth<end and eyes.distance_to(c.global_position)<depth*1.27:
            _focus.dof_blur_far_distance=depth+.356
            _focus.dof_blur_far_transition=1.96 if shop else 4.9
            strength=(.076 if shop else .047)*(1.-smoothstep(end-1.,end,depth))
    if strength<=.0 and _amount<=.0:
        return
    _amount=lerpf(_amount,strength,1.-exp(-dt*(6.9 if strength>_amount else 13.4)))
    if _amount<.001:
        _amount=.0
    _focus.dof_blur_amount=_amount
    _focus.dof_blur_far_enabled=_amount>.001

func cancel() -> void:
    game.camera.conversation(Vector3.INF)
    if is_instance_valid(speaking):
        speaking.avatar.attention=Vector3.INF
        speaking.avatar.voice_time()
    if is_instance_valid(speaking) and speaking.busy and speaking._event in ["nod","wave","talk2","listen","shrug","laugh"]:
        speaking.release()
    near=null
    speaking=null
    remaining=.0
    pending=.0
    _can_ask=false
    _flirt=false
    _speaker=""
    _reaction=""
    game.funk.stop_line(_line)
    _line=""
    _scan=.0
    _amount=.0
    _focus.dof_blur_far_enabled=false
    _focus.dof_blur_amount=.0

func _visible(person: Person) -> bool:
    if not is_instance_valid(person) or person.is_queued_for_deletion() or person.busy or person.flee_time>.0 or person.crossing>.0:
        return false
    if person.avatar.clip in Person.Phone.HOLD or person.follows or person.style=="sport" and person.motion.length()>2.:
        return false
    var p: Vector3=game.player.global_position
    var q:=person.global_position
    var range_:=q.distance_squared_to(p)
    if range_>2.42*2.42 or absf(q.y-p.y)>.62 or range_<.38:
        return false
    var direction:=Vector3(sin(game.camera.yaw),0.,cos(game.camera.yaw))
    if direction.dot(p.direction_to(q))<.72:
        return false
    var head:=q+Vector3.UP*(person.avatar.height-.18)
    var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.48,head,1)
    return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _answer(who: Person) -> String:
    var nav=game.nav
    if nav.mark.is_finite():
        if nav.mark.y>100.:
            return "Zur Aussicht? Der Aufzug ist im Stadtplan unter Main Tower."
        var steps: PackedVector2Array=nav.ask_way(game.leben.ways)
        if steps.size()<2:
            return "Da kenn ich mich leider nicht aus."
        var v:=steps[mini(1,steps.size()-1)]-steps[0]
        for q in steps:
            v=q-steps[0]
            if v.length()>6.:
                break
        var ahead:=Vector2(sin(game.camera.yaw),cos(game.camera.yaw))
        var offset:=ahead.angle_to(v)
        var side: String="rechts" if offset>.0 else "links"
        if absf(offset)<.48:
            return "Erst mal geradeaus. Ich zeig’s dir auf der Karte."
        if absf(offset)>2.58:
            return "Dreh dich mal um. Da hinten geht’s lang."
        return "Hier "+side+" halten. Schau, hier auf deiner Karte."
    if repeat.has(who.uid):
        return "Wir haben uns doch eben schon gesehen!"
    if game.city.weather.rain>.42:
        return "Was ein Wetter! Komm gut heim." if who.uid%2 else "Ich hab gehofft, das zieht schneller vorbei."
    var hour: float=game.city.weather.hours
    if hour<9. and hour>4.:
        return "Morsche! Auch schon unterwegs?"
    if hour>21. or hour<=4.:
        return "Guten Abend. Mach’s gut!"
    return HELLO[absi(who.uid*7+int(hour))%HELLO.size()]

func _tip(who: Person) -> String:
    var hour: float=game.city.weather.hours
    var places: Array
    if game.city.weather.rain>.18:
        places=[4,7,8]
    elif hour>=19. or hour<5.:
        places=[9,1,5,9]
    elif hour<11.:
        places=[7,2,1]
    elif who.style=="sport" or game.player.stamina<.63:
        places=[8,1,5]
    else:
        places=[3,2,7,1,4,0]
    var nav=game.nav
    for i in places.size():
        var index: int=places[(i+who.uid)%places.size()]
        var target: Vector3=nav.point(index)
        if target.distance_squared_to(nav.here)<40.*40. or index==_recommendation and i==0:
            continue
        nav.set_pin(target,nav.PLACES[index][0],false)
        if nav.ask_way(game.leben.ways).size()>=2:
            nav.index=index
            _recommendation=index
            return LOCAL_TIPS[index]
    nav.set_pin(Vector3.INF,"")
    return "Hier bin ich selbst zum ersten Mal."

func _offer_label() -> String:
    return "Weiterflirten" if _flirt else "Nach einem Tipp fragen"

func _offer() -> bool:
    if not _can_ask or not is_instance_valid(speaking) or not speaking.busy or speaking.down:
        return false
    if pending>.0 or remaining<=.0 or game.nav.mark.is_finite() or game.player.pace>=.77:
        return false
    return game.prompt in ["",_offer_label()] and speaking.global_position.distance_squared_to(game.player.global_position)<7.84

func use(greet:=true) -> bool:
    if game.sprueche.active:
        return false
    if _offer():
        _can_ask=false
        game.funk.stop_line(_line)
        _line=""
        if _flirt:
            answer=SECOND_LOOK[_speaker]
            _reaction="laugh" if _speaker in ["katja","greta"] else "talk2"
            _flirt=false
        else:
            answer=_tip(speaking)
        pending=.37
        remaining=4.57
        cooldown=remaining+.68
        speaking.react("listen",remaining+.2,game.player.global_position)
        speaking.avatar.speak=.0
        return true
    if not is_instance_valid(near) or not _visible(near) or cooldown>.0:
        return false
    var who:=near
    near=null
    speaking=who
    var at: Vector3=game.player.global_position
    _can_ask=greet and not game.nav.mark.is_finite()
    _flirt=false
    _reaction=""
    _speaker=game.sprueche.night_role(who) if not game.nav.mark.is_finite() else ""
    remaining=3.68 if not _can_ask else 3.34
    cooldown=remaining+.68
    answer=_answer(who) if greet else ""
    _line=""
    if _can_ask:
        _line=game.sprueche.greeting(who,repeat.has(who.uid))
        var recorded: String=game.funk.text_for(_line)
        if recorded!="":
            answer=recorded
    pending=.31+minf(.42,who.motion.length()*.13)
    if repeat.size()>=48:
        repeat.erase(repeat.keys()[0])
    repeat[who.uid]=true
    who.react("listen",remaining+.2,at)
    who.avatar.speak=.0
    who.avatar.smile=.13
    return true

func tick(dt: float) -> void:
    _scan-=dt
    cooldown=maxf(.0,cooldown-dt)
    var actor: Node3D=null
    var p: Vector3=game.player.global_position
    if is_instance_valid(speaking):
        var who:=speaking
        remaining-=dt
        if remaining<=.0 or who.global_position.distance_squared_to(p)>11.56 or who.down or not who.busy or game.player.state!="foot" or who._event not in ["nod","wave","talk2","listen","shrug","laugh"]:
            cancel()
            return
        who._towards=Vector2(p.x,p.z)
        who.avatar.attention=game.camera.global_position if game.camera.mode==2 else p+Vector3.UP*(game.player.avatar.height-.137)
        if pending>.0:
            pending-=dt
            if pending<=.0:
                if _line!="" and game.say_line(_line,2):
                    _latency=.0 if game.manual else AudioServer.get_output_latency()
                    remaining=maxf(remaining,game.funk.time_left(_line)+.22)
                    cooldown=remaining+.68
                else:
                    _line=""
                var clip:="talk2" if answer.length()>19 else ("nod" if who.uid%2 or who._bag or who.avatar.carrying>.01 else "wave")
                if _reaction!="" and not who._bag and who.avatar.carrying<.01:
                    clip=_reaction
                who.react(clip,remaining+.05,p)
                if _line=="":
                    if not game.funk.busy():
                        game.hud.caption(_speaker.capitalize(),answer,clampf(.875+.049*answer.length(),1.72,remaining))
                    else:
                        game.hud.notice(answer,3.8)
                game.service._last_chat=game.service._time
                game.service._cursor=-1
        else:
            who.avatar.speak=.54 if remaining>.54 else .0
            who.avatar.smile=.0 if _reaction=="shrug" else .45 if _flirt or _reaction=="laugh" else .158
            if _offer():
                game.prompt=_offer_label()
        if _line!="" and pending<=.0:
            who.avatar.voice_time(_line,game.funk.line_position(_line,_latency))
        else:
            who.avatar.voice_time()
        actor=who
    if not actor:
        actor=game.nachtleben.interlocutor()
    if not actor and "kater" in game:
        var seller: Node3D=game.kater.speaker()
        if seller:
            game.camera.conversation(seller.eyes_world())
            focus(dt,seller,true)
            near=null
            return
    # One continuous shot per conversation. Resetting the partner between
    # two frames also resets the player's manual camera override.
    var dance_at:=Vector3.INF
    if not actor and game.nachtleben.viertel:
        var scene=game.nachtleben.viertel.story
        if scene.state==scene.DANCE and scene.current and is_instance_valid(scene.current.lead):
            dance_at=scene.current.lead.global_position
    game.camera.conversation(actor.avatar.joint("Head")+Vector3.UP*.061 if is_instance_valid(actor) else Vector3.INF,dance_at)
    focus(dt,actor)
    if actor:
        near=null
        return
    if game.sprueche.active or is_finite(game.player.view_yaw) or cooldown>.0 or game.player.state!="foot" or game.player.pace>1.91 or not game.prompt.is_empty() or game.fahren.active or game.lens_scope.engaged:
        near=null
        return
    if _scan<=.0:
        _scan=.112
        near=null
        for other in game.leben.nearby(p,2.42):
            if _visible(other):
                near=other
                break
    if is_instance_valid(near):
        game.prompt="Nach dem Weg fragen" if game.nav.mark.is_finite() else "Grüßen"

func choices() -> bool:
    return not game.sprueche.active and game.funk.can_start(2) and is_instance_valid(near) and not game.nav.mark.is_finite() and not game.fahren.active and game.prompt=="Grüßen"

func reply(which: int) -> void:
    if which<0 or which>3 or not choices() or not use(false):
        return
    var style: String=["frech","flirt","euro","sorry"][which]
    var voice: String="j" if game.player.subject=="jessi" else "k"
    var lines: Array=game.sprueche.exchange(speaking,which)
    var first: String=lines[0] if not lines.is_empty() else "nb_"+voice+"_"+style
    game.say_line(first,2)
    var suffix: String="_w" if speaking.avatar.model.info.female else "_m"
    if style=="euro" and not repeat.get("cash_"+str(speaking.uid),false) and speaking.uid%4==0:
        repeat["cash_"+str(speaking.uid)]=true
        style="euroja"
        game.earn(100,"Ein Euro vom Bürgersteig")
    _line=lines[1] if not lines.is_empty() else "nb_r_"+style+suffix
    answer=game.funk.text_for(_line)
    if _speaker!="":
        if _teased.size()>=48:
            _teased.erase(_teased.keys()[0])
        if style=="frech":
            _teased[speaking.uid]="angry"
            _reaction="shrug"
            speaking.avatar.anger=.56
        elif style=="flirt":
            if _teased.get(speaking.uid)=="angry":
                _line=""
                answer="Eben noch die große Fresse und jetzt baggerst du mich an? Vergiss es."
                _reaction="shrug"
            elif _teased.get(speaking.uid)=="done":
                _line=""
                answer="Zweimal derselbe Spruch? Du kannst das besser."
                _reaction="shrug"
            else:
                _flirt=true
                _teased[speaking.uid]="done"
        elif style=="sorry":
            _line=""
            answer="Na gut. Aber bleib jetzt anständig, ja?" if _teased.get(speaking.uid)=="angry" else "Für was denn? Du warst doch gerade erst warm."
            _teased.erase(speaking.uid)
            _reaction="nod"
        elif style.begins_with("euro"):
            _line=""
            answer="Ausnahmsweise. Den Rest sparst du dir selbst zusammen." if style=="euroja" else "Ich hab selber noch Miete zu zahlen."
    pending=maxf(.6,game.funk.time_left(first)+.15)
    remaining=pending+(5.2 if _flirt else 3.75)
    cooldown=remaining+.7
    speaking.react("listen",remaining+.2,game.player.global_position)
    _can_ask=_flirt
