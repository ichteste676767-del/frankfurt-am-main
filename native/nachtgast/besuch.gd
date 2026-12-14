extends Node3D
## A private evening in the surveyed tower. All positions are relative to
## the finished floor. Nothing is loaded or animated on the street.
const Flat=preload("res://wohnung/wohnung.gd")
const Story=preload("res://nachtgast/abend.gd")
const Human=preload("res://humans/human.gd")
const Walk=preload("res://nachtgast/weg.gd")
const Phone=preload("res://street/leben_handy.gd")
const Wardrobe=preload("res://nachtgast/kostuem.gd")
const Hands=preload("res://nachtgast/haende.gd")
const Sound=preload("res://nachtgast/klang.gd")
const CONTACT_DISTANCE:=2.68
const MOTIFS:=[[[0,1,2,1],[2,1,0,0],[1,1,0,2],[0,2,1,2]],
                [[2,0,1,0],[1,2,2,0],[0,1,0,2],[2,1,2,1]]]
var game
var actor:Human
var hands:Hands
var book:Story
var mode:="off"
var active:bool:
    get: return mode not in ["off","free"]
var elapsed:=.0
var life:=.0
var memory:={}
var journey:=""
var message:=""
var line_time:=.0
var notes:Array=[]
var reply:Array=[]
var note_index:=-1
var compose:=false
var pulse:=.0
var played:=-1
var lens:=preload("res://nachtgast/kamera.gd").new()
var walk:=Walk.new()
var _cards:=preload("res://nachtgast/karten.gd").new()
var _costume:Wardrobe
var _sound:Sound
var _phone:Phone
var memo:=-1.
var signal_shape:=PackedFloat32Array()
var _shell:StaticBody3D
var _fill:OmniLight3D
var _edge:OmniLight3D
var _side:=1.
var _subject:=""
var _door:=false
var _opening:=.0
var _trip:=.0
var _entrance:=false
var _asked:=""
var _talking:=.0
var _speaking:=.0
var _near:=false
var _last_step:=.0
var _tone:=""
var _after_notes:=""
var _next_note:=.0
var _only:=false
var _control:=false
var _alone:=.0
var _played_piano:=false
var _prior_smile:=.0
var _prior_gaze:=Vector3.INF
var _prior_lean:=.0
var _prior_speak:=.0
var _prior_social:=.0

func setup(app) -> void:
    name="Besuch"
    game=app
    global_position=Flat.ORIGIN

func invited() -> bool:
    return is_instance_valid(actor)

func _host() -> Vector3:
    var local:Vector3=game.player.global_position-global_position
    local.y=.0
    return local

func _close() -> bool:
    if not actor or actor.position.distance_squared_to(_host())>CONTACT_DISTANCE*CONTACT_DISTANCE:
        return false
    var a:=actor.eyes_world()
    var b:Vector3=game.player.avatar.eyes_world()
    var space:=get_world_3d().direct_space_state
    var ray:=PhysicsRayQueryParameters3D.create(a,b,1)
    return space.intersect_ray(ray).is_empty()

func prompt() -> String:
    if not actor or mode!="free" or not journey.is_empty() or not _near:
        return ""
    return "Mit "+book.who+" reden"

func preview(index:int) -> Story:
    var id:=str(game.player.subject)+"/"+str(index)
    if not memory.has(id):
        memory[id]={}
    return Story.new(index,memory[id])

func _change(next_mode:String) -> void:
    mode=next_mode
    elapsed=.0

func _bubble(line:String,length:=3.6) -> void:
    line_time=length
    message=line

func _lift(unlock:bool) -> void:
    if unlock==_door: return
    _door=unlock
    _opening=.0
    game.wohnung.gast_lift(unlock)

