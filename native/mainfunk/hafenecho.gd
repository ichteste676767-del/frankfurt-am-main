extends Node3D
## Encounters belong to a real ship and run on MONA's simulation clock.
## Never write navigation, hull motion, the camera, game jobs or currency.
const Fleet=preload("res://river/schifffahrt.gd")
const Guest=preload("res://mainfunk/gast.gd")
const Duck=preload("res://mainfunk/schorsch.gd")
const Splash=preload("res://mainfunk/schwall.gd")
const Sound=preload("res://mainfunk/ruf.gd")
const Yard=preload("res://mainfunk/werft.gd")
const Pennants=preload("res://mainfunk/wimpel.gd")
const HAIL:=53.
const RANGE:=22.
const BUCKET:=14.
# Surveyed patches between the existing deck fittings. The sport launch
# has one genuinely empty rear seat; the last coordinate marks its hip.
const PEOPLE:={
    "Lisbeth":[
        ["Heinz","rentner",Vector3(1.214,.705,-6.14),2.67,"fff4d8","pm_1","crash_m3"],
        ["Marga","oma",Vector3(-1.214,.705,-6.14),-2.67,"f25439","pf_2","pf_3"]],
    "Bembel":[
        ["Udo","bau",Vector3(-1.164,.721,-3.775),-1.42,"ffd753","man_knjsvj","bump_m1"],
        ["Nadja","gruen",Vector3(.88,.748,6.655),.65,"ff6e35","nb_hi_w1","ouch_2"]],
    "Lotte":[["Kim","studentin",Vector3(-.484,.775,-2.803),.205,"f04a4a","woman_91f2vp","bump_w1",true]],
    "Hafen 7":[["Toni","leder",Vector3(-.635,.722,-2.038),-2.07,"fc6d20","pm_5","crash_m1"]],
    "Hedwig":[
        ["Hanne","buero",Vector3(1.215,.705,-6.14),2.67,"fff4d8","nb_o_w2","crash_w1"],
        ["Achim","brille",Vector3(-.986,.717,5.953),-1.04,"e4ac39","pm_4","bump_m1"]],
    "Emil":[["Pelle","fan",Vector3(-.484,.775,-2.803),.205,"ed4944","fan_1","fan_3",true]],
    "Nidda":[
        ["Ali","tourist",Vector3(1.164,.721,-3.775),1.42,"8accef","pm_1","crash_m1"],
        ["Lena","pulli",Vector3(-.88,.748,6.655),-.65,"fedd69","nb_hi_w2","pf_3"]],
    "Hafen 3":[["Jule","gruen",Vector3(.635,.722,-2.038),2.07,"ffc328","nb_hi_w1","bump_w1"]],
    "Fina":[["Suse","tuch",Vector3(-.484,.775,-2.803),.205,"67b7df","pf_2","ouch_2",true]]
}
var boat
var fleet: Fleet
var duck:=Duck.new()
var water:=Splash.new()
var audio:=Sound.new()
var focus: Guest
var distance:=INF
var guests: Array[Guest]=[]
var _decks: Dictionary={}
var _pail: Mesh
var _history: Dictionary={}
var _last: Guest
var _reply:=.0
var _cooldown:=.0
var _contact:=.0
var _thrower: Guest
var _wind:=.0
var _crash:=false
var _bucket: Guest
var _douse:=.0
var _witness: Guest
var _aside:=.0
var _truce:=.0
var _reserved: Guest
var _ask:=.0
var _receipt:=""
var _receipt_time:=.0
var _recent:=.0
var _salute:=.0
var _pardon:=false
var passes: Dictionary={}
var pennants: Pennants
var swimming:=false
var glance:=.0
var _watch: Node3D
var _side:=.0

func _init() -> void:
    add_child(duck)
    add_child(water)

func _ready() -> void:
    set_physics_process(false)

