extends Node3D
## Street-facing counters in the existing Kaiserstraße survey frame.
## All prices on the boards are retail. Everything offered here is a sample.
signal hint_asked(site: String)
const Round=preload("res://play/strassenmarkt_runde.gd")
const Stage=preload("res://play/strassenmarkt_szene.gd")
const Card=preload("res://play/strassenmarkt_karte.gd")
const Foley=preload("res://play/strassenmarkt_klang.gd")
const Guests=preload("res://play/strassenmarkt_kundschaft.gd")
const Seller=preload("res://play/strassenmarkt_person.gd")
const IDS:=["riedhof","rita"]
const LOCAL:=[Vector3(19.24,0.,4.928),Vector3(42.89,0.,-4.094)]
const ANGLE:=[-PI+.243,-.147]
const STREET:=Transform3D(Basis(Vector3.UP,.463647609),Vector3(-773.,0.,106.))
const CALLS:=[
    ["Gude! Ein Apfel für den Weg?","Fang! Ach nee, wart, die Birne ist zu weich.","Heut früh noch in Oberrad, jetzt schon bei dir!"],
    ["Mit scharf? Oder traust du dich erst mal an ein Stückche?","Noch zwei Minuten bis zur Bahn? Das langt!","Gude! Hör mal, sogar die Zange hat Hunger."]
]
var game
var hint:=Callable()
var active:=false
var site:=""
var booths: Array[Node3D]=[]
var round_: Round=Round.new()
var stage:=Stage.new()
var customers: Array[Guests]=[Guests.new(),Guests.new()]
var _index:=-1
var _warm:=false
var _card:=Card.new()
var _foley:=Foley.new()
var _at:=Vector3.ZERO
var _view:=Vector2.ZERO
var _released:=false
var _framed:=false
var _healed:=0
var _calls:=[0,0]
var _greeted:=[false,false]
var _wait:=[.0,.0]
var _sizzle:=.45
var _voiced:=""
var _speaker:=-1
var _beat_delay:=.0
var _crunch:=false

func setup(app) -> void:
    game=app
    global_transform=STREET
    for i in IDS.size():
        var node:=Node3D.new()
        node.name=IDS[i]
        node.position=LOCAL[i]
        node.rotation.y=ANGLE[i]
        add_child(node)
        booths.append(node)
    if game.city.sectors.has("kaiserstrasse"):
        stage.setup(booths)
        stage.off()
    game.departing.connect(_leave)
    round_.speech.connect(_say)
    round_.sound.connect(_sound)
    round_.portion.connect(_portion)
    round_.recover.connect(_recover)
    round_.beat.connect(_beat)
    round_.pitch.connect(_toss)
    round_.asked.connect(_hint)

func counter(id: String) -> Vector3:
    var i:=IDS.find(id)
    return booths[i].to_global(Vector3(Seller.COUNTER[i].x,.045,2.52)) if i>=0 else Vector3.INF

func facing(id: String) -> float:
    var i:=IDS.find(id)
    if i<0: return .0
    var forward:=-booths[i].global_basis.z
    return atan2(forward.x,forward.z)

func _say(copy: String,cheer: bool) -> void:
    _healed=0
    stage.sellers[_index].speak_for(clampf(.046*copy.length(),1.24,4.7),cheer)

func _hint() -> void:
    hint_asked.emit(site)

func _portion(index: int) -> void:
    stage.sellers[_index].serve(index)

func _recover(amount: int) -> void:
    var before: int=game.ordnung.health
    if before<=0: return
    game.ordnung.health=mini(100,before+amount)
    _healed=game.ordnung.health-before

func _toss(index: int) -> void:
    stage.sellers[0].toss(index)

func _beat(index: int) -> void:
    stage.sellers[1].strike(index)
    if round_.phase==Round.LISTEN:
        _beat_delay=.105
    else:
        _beat_delay=.0
        _sound(Foley.NOTES[index])