func _invite(romance:bool) -> void:
    book.accept(romance)
    _subject=game.player.subject
    _side=1. if _host().x<=.0 else -1.
    actor=Human.new()
    add_child(actor)
    actor.name=book.who
    actor.setup(Story.CONTACTS[book.contact][3],0,.137 if book.contact==0 else .719)
    actor.blend_arms(true)
    actor.position=Walk.LANDING+Vector3.RIGHT*.381*_side
    actor.advance(.001)
    actor.hide()
    _costume=Wardrobe.new()
    actor.add_child(_costume)
    _costume.setup(actor,book.chapter)
    if DisplayServer.get_name()!="headless":
        _fill=_lamp(Color("ffe3cb"),2.42)
        _edge=_lamp(Color("bbd9fe"),1.91)
    # Layer four is the same non-platform contact used for the street cast.
    var body:=StaticBody3D.new()
    _shell=body
    body.collision_layer=0
    body.collision_mask=0
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.248
    capsule.height=actor.height-.064
    var shell:=CollisionShape3D.new()
    shell.shape=capsule
    shell.position.y=capsule.height*.5
    body.add_child(shell)
    actor.add_child(body)
    hands=Hands.new()
    add_child(hands)
    hands.setup(actor,game.player.avatar)
    _phone=Phone.new()
    _phone.layers=1<<15
    actor.add_child(_phone)
    _phone.hide()
    _sound=Sound.new()
    add_child(_sound)
    if game.klang.mix: _sound.setup(game.klang.mix.body)
    _sound.play(Sound.CALL,global_position+Vector3(.0,1.81,2.52),-19.)
    _entrance=true
    _change("arrival")
    _journey("call")
    life=.0
    _last_step=.0

func _lamp(color:Color,radius:float) -> OmniLight3D:
    var lamp:=OmniLight3D.new()
    lamp.light_bake_mode=Light3D.BAKE_DISABLED
    lamp.light_color=color
    lamp.light_energy=.0
    lamp.light_cull_mask=(1<<15)|(1<<10)|(1<<11)
    lamp.light_volumetric_fog_energy=.0
    lamp.light_specular=.34
    lamp.light_size=.178
    lamp.omni_range=radius
    lamp.omni_attenuation=1.48
    add_child(lamp)
    return lamp

func _reflect(dt:float) -> void:
    if not _fill: return
    var e:=actor.eyes_world()
    var to_host:=e.direction_to(game.player.avatar.eyes_world())
    var across:=Vector3.UP.cross(to_host).normalized()
    var strength:=.0
    if mode!="private" and actor.visible and _control and game.wohnung.flat.lights_on:
        var daylight:float=game.city.weather.daylight
        strength=lerpf(.43,.146,smoothstep(.04,.77,daylight))
    _fill.global_position=e+to_host*.63+across*.47+Vector3.UP*.316
    _edge.global_position=e-to_host*.48-across*.44+Vector3.UP*.44
    _fill.light_energy=lerpf(_fill.light_energy,strength,1.-exp(-dt*5.31))
    _edge.light_energy=_fill.light_energy*.53

func _journey(stage:String) -> void:
    journey=stage
    _trip=.0

func _start_scene() -> void:
    _alone=.0
    var p=game.player
    if not _control:
        _prior_smile=p.avatar.smile
        _prior_gaze=p.avatar.attention
        _prior_lean=p.avatar.lean
        _prior_speak=p.avatar.speak
        _prior_social=p.social_lock
        _control=true
    line_time=.0
    if _entrance:
        _entrance=false
        book.greet()
    elif _played_piano:
        _played_piano=false
        book.home("Ich hab noch nie so nah an einem Flügel gestanden. Sogar der Boden singt ein bisschen mit." if book.contact==0 else "Mir ist gerade eingefallen, wie gern ich mal einen Stummfilm mit Klavier zeigen würde. Hättest du Lust?","nod")
    else:
        var weather=game.city.weather
        book.resume(weather.rain>.1,weather.daylight>.36,game.wohnung.flat.record_playing)
    _talk()

func _talk() -> void:
    _change("talk")
    actor.play(book.pose,.254,.92,true)
    _talking=clampf(book.line.length()*.051,1.26,6.12)
    _speaking=_talking
    if book.page not in ["hand","ask","again"]:
        hands.holding=false

func _listen() -> void:
    memo=.0
    if _sound.levels.size()==2: signal_shape=_sound.levels[book.contact]
    _sound.silence()
    actor.play("text",.311,.81,true)
    _speaking=.0

func _stop_memo() -> void:
    if memo<.0: return
    memo=-1.
    _sound.silence()
    _phone.hide()
    if actor.clip=="text": actor.play("listen",.32,.82)

func _restore_player() -> void:
    if not _control: return
    var p=game.player
    if _subject==p.subject:
        p.avatar.smile=_prior_smile
        p.avatar.speak=_prior_speak
        p.avatar.attention=_prior_gaze
        p.avatar.lean=_prior_lean
        p.social_lock=minf(p.social_lock,_prior_social)
        if p.state=="foot" and p.social_lock<=.01 and p.avatar.clip in ["talk","talk2","nod","drink_idle","listen"]:
            p.avatar.play("stand",.24,.97)
    _control=false