func setup(mona) -> void:
    boat=mona
    fleet=boat._traffic
    _pail=Yard.new().pail()
    duck.setup(boat)
    water.setup()
    pennants=Pennants.new()
    boat.hull.add_child(pennants)
    pennants.setup()
    audio.setup(boat.mix,boat.game.funk)

func _create(s: Fleet.Ship) -> void:
    if _decks.has(s):
        return
    var people: Array[Guest]=[]
    for row: Array in PEOPLE.get(String(s.hull.name),[]):
        var person:=Guest.new()
        var cap: Mesh=Yard.new().cap(Color(row[4])) if row[1] not in ["tuch","bau"] else null
        person.outfit(s,row,cap,_pail)
        people.append(person)
        guests.append(person)
    _decks[s]=people
    _history[s]={"hits":0,"mad":false,"greeted":false,"teased":0}

func _local(at: Vector3) -> void:
    for s in fleet._ships:
        if s.hull.position.distance_squared_to(at)<78.*78.:
            _create(s)

func _choose(at: Vector3,only: Fleet.Ship=null) -> Guest:
    var best: Guest
    var cost:=INF
    for g in guests:
        if only and g.ship!=only:
            continue
        var d:=g.global_position.distance_squared_to(at)
        if g==focus:
            d*=.83
        if _reply>.0 and g==_last:
            d*=.33
        if d<cost:
            cost=d
            best=g
    return best

func begin() -> void:
    swimming=false
    set_physics_process(false)
    _local(boat._centre)
    _select()

func finish() -> void:
    swimming=false
    set_physics_process(false)
    audio.quiet()
    water.clear()
    duck.moor(null)
    for g in guests:
        g.settle_down()
        g.hide()
    _last=null
    glance=.0
    _watch=null
    focus=null
    _reply=.0
    _truce=.0
    _contact=.0
    _cooldown=.0
    _recent=.0
    _salute=.0
    _ask=.0
    _witness=null
    _aside=.0
    _wind=.0
    _douse=.0
    _thrower=null
    _bucket=null
    _reserved=null
    _receipt_time=.0
    passes.clear()
    pennants.hide()

# F can turn a missed catch into an actual swim for the mascot. Keep
# this one local scene alive across the jump, never across fast travel.
func swim() -> void:
    swimming=true
    _salute=.0
    glance=.0
    if _bucket:
        _bucket.hold_pail(.0)
        _bucket=null
    if _thrower:
        _thrower.release_duck(.0)
        _thrower=null
    _witness=null
    _reserved=null
    water.clear()
    duck.splash_down(boat)
    set_physics_process(true)

func _physics_process(dt: float) -> void:
    if not swimming or boat.game.screen!="play":
        return
    if boat.player.state!="swim" and boat.player.state_time>.4:
        finish()
        return
    var player_at: Vector3=boat.player.global_position
    _local(player_at)
    audio.tick(dt,player_at)
    _animate(dt,player_at)
    var previous:=duck.state
    duck.tick(dt,boat)
    if duck.state==Duck.TOW and previous!=Duck.TOW:
        audio.quack(duck.global_position)

func _select() -> void:
    focus=_choose(boat._centre)
    distance=boat._centre.distance_to(focus.global_position) if focus else INF
    if distance>HAIL:
        focus=null
    if duck.state==Duck.REST and not _thrower:
        if duck.source and duck.source.global_position.distance_squared_to(boat._centre)>66.*66.:
            duck.moor(null)
        if focus and (not duck.source or (duck.source.ship!=focus.ship and distance<24.)):
            duck.moor(focus)

func _animate(dt: float,at: Vector3) -> void:
    var eye:=at+Vector3.UP*(1.39 if boat.active else .21)
    var sky=boat.game.city.weather
    for g in guests:
        var d:=g.global_position.distance_squared_to(at)
        if d>73.*73.:
            if g.visible:
                g.hide()
            continue
        g.perform(dt,eye,d,audio.mouth(g),sky.rain,sky.daylight)