func _play(i: int,cue: String,ambient:=false) -> void:
    var origin:=booths[i].to_global(Vector3(-.57,1.34,.33))
    _foley.play(self,origin,cue,game.volume,ambient)

func _sound(cue: String) -> void:
    if cue=="crunch": _crunch=true
    else: _play(_index,cue)

func _stop_voice() -> void:
    if _voiced!="":
        if game.funk.time_left(_voiced)>.0 and game.hud._speaker==Round.PEOPLE[_speaker]:
            game.funk.stop_line(_voiced)
        stage.sellers[_speaker].voice_time()
        _voiced=""
        _speaker=-1

func reset() -> void:
    if _framed:
        game.camera.conversation(Vector3.INF)
        _framed=false
    _stop_voice()
    _foley.stop()
    _beat_delay=.0
    _crunch=false
    active=false
    site=""
    _index=-1

func _leave() -> void:
    reset()
    if _warm:
        stage.off()
        _warm=false
    _greeted=[false,false]
    _wait=[.0,.0]
    for group in customers: group.leave()

func _available() -> bool:
    if game.screen!="play" or game.player.state!="foot" or game.hide_hud or game.club.in_club or game.lens_scope.engaged:
        return false
    if game.kaiser.active or game.gleis.active or game.sprueche.active or game.nachtleben.active or is_instance_valid(game.encounter.speaking):
        return false
    if game.nachtleben.viertel and (game.nachtleben.viertel.story.active or game.nachtleben.viertel.kiez.joined):
        return false
    return game.ordnung.level()==0 and game.streit.selected==game.streit.HANDS and game.streit._action==game.streit.FREE and not game.streit.aiming

func _near(p: Vector3) -> int:
    if stage.sellers.is_empty() or p.distance_squared_to(Vector3(-744.,0.,92.))>540. or not _available(): return -1
    for i in booths.size():
        var v:=booths[i].to_local(p)
        if absf(v.y)>.54 or v.z<1.12 or v.z>5.54: continue
        if absf(v.x)>lerpf(2.42,4.52,smoothstep(1.84,3.8,v.z)) or v.length_squared()>42.25: continue
        # At Rita’s right-hand end the menu board closes the last third
        # of the hatch. Test where the sightline crosses its metal frame.
        if i==1:
            var x:=lerpf(Seller.COUNTER[1].x,v.x,1.193/(v.z-Seller.COUNTER[1].z))
            if x< -1.93 or x>.798: continue
            if not active and game.camera.mode<2 and game.optik.style!=0:
                # The conversation lens settles 73 cm behind and 55 cm to
                # the right. From Moselstraße it sees the board earlier than
                # the player does. Leave a face-width inside the hatch.
                var yaw: float=game.camera.yaw
                var heading:=booths[i].global_basis.transposed()*Vector3(sin(yaw),.0,cos(yaw))
                var lens:=v-heading*.73+heading.cross(Vector3.UP)*.55
                var cut:=lerpf(Seller.COUNTER[1].x,lens.x,1.08/maxf(1.08,lens.z+.06))
                if cut< -1.78 or cut>.687: continue
        if active and _index==i and p.distance_squared_to(_at)<2.56: return i
        if active: return -1
        # Both hatches face the walk. No prompt from the back wall or the
        # sides. Walking past either stall still offers a full-width E cue.
        var aim: Vector3=booths[i].global_basis*Vector3(Seller.COUNTER[i].x-v.x,.0,.38-v.z)
        var forward: Vector3=-game.camera.global_basis.z
        if forward.dot(aim.normalized())>-.15: return i
    return -1

func _prompt(i: int) -> String:
    if round_.post.source==1-i: return "Für "+Round.PEOPLE[1-i]+" bestellen"
    if i==1 and round_.stamp==7 and not round_.special: return "Grie Soß abholen"
    return "Riedhof · Gratisprobe" if i==0 else "Rita · Gratisprobe"