func _release() -> void:
    _stop_memo()
    _restore_player()
    lens.release(game.camera)
    if hands:
        hands.holding=false
        hands.serving=false
    _asked=""
    _speaking=.0
    _change("free" if actor else "off")
    if mode=="off": book=null

func _leave() -> void:
    _release()
    _journey("lobby")
    var direction:=1. if _host().x<=.0 else -1.
    walk.begin(Vector3(.38*direction,.0,3.45))
    _bubble("Bis bald.",2.1)

func _journeys(dt:float) -> void:
    _trip+=dt
    _opening+=dt
    if walk.waiting>.6:
        if active and mode=="arrival": _release()
        if line_time<.1: _bubble("Lässt du mich kurz durch?",3.1)
    match journey:
        "call":
            if _trip>=1.15 and game.wohnung.lift.opening<.012:
                actor.show()
                _shell.collision_layer=4
                _lift(true)
                _journey("initial")
            elif _trip>2.42:
                if mode=="arrival": _release()
                if line_time<.1: _bubble("Kannst du kurz aus dem Aufzug kommen?")
        "initial":
            if _opening>.92:
                walk.begin(Vector3(1.08*_side,.0,5.34))
                _journey("enter")
        "enter":
            if actor.position.z>3.32: _lift(false)
            if not walk.walking:
                _lift(false)
                _journey("turn")
                actor.play("wave",.26,.92,true)
                book.arrived()
        "turn":
            if _trip>.83:
                _journey("")
                if active and _close():
                    _start_scene()
                else:
                    _release()
                    _bubble("Hey! Ich bin am Aufzug.")
        "window":
            if not walk.walking:
                _journey("")
                book.at_window=true
                _bubble("Hier. Genau hier ist es schön.")
        "lobby":
            if actor.position.distance_to(Vector3(.0,.0,2.6))<2.66:
                _lift(true)
            if not walk.walking and _door and _opening>.91:
                walk.begin(Walk.LANDING)
                _journey("return")
        "return":
            if not walk.walking:
                _lift(false)
                _journey("close")
        "close":
            if _trip>.84 and game.wohnung.lift.opening<.012:
                reset()
            elif _trip>2.1 and line_time<.1:
                _bubble("Kannst du die Tür kurz freimachen?")

func _align(dest:String) -> void:
    var delta:=actor.position-_host()
    var gap:=.88 if dest=="hand" else .93 if dest in ["apfel","tonic","sauer"] else .795
    if dest=="flirt": gap=1.09
    var target:=_host()+delta.normalized()*gap
    if absf(delta.length()-gap)<.061:
        _perform(dest)
        return
    if not Walk.possible(target):
        if delta.length()<=1.05:
            _perform(dest)
        else:
            _release()
            _bubble("Komm mal näher. Hier drüben ist Platz.")
        return
    _asked=dest
    walk.begin(target)
    _change("approach")

func _execute(dest:String) -> void:
    if dest in ["apfel","tonic","sauer","hand","flirt","kiss","kiss_only"]:
        _align(dest)
        return
    _perform(dest)

func _perform(dest:String) -> void:
    _stop_memo()
    var action:=book.next(dest)
    if dest=="story" and book.chapter==0:
        _talk()
        _listen()
        return
    if action=="memo":
        _listen()
        return
    match action:
        "free":
            _release()
            _bubble("Ich bleib noch ein bisschen hier.")
        "window":
            _release()
            walk.begin(Walk.WINDOW)
            _journey("window")
            _bubble("Ich geh schon mal vor. Kommst du mit?")
        "depart":
            _leave()
        "hand","squeeze":
            _talk()
            hands.holding=true
            if action=="squeeze": hands.squeezed=1.
        "toast":
            _change("toast")
            actor.play("drink_idle",.31,.84,true)
            game.player.play_event("drink_idle",3.42,.27)
            hands.pour(book.drink,book.drinks)
            _speaking=.0
        "put":
            hands.serving=false
            _change("put")
        "echo","compose","listen","keep":
            _music(action)
        "kiss","kiss_only":
            if not book.date or book.page not in ["ask","again"]: return
            _only=action=="kiss_only" or (book.page=="again" and book.kissed)
            _change("kiss")
            _speaking=.0
            actor.play("listen",.24,.69,true)
        "private":
            if not book.kissed or not book.date or book.short_visit or book.page!="consent": return
            _change("private")
            _sound.play(Sound.RIKA+book.contact,global_position+Vector3(10.43,1.43,9.25),-16.)
            _speaking=.0
            hands.stop()
        _:
            _talk()