func _respond(g: Guest,id: String,angry:=false,joy:=false) -> void:
    _last=g
    _reply=4.2
    g.answer(angry,joy)
    audio.say(g,id)

func _note(line: String,seconds:=3.6) -> void:
    _receipt=line
    _receipt_time=seconds

func _offer(g: Guest,hard: bool) -> void:
    if duck.state!=Duck.REST:
        return
    if duck.source and duck.source.ship==g.ship:
        g=duck.source
    elif duck.source!=g:
        duck.moor(g)
    _thrower=g
    _crash=hard
    _wind=.115 if hard else .59
    _reserved=null

# Called only by the existing significant impulse branch. Moorings and
# shore hits are deliberately silent. One glancing scrape may span many
# sweep hits; the deck treats it as one incident.
func contact(index: int,closing: float,slip: float) -> void:
    if index<0 or index>=fleet._ships.size():
        return
    var s:=fleet._ships[index]
    _create(s)
    var g:=_choose(boat._centre,s)
    if not g or (_contact>.0 and _last and _last.ship==s):
        return
    var story: Dictionary=_history[s]
    story.hits+=1
    story.mad=true
    _reserved=null
    _ask=.0
    _truce=.0
    _last=g
    _reply=5.8
    _salute=.0
    _contact=3.45
    _cooldown=.14
    var heavy:=closing>=6.8
    for person: Guest in _decks[s]:
        person.jolt(clampf((closing+.21*slip)/15.,.26,1.),person==g)
    var shout:=g.hit if heavy else ("pf_3" if g.female else "pm_4")
    if story.hits>1:
        shout="nb_wieder_w" if g.female else "nb_wieder_m"
    audio.say(g,shout)
    if heavy and s.hull.name=="Lisbeth":
        for companion: Guest in _decks[s]:
            if companion!=g:
                _witness=companion
                _aside=audio.left+.07
    if heavy:
        if duck.state==Duck.REST:
            _offer(g,true)
        elif duck.state==Duck.DECK:
            duck.overboard(boat)
            audio.quack(duck.global_position,1.32)
    if story.hits>1 and not _bucket:
        _bucket=g
        _douse=1.69

# An explicit glance, never an automatic camera grab. The normal arm
# clearance, camera mode, manual override and free steering still apply.
func look(dt: float) -> bool:
    if glance<=.0:
        return false
    glance=maxf(.0,glance-dt)
    if not is_instance_valid(_watch) or not _watch.visible or boat.cam._turn_input>.0 or boat.game.streit.selected!=boat.game.streit.HANDS:
        glance=.0
        return false
    var point:=_watch.global_position+Vector3.UP*.36
    if _watch is Guest:
        point=_watch.eyes_world()
    var offset: Vector3=point-boat._centre
    var r:=Vector2(offset.x,offset.z).length()
    if r>65. or r<1.6:
        glance=.0
        return false
    var eyes: bool=boat._eyes
    var desired:=atan2(offset.x,offset.z)+(.0 if eyes else _side)
    var error:=wrapf(desired-boat.cam.yaw,-PI,PI)
    var pitch:=atan2(offset.y-(1.4 if eyes else 2.62),r+(.0 if eyes else 8.))
    boat.cam.yaw+=clampf(error*(1.-exp(-dt*5.7)),-dt*3.25,dt*3.25)
    boat.cam.pitch=lerpf(boat.cam.pitch,clampf(pitch-.087,-.37,.19),1.-exp(-dt*5.5))
    return true