func use() -> bool:
    if active: return key(KEY_E)
    var p: Vector3=game.player.global_position
    var i:=_near(p)
    if i<0: return false
    _stop_voice()
    _index=i
    site=IDS[i]
    active=true
    _at=p
    _view=Vector2(game.camera.yaw,game.camera.pitch)
    _released=false
    game.prompt=""
    if game.hud._speaker in [Round.PEOPLE[i],"Am Stand"]: game.hud._caption_left=.0
    var clue: String=hint.call(site) if hint.is_valid() else ""
    var weather=game.city.weather
    round_.open(i,weather.hours,weather.rain,clue)
    _greeted[i]=true
    return true

func key(k: Key) -> bool:
    if not active: return false
    if k==KEY_E or k==KEY_ESCAPE:
        if k==KEY_E and round_.phase==Round.DISPATCH:
            game.hud.notice(round_.footer,4.2)
        reset()
        return true
    if k in [KEY_1,KEY_2,KEY_3,KEY_4]:
        if _near(game.player.global_position)!=_index: reset()
        elif round_.phase==Round.DISPATCH and k==KEY_1:
            var message:=round_.footer
            reset()
            game.hud.notice(message,4.2)
        else:
            if _voiced!="": _stop_voice()
            var delivered:=round_.post.solved
            var previous:=round_.phase
            round_.choose(k-KEY_1)
            if previous!=Round.TOSS and round_.phase==Round.TOSS:
                # The last display fruit gets to land before a scored throw.
                round_.time=minf(round_.time,stage.sellers[0].toss_age-Seller.END-.16)
            if delivered!=round_.post.solved and _speak_clip(_index,"nb_danke_w"):
                round_.line=game.funk.text_for(_voiced)+" "+round_.line
        return true
    # Keep the regular player, camera and game-wide controls. A different
    # activity always gets its normal keypress and releases the counter.
    if k in [KEY_F,KEY_B,KEY_R,KEY_Q,KEY_K,KEY_H,KEY_7,KEY_8,KEY_5,KEY_6,KEY_X,KEY_SPACE]:
        reset()
    return false

func _frame(dt: float) -> void:
    var cam=game.camera
    var axis:=Vector2(cam.yaw,cam.pitch)
    if axis.distance_squared_to(_view)>.000006:
        _released=true
    _view=axis
    var eyes:=stage.sellers[_index].eyes_world()
    if not _released and game.optik.style!=0 and cam.mode<2:
        # Frame the work surface as well as the face. Keep the point in
        # booth space so a seller leaning to reach a crate doesn't move the
        # camera along with her. The truck has a 36 cm raised floor.
        var focus:=stage.sellers[_index].global_position
        var distance: float=game.player.global_position.distance_to(focus)
        if _index==1:
            focus.y+=lerpf(1.384,1.255,smoothstep(1.41,2.54,distance))
        else:
            focus.y+=1.565 if round_.phase==Round.TOSS else 1.526
        cam.conversation(focus)
        _framed=true
    if game.player.pace<.27:
        var toward: Vector3=eyes-game.player.global_position
        game.player.turn_to(atan2(toward.x,toward.z),dt,5.1)

func _speak_clip(i: int,id: String) -> bool:
    var caller: Node3D=null if active else stage.sellers[i]
    if game.funk.busy() or not game.funk.recorded(id) or not game.funk.say(id,1,caller): return false
    _voiced=id
    _speaker=i
    game.hud.caption(Round.PEOPLE[i],game.funk.text_for(id),game.funk.time_left(id))
    return true

func _call(i: int,h: Seller) -> void:
    _greeted[i]=true
    _wait[i]=17.
    h.wave()
    if game.hide_hud or game.hud._caption_left>.0 or game.funk.busy() or game.sprueche.active or game.jobs.active>=0: return
    var line: String=CALLS[i][_calls[i]%CALLS[i].size()]
    if round_.post.source==1-i:
        line="Na, schickt dich die %s?"%Round.PEOPLE[1-i]
    elif game.city.weather.rain>.23:
        line="Unters Dach! Hier hast du’s trocken."
    elif (i==1 and _calls[i]==0 or round_.visits[i]>0 and _calls[i]%3==1) and _speak_clip(i,"nb_hi_w1"):
        line=game.funk.text_for(_voiced)
    elif i==0 and game.city.weather.hours>=8. and game.city.weather.hours<17. and _calls[i]%3==0 and _speak_clip(i,"pf_2"):
        line=game.funk.text_for(_voiced)
    _calls[i]+=1
    game.hud.caption(Round.PEOPLE[i],line,2.47)