func _music(action:String) -> void:
    compose=action=="compose"
    note_index=-1
    pulse=.0
    if compose:
        notes.clear()
        reply.clear()
        _change("input")
        return
    if action=="keep": book.memory.tune=reply.duplicate()
    notes=book.memory.get("tune",MOTIFS[book.contact][book.chapter]).duplicate()
    _after_notes="input" if action=="echo" else "music"
    reply.clear()
    _next_note=.47
    _change("play")

func _tap(key_index:int,mine:bool) -> void:
    pulse=.24
    played=key_index
    hands.play_note(mine)
    _sound.note(hands.cups[1 if mine else 0].global_position,key_index,mine)

func _answer(index:int) -> void:
    if index<0 or index>2 or reply.size()>=4: return
    reply.append(index)
    _tap(index,true)
    if reply.size()<4: return
    if compose:
        book.memory.tune=reply.duplicate()
        notes=reply.duplicate()
        _after_notes="music"
        note_index=-1
        _next_note=.76
        _change("play")
    else:
        _tone="hit" if reply==notes else "miss"
        _change("wait")

func _interrupted() -> void:
    if mode in ["kiss","private"]:
        _sound.silence()
        _perform("stop")
        return
    if mode=="approach": walk.cancel()
    _release()

func key(k:Key) -> bool:
    # Let the game keep its global shortcuts, especially H during filming.
    if k in [KEY_H,KEY_F3,KEY_F11,KEY_P]: return false
    if not active:
        if k==KEY_I:
            if not actor:
                _change("contacts")
            elif journey=="window":
                _change("where")
            elif journey in ["call","initial","enter","turn","lobby","return","close"]:
                if journey in ["call","initial","enter","turn"]:
                    _bubble("Bin gleich da.")
                else:
                    _bubble("Bis bald.")
            elif _close():
                _start_scene()
            else:
                _change("where")
            return true
        if k==KEY_E and not prompt().is_empty() and _close():
            _start_scene()
            return true
        return false
    if k==KEY_ESCAPE:
        _interrupted()
        return true
    if k==KEY_C and mode not in ["contacts","invite","where","private","kiss"]:
        lens.choice=(lens.choice+1)%3
        return true
    if k==KEY_I:
        if mode in ["contacts","invite","where","arrival","kiss","private"]:
            _interrupted()
        elif mode=="talk" and book.page=="bye":
            _leave()
        else:
            if mode=="approach": walk.cancel()
            hands.serving=false
            _perform("bye")
        return true
    var index:=int(k)-int(KEY_1)
    if k>=KEY_KP_1 and k<=KEY_KP_4: index=int(k)-int(KEY_KP_1)
    match mode:
        "contacts":
            if index in [0,1]:
                book=preview(index)
                _change("invite")
        "invite":
            if index in [0,1]: _invite(index==0)
            elif index==2 or k==KEY_BACKSPACE: _change("contacts")
        "arrival":
            if k in [KEY_E,KEY_SPACE,KEY_ENTER]: _release()
        "where":
            if index==0: _release()
            if index==1: _leave()
        "talk":
            if index>=0 and index<book.options.size():
                var dest:String=book.options[index][1]
                _execute(dest)
            elif k==KEY_E or k==KEY_ENTER:
                if book.page=="bye": _leave()
        "input":
            if k==KEY_BACKSPACE and not reply.is_empty(): reply.pop_back()
            elif k==KEY_R and not compose: _music("echo")
            elif k==KEY_E: _perform("put")
            else: _answer(index)
        "play","wait","toast":
            if k==KEY_E: _perform("put")
    return true