func signal_key(k: Key) -> void:
    if k==KEY_2:
        if glance>.0:
            glance=.0
            return
        _watch=duck if duck.state==Duck.FLOATING else focus
        if _watch:
            var local: Vector3=boat.hull.to_local(_watch.global_position)
            _side=-.325 if local.x>=.0 else .325
            glance=4.8
            boat.cam._turn_input=.0
        return
    if _cooldown>.0:
        return
    _select()
    _witness=null
    _cooldown=.39
    if k==KEY_Q or k==KEY_1:
        audio.toot(boat.hull.global_position,k==KEY_1)
    if not focus:
        if duck.state==Duck.FLOATING:
            audio.quack(duck.global_position)
        return
    var g:=focus
    var story: Dictionary=_history[g.ship]
    if k==KEY_Q or k==KEY_4:
        _salute=1.38
        _pardon=k==KEY_4
    if k==KEY_4:
        _truce=2.1
        if _bucket:
            _bucket.hold_pail(.0)
        _bucket=null
        _douse=.0
        story.mad=false
        _respond(g,"nb_r_sorry_w" if g.female else "nb_r_sorry_m")
        _cooldown=.8
    elif k==KEY_1:
        _reserved=null
        _truce=.0
        story.teased+=1
        story.mad=true
        var rude:="nb_r_frech_w" if g.female else "nb_r_frech_m"
        if story.teased%2==0:
            rude="nb_o_boes_w" if g.female else "nb_o_boes_m"
        _respond(g,rude,true)
        if not water.active and not _bucket:
            _bucket=g
            _douse=1.46
        _cooldown=.89
    elif duck.state==Duck.DECK and distance<=RANGE:
        duck.relay(g)
        audio.quack(duck.global_position,1.12)
        _cooldown=1.34
        _last=g
        _reply=3.
    elif story.mad:
        _respond(g,"nb_glotz_w2" if g.female else "nb_glotz_m2",true)
    else:
        var line:=g.hello
        if story.greeted:
            line="nb_hi_w1" if g.female else "nb_hi_m2"
        story.greeted=true
        _respond(g,line)
        if duck.state==Duck.REST:
            _reserved=g
            _ask=6.5
        _cooldown=1.05

func _bucket_play(dt: float) -> void:
    if _bucket:
        _douse-=dt
        _bucket.hold_pail(smoothstep(.0,.79,1.32-_douse))
        if _douse<=.0:
            var gap:=_bucket.global_position.distance_to(boat._centre)
            if gap<BUCKET:
                water.launch(_bucket,boat)
                _witness=null
            _bucket.hold_pail(.0)
            _bucket=null
    var before:=water.wet
    water.tick(dt,boat)
    if before<water.wet and _last==water.source and _truce<=.0:
        _respond(_last,"nb_lach_w1" if _last.female else "nb_lach_m1",false,true)
        _last.laugh()
    if _witness:
        _aside-=dt
        if _aside<=.0:
            if _witness.global_position.distance_squared_to(boat._centre)<35.*35.:
                var aside:="nb_lach_w1" if _witness.female else "nb_lach_m1"
                _witness.laugh()
                audio.say(_witness,aside)
            _witness=null

func _play_catch(dt: float) -> void:
    if _reserved:
        _ask-=dt
        if _ask<=.0:
            _reserved=null
        elif _reserved.global_position.distance_to(boat._centre)<RANGE:
            _offer(_reserved,false)
    if _thrower:
        _wind-=dt
        _thrower.release_duck(1.-clampf(_wind/.59,.0,1.))
        if _wind<=.0:
            if _crash or _thrower.global_position.distance_to(boat._centre)<RANGE+2.:
                duck.cast_off(boat,_crash)
                audio.quack(duck.global_position,1.28 if _crash else 1.)
            else:
                _thrower.release_duck(.0)
            _thrower=null
    var previous:=duck.state
    duck.tick(dt,boat)
    if duck.state!=previous:
        if duck.state==Duck.FLOATING:
            audio.quack(duck.global_position,.81)
        elif duck.state==Duck.SCOOP:
            audio.quack(duck.global_position,.94)
            _note("Käpt’n Schorsch an Bord",4.)
            _recent=6.6
        elif duck.state==Duck.REST and previous==Duck.PASS:
            var g:=duck.source
            var title:=String(g.ship.hull.name)
            var fresh:=not passes.has(title)
            passes[title]=true
            _history[g.ship].mad=false
            _respond(g,"nb_danke_w" if g.female else "nb_tschau_m2",false,true)
            var count:="%d von %d Wimpeln"%[passes.size(),fleet._ships.size()]
            _note("Entenpost   ·   "+count if fresh else "Schon da   ·   "+title)
            if fresh and passes.size()==fleet._ships.size():
                _note("Entenpost   ·   Alle neun Wimpel!",6.)
    if duck.state==Duck.FLOATING and duck.global_position.distance_squared_to(boat._centre)>115.*115.:
        duck.moor(null)