func _life(i: int,dt: float,p: Vector3,eye: Vector3,near: int) -> void:
    var h:=stage.sellers[i]
    var here:=booths[i].to_local(p)
    var dist:=minf(here.length(),game.camera.global_position.distance_to(h.global_position))
    var mine:=active and _index==i
    var ahead:=here.z>1.1 and absf(here.x)<here.z*1.52+.63 and absf(here.y)<.8
    var direct: bool=mine or (ahead and here.length_squared()<54.5 and game.player.state=="foot")
    var alarm: bool=direct and (game.streit.aiming or game.streit._action!=game.streit.FREE or game.ordnung.level()>0)
    _wait[i]=maxf(.0,_wait[i]-dt)
    if here.length_squared()>116.: _greeted[i]=false
    if not _greeted[i] and _wait[i]<=.0 and direct and not active and not alarm and (near==i or game.camera.is_position_in_frustum(h.global_position+Vector3.UP*1.54)):
        if game.hide_hud or _available(): _call(i,h)
    if _speaker==i:
        if game.funk.time_left(_voiced)>.0:
            h.voice_time(_voiced,game.funk.line_position(_voiced,.0))
        else:
            _stop_voice()
    var toss_before:=h.toss_age
    var beat_before:=h.beat_age
    var playing:=mine and round_.phase in [Round.TOSS,Round.LISTEN,Round.ECHO]
    var reserved: bool=active or alarm or (direct and h.greeting<2.8)
    var buyer:=customers[i].tick(game,i,booths[i],h,dt,here,reserved)
    if buyer.is_finite(): eye=buyer
    h.work(dt,dist,eye,direct or buyer.is_finite(),playing,alarm,game.leben)
    if dist>12.: return
    if i==0:
        if toss_before<h.DEAL and h.toss_age>=h.DEAL: _play(i,"lift",not mine)
        if toss_before<h.DEAL+h.FLIGHT and h.toss_age>=h.DEAL+h.FLIGHT: _play(i,"catch",not mine)
    else:
        if not playing and beat_before<.115 and h.beat_age>=.115: _play(i,Foley.NOTES[h.note],true)
        _sizzle-=dt
        if _sizzle<=.0:
            if not playing: _play(i,"sizzle",true)
            _sizzle=1.53+.47*sin(h.clock*2.7)

func tick(dt: float) -> void:
    if stage.sellers.is_empty(): return
    var p: Vector3=game.player.global_position
    if p.distance_squared_to(Vector3(-744.,0.,92.))>3600.:
        if _warm: _leave()
        return
    if not _warm:
        _warm=true
        for sign_ in stage.signs: sign_.visible=true
    var near:=_near(p)
    if active and _index!=near: reset()
    if active:
        round_.advance(dt)
        if _beat_delay>.0:
            _beat_delay-=dt
            if _beat_delay<=.0: _sound(Foley.NOTES[stage.sellers[1].note])
        if _crunch:
            var h:=stage.sellers[_index]
            if round_.phase!=Round.REPLY: _crunch=false
            elif h._pending<0 and h.serve_age>=.68:
                _play(_index,"crunch")
                _crunch=false
    var eyes: Vector3=game.player.avatar.eyes_world()
    _life(0,dt,p,eyes,near)
    _life(1,dt,p,eyes,near)
    if active:
        game.prompt=""
        _frame(dt)
    elif near>=0:
        game.prompt=_prompt(near)

func draw(d) -> void:
    if active: _card.draw(d,round_,_healed)