func _timeline(dt:float) -> void:
    match mode:
        "approach":
            if not walk.walking and elapsed>.18:
                var dest:=_asked
                _asked=""
                _perform(dest)
            elif walk.waiting>.41 or elapsed>3.8:
                walk.cancel()
                _release()
                _bubble("Kommst du einen Schritt zu mir?")
        "toast":
            if hands.sip<Hands.CLINK and hands.sip+dt>=Hands.CLINK:
                _sound.play(Sound.TOAST,actor.eyes_world(),-17.)
            if hands.sip>=Hands.LENGTH: _perform("glasses")
        "put":
            if elapsed>.391:
                book.home("Das letzte Stück Limette überlass ich dir." if book.drinks==1 else "Ich hab schon die Melodie im Kopf. Du auch?","nod")
                _talk()
        "play":
            if elapsed>=_next_note:
                note_index+=1
                if note_index>=notes.size():
                    if _after_notes=="input": _change("input")
                    else: _perform(_after_notes)
                else:
                    _tap(notes[note_index],false)
                    _next_note+=.52 if note_index!=1 else .73
        "wait":
            if elapsed>.54: _perform(_tone)
        "kiss":
            if elapsed>3.05:
                if _only:
                    book.kissed=true
                    book.date=false
                    book.memory.last="kiss"
                    book.home("Ja. So ist gut. Wollen wir noch ein bisschen bleiben?","nod")
                    _talk()
                else:
                    _perform("after_kiss")
        "private":
            if elapsed>5.33: _perform("after_private")

func _host_pose(dt:float) -> void:
    var p=game.player
    var delta:=actor.global_position-Vector3(p.global_position)
    p.turn_to(atan2(delta.x,delta.z),dt,5.73)
    p.avatar.rotation.y=p.yaw
    p.avatar.attention=actor.eyes_world()
    p.avatar.smile=.32 if book.date else .156
    p.avatar.speak=.0

# The vowels drive the jaw, rather than a constantly moving mouth. The
# existing German expression rig supplies lids, fixation and lip shapes.
func _voice() -> float:
    if _speaking<=.0: return .0
    var phrase:=book.line
    var u:=clampf(1.-_speaking/maxf(.001,_talking),.0,.9999)
    var letter:=phrase[int(u*phrase.length())].to_lower()
    if letter in " ,!.?:": return .0
    var vowel:=1. if letter in "aeiouäöüy" else .62
    return vowel*(.63+.115*sin(32.*life))*smoothstep(.0,.197,_speaking)

func _look(dt:float,moved:Vector3,was:float) -> void:
    var host:=_host()
    var walking:=walk.walking
    var distance:=actor.position.distance_to(host)
    var look:Vector3=game.player.avatar.eyes_world()
    var scene:=_control and active
    var quiet:=not scene and journey.is_empty()
    var greeting:=mode=="arrival" or journey in ["initial","enter"]
    var windows:=global_position+Vector3(1.2,.7,29.3)
    _speaking=maxf(.0,_speaking-dt)
    actor.speak=_voice() if scene else .0
    actor.smile=book.warmth if scene else .31 if greeting or distance<2.7 else .11
    if walking:
        var ratio:=clampf(walk.speed/maxf(.7,actor.natural_speed("walk")),.64,1.11)
        if walk.waiting>.17:
            actor.play("listen",.24)
        else:
            actor.play("walk",.207,ratio)
        actor.attention=look if mode=="approach" else Vector3.INF
    else:
        if quiet and distance>2.72:
            var glance:=fmod(life,14.6)
            if glance>3.21:
                look=windows if book.at_window else global_position+Vector3(4.2,1.29,11.4)
            if glance>11.4 and not book.at_window: look=global_position+Vector3(3.9,.8,3.24)
        if journey in ["initial","return","close"]:
            look=global_position+Vector3(.0,1.5,4.32)
        var bearing:=actor.global_position.direction_to(look)
        var angle:=atan2(bearing.x,bearing.z)
        var delta:=angle_difference(actor.rotation.y,angle)
        if absf(delta)>(.034 if scene else .157):
            actor.rotation.y+=clampf(delta*(1.-exp(-dt*9.3)),-dt*4.44,dt*4.44)
        if scene:
            if mode=="kiss":
                look.y-=.068
                actor.lean=.073*smoothstep(.0,1.02,elapsed)
            else:
                actor.lean=lerpf(actor.lean,.0,1.-exp(-dt*7.))
            if mode in ["input","play","wait"] or (mode=="toast" and hands.sip<1.53):
                look=hands.cups[0 if mode=="play" else 1].global_position if hands.sip>.48 else look
            if hands.holding and book.page=="hand" and elapsed<1.27: look=actor.global_position.lerp(game.player.global_position,.5)+Vector3.UP*1.04
            if book.page=="flirt" and elapsed>1.17 and elapsed<2.37: look.y-=.077
            if memo>=.0 and memo<1.6:
                look=actor.joint("RightHand")+Vector3.UP*.063
            if mode=="talk" and _speaking<=.0 and (actor.done or actor.clip in ["talk","talk2","walk","wave"]):
                actor.play("listen",.341,.77)
            if mode=="approach" or actor.clip=="walk":
                actor.play("listen",.239,.88)
        elif quiet:
            var pose:="listen" if distance<2.72 else "think" if fmod(life,16.)>12. else "stand"
            actor.play(pose,.28,.84)
        else:
            if journey!="turn": actor.play("stand",.26,.91)
        actor.attention=look
    var motion:Vector3=actor.basis.inverse()*moved/maxf(.0001,dt)
    var spin:=angle_difference(was,actor.rotation.y)/maxf(.0001,dt)
    var footwork:=walking or absf(spin)>.78
    # A tiny turn towards a moving pair of eyes is not a new walk cycle.
    # Return the arms to the recorded gesture as the planted foot settles.
    actor.finish_step=move_toward(actor.finish_step,.0 if walking else 1.,dt*5.31)
    actor.locomotion(dt,motion,spin if footwork else .0,motion,footwork or actor.hold!=null)
    actor.advance(dt)
    _costume.fit(dt)
    if memo>=.0:
        _phone.sync(actor)
        _phone.visible=actor.clip=="text" and memo>.12
        if memo<=.411 and memo+dt>.411:
            _sound.play(Sound.BRAKE+book.contact,_phone.global_position,-16.5)
        memo+=dt
        if memo>=3.59:
            _stop_memo()
            _talk()
    if walking and actor.hold and actor.hold.weight>.44 and walk.speed>.28 and life-_last_step>.34:
        if maxf(actor.hold.contacts.x,actor.hold.contacts.y)>.62:
            _sound.play(Sound.STEP,actor.global_position,-25.1,.94+.08*cos(life*7.26))
            _last_step=life
    if mode=="kiss":
        var close:=smoothstep(.486,1.31,elapsed)*(1.-smoothstep(2.03,2.86,elapsed))
        var face:MeshInstance3D=actor.parts.face
        face.set_blend_shape_value(0,maxf(close,face.get_blend_shape_value(0)))