func tick(dt: float) -> void:
    if dt<=.0:
        return
    _cooldown=maxf(.0,_cooldown-dt)
    _reply=maxf(.0,_reply-dt)
    _contact=maxf(.0,_contact-dt)
    _truce=maxf(.0,_truce-dt)
    _recent=maxf(.0,_recent-dt)
    _salute=maxf(.0,_salute-dt)
    _receipt_time=maxf(.0,_receipt_time-dt)
    audio.tick(dt,boat.hull.global_position)
    _local(boat._centre)
    _select()
    _animate(dt,boat._centre)
    _play_catch(dt)
    _bucket_play(dt)
    pennants.tick(dt,passes,boat.speed)

func prompt() -> Array:
    var result:=[]
    if focus:
        var story: Dictionary=_history[focus.ship]
        if duck.state==Duck.DECK and distance<=RANGE:
            var same:=duck.source and duck.source.ship==focus.ship
            result.append(["Q","Zurückwerfen" if same else "Weiterwerfen"])
        elif duck.state==Duck.REST and not story.mad and not _reserved and not _thrower:
            result.append(["Q","Ente fangen" if distance<=RANGE else "Grüßen"])
        if story.mad or _bucket:
            result.append(["4","Sorry!"])
        if not _bucket and not water.active:
            result.append(["1","Frech hupen"])
    if focus or duck.state==Duck.FLOATING:
        result.append(["2","Geradeaus" if glance>.0 else "Hinsehen"])
    return result

func _bearing(point: Vector3) -> String:
    var local: Vector3=boat.hull.to_local(point)
    var side:="links" if local.x>.0 else "rechts"
    if absf(local.x)<.21*absf(local.z):
        return "voraus" if local.z>.0 else "achtern"
    return "hinten "+side if local.z< -absf(local.x)*.58 else side

func _detail() -> String:
    if duck.state==Duck.FLOATING:
        return "Ente   ·   %d m %s   ·   Nah ran!"%[ceili(duck.global_position.distance_to(boat._centre)),_bearing(duck.global_position)]
    if _bucket:
        return "Achtung, Eimer!" if distance<BUCKET else "Auf Abstand"
    if _receipt_time>.0:
        return _receipt
    if _reserved:
        return "Zum Fangen näher ran"
    if duck.state==Duck.DECK:
        if focus and distance>RANGE:
            return "Auf %d m ran, dann Q werfen"%int(RANGE)
        if not focus:
            return "Q   Am nächsten Schiff weiterwerfen"
        return "Entenpost"
    if duck.state==Duck.PASS:
        return "Ente unterwegs"
    if duck.state==Duck.AIR or _thrower:
        return "Ente im Anflug!"
    if focus:
        return "%d m   ·   %s"%[ceili(distance),_bearing(focus.global_position)]
    return ""