func _free_time(dt:float) -> void:
    if mode!="free" or not journey.is_empty(): return
    if "fluegel" in game.wohnung and game.wohnung.fluegel.active:
        _played_piano=true
        return
    if actor.position.distance_squared_to(_host())<3.51*3.51:
        _alone=.0
        return
    _alone+=dt
    if _alone>23.+book.contact*5. and not book.at_window:
        walk.begin(Walk.WINDOW)
        _journey("window")
        _bubble("Ich schau mir mal den Main an. Komm rüber, wenn du magst.",4.5)
    elif _alone>161. and book.short_visit:
        _leave()
        _bubble("So, ich muss ins Studio. Bis bald!" if book.contact==0 else "Ich muss jetzt zum Kino. Bis bald!",4.75)

func tick(dt:float) -> void:
    if mode=="off": return
    elapsed+=dt
    if not actor: return
    if game.player.subject!=_subject:
        reset()
        return
    life+=dt
    line_time=maxf(.0,line_time-dt)
    pulse=maxf(.0,pulse-dt)
    var was:=actor.rotation.y
    var moved:=walk.advance(actor,dt,_host(),mode=="approach")
    _journeys(dt)
    if not actor: return
    _timeline(dt)
    _free_time(dt)
    if _control and active: _host_pose(dt)
    _look(dt,moved,was)
    _reflect(dt)
    hands.tick(dt,mode in ["play","input","wait"])
    _near=mode=="free" and journey.is_empty() and _close()

func camera(dt:float) -> void:
    if active: lens.update(self,dt)

func draw(d) -> void:
    if active or line_time>.0: _cards.draw(self,d)

func reset() -> void:
    if mode=="off" and not actor: return
    _release()
    _lift(false)
    for obj in [actor,hands,_sound,_fill,_edge]:
        if is_instance_valid(obj):
            remove_child(obj)
            obj.queue_free()
    actor=null
    hands=null
    _sound=null
    _shell=null
    _phone=null
    signal_shape.clear()
    _fill=null
    _edge=null
    _costume=null
    book=null
    _change("off")
    _journey("")
    _entrance=false
    _near=false
    _alone=.0
    _played_piano=false
    _subject=""
    _tone=""
    line_time=.0
    notes.clear()
    reply.clear()
    walk.cancel()