func draw(d) -> bool:
    if d._caption_left>.0 or boat.game.hide_hud:
        return false
    if boat.game.streit.selected!=boat.game.streit.HANDS:
        return false
    var g:=audio.talking if audio.left>.0 else focus
    if not g and _receipt_time<=.0 and _recent<=.0 and duck.state!=Duck.FLOATING:
        return false
    var wide: bool=d.size.x>855.
    var px:=16 if d.size.x>=1080. else 14
    var small:=px-2
    var nameplate:=g.call_name+"   /   "+String(g.ship.hull.name) if g else "MONA"
    var right:=_detail()
    var display:=prompt()
    var tip:=""
    for pair in display:
        tip+=("      " if tip else "")+pair[0]+"   "+pair[1]
    var speech:=audio.subtitle
    var room: float=minf(d.size.x*.62,d.size.x-430.)
    var first: float=d.width(nameplate,small,true)+31.+d.width(right,small,true)
    var width: float=maxf(first,d.width(speech,px,true)+4.)
    if not wide:
        width=maxf(width,d.width(tip,small,true))
    var wrap: bool=width>room and not speech.is_empty()
    var second:=""
    if wrap:
        var cut:=speech.find(" ",int(speech.length()*.38))
        if cut>0:
            second=speech.substr(cut+1)
            speech=speech.left(cut)
            width=maxf(first,maxf(d.width(speech,px,true),d.width(second,px,true)))
    var height:=34.+(22. if speech else .0)+(20. if second else .0)+(19. if tip and not wide else .0)
    var box:=Rect2(Vector2((d.size.x-width-30.)*.5,d.size.y*.955-47.-height).round(),Vector2(width+30.,height))
    d._play_overlay._panel(box)
    d.draw_rect(Rect2(box.position+Vector2(1.,6.),Vector2(3.,height-12.)),d.AMBER if not g else g.colour)
    var pos:=box.position+Vector2(15.,22.)
    d.words(nameplate,pos,small,d.AMBER,true)
    d.words(right,Vector2(box.end.x-15.-d.width(right,small,true),pos.y),small,d.AQUA,true)
    for row in [speech,second]:
        if row:
            pos.y+=21.
            d.words(row,pos,px,d.LIGHT,true)
    if not wide and tip:
        d.words(tip,pos+Vector2(.0,19.),small,d.LIGHT,true)
    if wide and not display.is_empty():
        if d.size.x>=1100. and display.size()<4:
            display.append(["I","Übernehmen" if boat._guide else "Kurs"])
        if d.size.x>1040. or display.size()<3:
            display.append(["F","Schwimmen"])
        d._legend(display,.0,.0)
        return true
    return false

# Pilot.helm already owns the steering grip. On an explicit greeting or
# apology, lift just the free hand from the sampled pose and return it to
# the *current* wheel angle. Neither the passenger's pose nor any saved
# animation is edited. Hard steering immediately takes priority.
func respond_at_helm() -> void:
    if _salute<=.0 or boat._eyes or boat.game.streit.selected!=boat.game.streit.HANDS:
        return
    var actor=boat.player.avatar
    var arm: Array=actor._arms[0]
    var hand: Vector3=actor.matrices[arm[2]].origin
    var shoulder: Vector3=actor.matrices[arm[0]].origin
    var amount:=smoothstep(.0,.36,_salute)*(1.-smoothstep(1.05,1.38,_salute))
    amount*=1.-smoothstep(.19,.62,absf(boat.steer))
    var swing:=.152*sin(_salute*13.) if not _pardon else .0
    var aim:=shoulder+Vector3(.228+swing,.288,.188)
    if _pardon:
        aim=shoulder+Vector3(.028,.114,.362)
    actor._chain(arm,hand.lerp(aim,amount),Vector3(.56,-.44,-.38))
    for j in [arm[0],arm[1],arm[2]]+arm[3]:
        RenderingServer.skeleton_bone_set_transform(actor.skeleton,j,actor.matrices[j]*actor.model.inverse[j])

func pilot_look() -> Vector3:
    if boat._eyes or boat.game.streit.selected!=boat.game.streit.HANDS:
        return Vector3.INF
    if duck.state==Duck.AIR:
        return duck.global_position+Vector3.UP*.28
    if focus and (_salute>.0 or glance>.0 or _contact>2.66):
        return focus.eyes_world()
    return Vector3.INF
