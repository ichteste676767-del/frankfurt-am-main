extends Node3D
## A walking band, not an escort failure condition. A detour, a train ride
## or a visit to a shop may interrupt the route without losing a verse.
const Route=preload("res://nachtzug/weg.gd")
const Partner=preload("res://nachtzug/paar.gd")
const Music=preload("res://nachtzug/dosenmusik.gd")
const Voices=preload("res://nachtzug/stimmen.gd")
enum {WAIT,WALK,INVITE,PARADE,COUNT,ROUND,AFTER}
var path:=Route.new()
var music:=Music.new()
var talk:=Voices.new()
var hedi: Partner
var egon: Partner
var game
var jobs
var loud:=false
var leap:=false
var steps:=0
var result:=0
var phase:=WAIT
var progress:=.0
var _sign:=1
var _near_egon:=false
var _offer:=""
var _time:=.0
var _last:=Vector3.INF
var _pace:=.0
var _follow:=.0
var _along:=.0
var _guide:=.0
var _partner:=.0
var _angle:=.0
var _spin:=.0
var _since_jump:=1.
var _since_tin:=.0
var _floor: Transform3D
var _lamp: OmniLight3D
var _flash:=.0
var _jukebox:=-1
var _closed:=false
var _stay:=.0
var _ready_step:=false
var _replay:=false
var _framed:=false
var _manual_view:=false
var _gaze:=Vector3.INF
var _lane:=-.89
var _passing:=-.89
var _scan:=.0
var _looks: Array=[]
var _focus:=Vector3.INF

func setup(owner_jobs) -> void:
    name="Scheidungswalzer"
    game=owner_jobs.game
    jobs=owner_jobs
    global_transform=Route.Station.FRAME
    path.setup(game)
    _replay=jobs.active in jobs.done
    game.player.stepped.connect(_step)
    game.departing.connect(_offstage)
    _goal(path.nodes[0],"Gleis 12 · Mit M → Z → Enter einfahren")
    if game.nav.promenade: game.nav.set_pin(Vector3.INF,"")
    if jobs.finales:
        var count:=0
        for i in 4:
            if jobs.finales & (1<<i): count+=1
        var song:=PackedStringArray()
        for tone in jobs.melody: song.append(Music.NAMES[tone])
        game.hud.notice("Euer Walzer   %s   ·   %d/4 Schlussbilder"%[" · ".join(song),count],4.)

func _goal(where: Vector3,what: String) -> void:
    jobs.target=where
    jobs.objective=what

func _change(next: int) -> void:
    phase=next
    jobs.stage=phase
    _time=.0
    _offer=""
    _ready_step=false

func _foot() -> bool:
    if game.handy.active or game.kater.active or game.sprueche.active: return false
    var district=game.nachtleben.viertel
    if district and (district.story.active or district.kiez.joined): return false
    return game.player.state=="foot" and not game.club.in_club and not game.fahren.active \
        and not game.hbf.at_counter() and not game.hbf.ride.active and not game.rad.active \
        and not game.lens_scope.engaged and not game.wohnung.active and not game.musikant.active \
        and not game.kaiser.active and not game.gleis.active and not game.nachtleben.active \
        and not game.markt.active and game.ordnung.level()==0 and game.streit.selected==game.streit.HANDS

func _cast(first: bool) -> Partner:
    var actor:=Partner.new()
    add_child(actor)
    actor.setup(first)
    return actor

func _hide_pair() -> void:
    _clear_looks()
    if hedi and hedi.visible: hedi.rest()
    if egon and egon.visible: egon.rest()
    if _lamp: _lamp.hide()

func _offstage() -> void:
    _release()
    _hide_pair()
    _last=Vector3.INF
    _ready_step=false
    _offer=""

func _offer_action(words: String) -> void:
    if game.linse.active: return
    _offer=words
    game.prompt=words

func use() -> bool:
    if _offer=="" or game.prompt!=_offer or not _foot(): return false
    var player: Vector3=game.player.global_position
    match phase:
        WAIT:
            if player.distance_to(path.nodes[0])>2.65: return false
            _change(WALK)
            talk.start(_replay)
            hedi.wave()
            music.hit(hedi.global_position,3)
        INVITE:
            var person:=egon if _near_egon else hedi
            if player.distance_to(person.global_position)>2.94: return false
            talk.cut(game.hud)
            loud=_near_egon
            if loud:
                _change(PARADE)
                talk.cheers()
                _guide=path.choice
                _partner=path.choice
                egon.wave()
            else:
                _count_in()
        PARADE:
            if player.distance_to(path.nodes[-1])>4.24 or not game.gleis._inside: return false
            talk.cut(game.hud)
            _count_in()
        _: return false
    game.prompt=""
    return true

func _waiting(dt: float,p: Vector3,free: bool) -> bool:
    var at:=path.nodes[0]
    var d:=at.distance_to(p)
    var message:="Gleis 12 · Mit M → Z → Enter einfahren"
    if game.hbf.ride.active: message="E zum Aussteigen · Zu Hedi auf Gleis 12"
    elif d<155.: message="Hedi mit dem roten Koffer · Gleis 12"
    _goal(at,message)
    if d>42. or game.hbf.ride.active:
        _hide_pair()
        return false
    if not hedi: hedi=_cast(true)
    if free and d<8.5:
        if talk.once("wave"):
            hedi.wave()
            music.hit(at,3)
        talk.hello(_replay)
    if free and d<2.58 and absf(p.y-at.y)<1.02:
        _offer_action("Hedi beim Entheiraten helfen")
    hedi.pose(dt,at,p+Vector3.UP*1.6,p,.0)
    return free and d<10.

func _note() -> int:
    if progress<path.exit: return 0
    if progress<path.street: return 3
    if progress<path.arcade: return 2
    if progress<path.choice: return 4
    if progress<path.north: return 1
    return 5

func _hopping(jump: bool) -> void:
    if not jump: return
    music.add(hedi.global_position,_note())
    hedi.cans.strike(music.notes)
    hedi.wave()
    if egon and egon.visible: egon.wave()
    game.hud.notice("Dosenmusik    "+music.phrase(),1.72)

func _march_text(d: float) -> String:
    if phase==PARADE:
        if d<path.north-5.: return "Mit Egon durch die Passage zur Taunusstraße"
        if d<path.pub-5.: return "Rechts ins Gleis 13 · Zur Tanzfläche"
        return "Im Gleis 13 · Vor der Theke antreten"
    if d<path.exit+10.: return "Hedi folgen · Springen spielt einen Ton"
    if d<path.bell: return "An der 16 vorbei · Spring für die Melodie"
    if d<path.arcade-27.:
        return "Kaiserstraße · Spring für drei eigene Töne" if music.motif.size()<3 else "Hedi folgen · "+music.phrase()
    if d<path.arcade+4.: return "Links in die Kaiserpassage"
    return "Zu Egon mit den Blumen · Bei Silberbild"

func _walk_point(d: float,lane: float) -> Vector3:
    var width:=smoothstep(.0,4.6,path.door(d))
    width*=smoothstep(.0,3.8,absf(d-309.2)-5.8)
    width*=smoothstep(.0,2.4,d)
    width*=lerpf(.61,1.,smoothstep(path.street-2.,path.street+2.,d))
    return path.point(d)+path.side(d)*width*lane

# Pick the least crowded strip between the two surveyed walking lines.
# Only Hedi changes lanes. A commuter on their own errand keeps priority.
func _pass(dt: float,d: float) -> Vector3:
    _scan-=dt
    if _scan<=.0:
        _scan=.13
        var check_at:=d+clampf(_pace*.42,-1.8,2.38)
        var centre:=path.point(check_at)
        var hall:=check_at<path.exit
        var group: Array=game.hbf.people.people if hall else game.leben.nearby(centre,3.8)
        var nearby:=PackedVector3Array()
        for person in group:
            var pos: Vector3=person.global_position
            if centre.distance_squared_to(pos)>14.44: continue
            if hall:
                pos+=Route.Station.AXES*Vector3(person.motion.x,.0,person.motion.y)*.37
            else:
                pos+=person.velocity*.37
            nearby.append(pos)
        var score:=INF
        var want:=-.89
        for lane: float in [-.89,-.58,-.26,.0]:
            var at:=_walk_point(check_at,lane)
            var cost:=absf(lane+.89)*.19+absf(lane-_passing)*.083
            for other in nearby:
                cost+=1.-smoothstep(.15,.83,at.distance_to(other))
            if cost<score:
                want=lane
                score=cost
        _passing=want
    _lane=move_toward(_lane,_passing,dt*1.52)
    return _walk_point(d,_lane)

func _meet_point(first: bool) -> Vector3:
    return game.city.sectors.kaiser.to_global(Route.BOOTH+Vector3.RIGHT*(-1.42 if first else 1.42))

func _track(dt: float,d: float,start: float,stop: float,moved: bool) -> void:
    # Drift between jogging and waiting instead of restarting a walk cycle
    # every time the player slows down. Approach sliding doors together.
    var paired:=phase==PARADE
    var door:=path.door(d)
    var lead:=lerpf(1.47,4.27 if paired else 3.63,smoothstep(1.,9.,door))
    if paired and d>path.north:
        lead+=1.55*smoothstep(path.north,path.north+2.,d)*(1.-smoothstep(path.north+4.,path.north+9.,d))
    var want:=clampf(d+lead,start,stop)
    if moved or absf(want-_guide)>31.:
        _guide=want
        _pace=.0
        _along=d
        _follow=.0
    _follow=lerpf(_follow,clampf((d-_along)/maxf(.001,dt),-5.8,5.8),1.-exp(-dt*12.))
    _along=d
    var delta:=want-_guide
    var speed:=clampf(_follow+delta*3.35,-5.7,6.36)
    if absf(speed)<.19: speed=.0
    _pace=move_toward(_pace,speed,dt*12.4)
    _guide=clampf(_guide+_pace*dt,start,stop)
    # Two abreast at narrow portals. Never make the second person run
    # through the player when the first one yields at the threshold.
    var spread:=smoothstep(.0,6.,door)*smoothstep(.0,5.,stop-_guide)
    _partner=maxf(start,_guide-1.54*spread)

func _wet(d: float) -> float:
    return game.city.weather.rain if (d>path.exit and d<path.arcade or d>path.north and d<path.pub) else .0

func _band(dt: float,p: Vector3,free: bool,jump: bool,moved: bool) -> bool:
    var second:=phase==PARADE
    var start:=path.choice if second else .0
    var stop:=path.end if second else path.choice
    var at:=path.point(stop)
    progress=clampf(path.project(p),start,stop)
    var gap:=p.distance_to(path.point(progress))
    var goal:=path.guide(progress,stop)
    if gap>9.: goal=path.point(progress)
    _goal(goal,_march_text(progress))
    if gap>27. or absf(p.y)>4.:
        _goal(at,"Zum Gleis 13 · M → R" if second else "Zu Egon in der Kaiserpassage · M → E")
        _hide_pair()
        return false
    if not hedi: hedi=_cast(true)
    if (second or p.distance_to(at)<35.) and not egon: egon=_cast(false)
    _track(dt,progress,start,stop,moved or not hedi.visible)
    var lead: Vector3
    var eye:=p+Vector3.UP*1.59
    if second:
        lead=path.point(_guide)-path.side(_guide)*.415
        var other:=path.point(_partner)+path.side(_partner)*.415
        var w:=smoothstep(path.choice,path.choice+5.9,_guide)
        lead=_meet_point(false).lerp(lead,w)
        other=_meet_point(true).lerp(other,w)
        var s:=smoothstep(stop-2.34,stop,_guide)
        var across: Vector3=game.gleis.venue.global_basis.x
        lead=lead.lerp(at+across*.85,s)
        other=other.lerp(at-across*.85,s)
        egon.pose(dt,lead,eye,p,_wet(_guide))
        hedi.pose(dt,other,eye,p,_wet(_partner))
        if free and game.gleis._inside and p.distance_to(at)<5.4: talk.pub()
        if _guide>stop-.67 and p.distance_to(at)<3.97 and game.gleis._inside:
            _goal(at,"Gleis 13 · Den Scheidungswalzer eröffnen")
            if free and game.gleis.target=="":
                _offer_action("Armin um Ruhe bitten")
    else:
        lead=_pass(dt,_guide)
        lead=lead.lerp(_meet_point(true),smoothstep(stop-4.1,stop,_guide))
        hedi.pose(dt,lead,eye,p,_wet(_guide))
        if absf(hedi.position.x)<4.: game.hbf.tor.request(hedi.position)
        if egon:
            if p.distance_to(at)<38.:
                egon.pose(dt,_meet_point(false),eye,p,.0)
                if p.distance_to(at)<12. and talk.once("egon"): egon.wave()
            else:
                egon.rest()
        if free and gap<8.: talk.road(progress,path,game.player.pace>4.,game.city.weather.rain>.3,not music.motif.is_empty())
        if _guide>stop-.37 and p.distance_to(at)<5.4 and free:
            _change(INVITE)
            talk.cut(game.hud)
            talk.reunion()
            return true
    if free and gap<8.:
        _hopping(jump)
        _since_tin-=dt
        if _since_tin<=.0 and absf(_pace)>1.05:
            music.hit(hedi.global_position,_note(),.046)
            _since_tin=1.48+fposmod(_guide,1.43)
    return free and gap<9.

func _choose(dt: float,p: Vector3,free: bool) -> bool:
    var mid: Vector3=game.city.sectors.kaiser.to_global(Route.BOOTH)
    var distance:=p.distance_to(mid)
    if distance>23.:
        _goal(mid,"Zurück zu Hedi und Egon · Kaiserpassage")
        _hide_pair()
        return false
    var a:=_meet_point(true)
    var b:=_meet_point(false)
    var diff:=p.distance_to(a)-p.distance_to(b)
    if absf(diff)>.17: _near_egon=diff>.0
    var here:=b if _near_egon else a
    var eye:=p+Vector3.UP*1.58
    hedi.pose(dt,a,eye if not _near_egon else b+Vector3.UP*1.59,p,.0)
    egon.pose(dt,b,eye if _near_egon else a+Vector3.UP*1.55,p,.0)
    _goal(here,"Geh zu Hedi für einen stillen Walzer oder zu Egon für die Kneipenrunde.")
    # Leave E to the photo booth and café while the player is at a counter.
    if free and p.distance_to(here)<2.78 and absf(p.y-here.y)<1.1 and game.kaiser._choice.is_empty():
        _offer_action("Egon · Alle ins Gleis 13" if _near_egon else "Hedi · Hier unter uns tanzen")
    return free and distance<8.

func _count_in() -> void:
    _change(COUNT)
    if music.motif.is_empty() and not jobs.melody.is_empty():
        music.motif.assign(jobs.melody)
    while music.motif.size()<3:
        music.motif.append(Music.DEFAULT[music.motif.size()])
    var venue=game.gleis.venue if loud else game.city.sectors.kaiser
    _floor=venue.global_transform*Transform3D(Basis.IDENTITY,Route.FLOOR if loud else Route.BOOTH)
    _angle=.0
    var bag:=_floor*Transform3D(Basis(Vector3.UP,.27),Vector3(-1.28 if loud else 1.25,.041,-.42))
    hedi.put_down(bag)
    egon.put_down(bag*Transform3D(Basis(Vector3.RIGHT,-1.12),Vector3(.0,.617,.13)))
    talk.opening(loud)
    if loud:
        _jukebox=game.gleis.music.selected
        if _jukebox>=0: game.gleis.music.stop()
        _crowd("clap",2.4)
    else:
        _lamp=OmniLight3D.new()
        _lamp.light_color=Color("f9edda")
        _lamp.omni_range=7.
        _lamp.light_energy=.0
        _lamp.light_volumetric_fog_energy=.0
        _lamp.hide()
        add_child(_lamp)
        _lamp.global_position=_floor*Vector3(2.56,1.92,1.64)

func _crowd(what: String,duration: float) -> void:
    var cast=game.gleis.cast
    if not loud or not cast or not cast.on or game.gleis.active: return
    for id: String in ["Kalle","Rita","Cem","Neda"]:
        var guest=cast.guest(id)
        guest.react("cheer" if what=="clap" and id=="Cem" else what,duration)
        guest.point(_floor.origin+Vector3.UP*1.45,duration)
    if what=="cheer": cast.toast()

func _clear_looks() -> void:
    for who in _looks:
        if is_instance_valid(who) and who.shared_attention==_focus:
            who.shared_attention=Vector3.INF
    _looks.clear()

# Curiosity at the photo booth uses the pedestrian's existing gaze layer.
# Never seize a phone conversation, a crossing, or another person's focus.
func _glances(dt: float) -> void:
    _scan-=dt
    if loud or _scan>.0: return
    _scan=.24
    _clear_looks()
    _focus=_floor.origin+Vector3.UP*1.32
    for who in game.leben.nearby(_floor.origin,5.63):
        if who.busy or who.down or who.shared_attention.is_finite(): continue
        if who.global_basis.z.dot(who.global_position.direction_to(_focus))<.27: continue
        who.shared_attention=_focus
        _looks.append(who)
        if _looks.size()>=4: break

func _release() -> void:
    if not _framed: return
    _framed=false
    if game.player.avatar.attention==_gaze: game.player.avatar.attention=Vector3.INF
    if game.camera._dancer==_floor.origin: game.camera.conversation(Vector3.INF)

# Use the existing dance camera with its obstacle sweep, first-person and
# neutral-optics settings. A manual pan stays in charge until the bow.
func _frame(dt: float,p: Vector3) -> void:
    var camera=game.camera
    if camera._turn_input>1.05 or game.linse.active:
        _manual_view=true
    if _manual_view or camera.mode>1 or camera.movement_amount<=.0:
        _release()
        return
    var towards:=_floor.origin-p
    if towards.length_squared()<.74: return
    _framed=true
    _gaze=_floor.origin+Vector3.UP*1.35
    if game.player.pace<.27:
        game.player.turn_to(atan2(towards.x,towards.z),dt,4.4)
        game.player.avatar.attention=_gaze
    camera.conversation(Vector3.INF,_floor.origin)

func _step(point: Vector3,_speed: float) -> void:
    if phase!=COUNT or not _ready_step or point.distance_to(_floor.origin)>4.8 or not _foot(): return
    _ready_step=false
    steps+=1
    _sign=1 if _floor.basis.x.dot(game.player.velocity)>=.0 else -1
    music.turn(_floor.origin,_sign,steps-1)
    hedi.cans.strike(steps-1)
    if steps==3:
        _change(ROUND)
        music.start(loud)
        _crowd("cheer",3.1)
        if _lamp: _flash=.18

func _couple(dt: float,p: Vector3) -> void:
    var centre:=_floor.origin
    var pose:=phase==AFTER
    var gather:=smoothstep(.0,1.22,_time) if phase==COUNT else 1.
    var radius:=lerpf(.85 if loud else 1.42,.326,gather)
    var beat:=music.beat
    if phase==ROUND:
        var w:=smoothstep(.0,1.4,beat)*(1.-smoothstep(20.3,23.8,beat))
        _spin=move_toward(_spin,_sign*(1.94 if loud else 1.64)*w,dt*4.85)
        _angle+=dt*_spin*(1.+.21*cos(beat*TAU/3.))
        radius+=.018*sin(beat*TAU)
        centre+=_floor.basis.z*.142*sin(beat*TAU/6.)
    var hug:=.0
    if pose:
        if leap:
            radius+=smoothstep(.0,1.32,_time)*.322
        else:
            hug=smoothstep(.18,.93,_time)*(1.-smoothstep(2.28,3.37,_time))
            radius+=.32*smoothstep(2.59,3.96,_time)-.126*hug
    var across:=_floor.basis*Vector3(cos(_angle),.0,sin(_angle))
    var a:=centre-across*radius
    var b:=centre+across*radius
    var clasp:=centre+across.cross(Vector3.UP)*(-.46)+Vector3.UP*(1.29+.042*sin(beat*TAU/3.))
    var weight:=not pose and (phase==ROUND or _time>.97)
    hedi.artist.hand=clasp-across*.056
    egon.artist.hand=clasp+across*.056
    var inner:=across.cross(Vector3.UP)*.191
    hedi.artist.back=b+inner-across*.124+Vector3.UP*egon.artist.height*.755
    egon.artist.back=a+inner+across*.124+Vector3.UP*hedi.artist.height*.639
    # A quiet last bar ends in an embrace. A jump gives the two an
    # exuberant, separate bow instead. Both can go home on their own terms.
    for actor: Partner in [hedi,egon]:
        actor.artist.partner_height=egon.artist.height if actor==hedi else hedi.artist.height
        actor.artist.reach=hug
        actor.artist.embrace=hug
        actor.artist.partner_at=Vector3(.0,.0,2.*radius)
    var eye:=p+Vector3.UP*1.58
    var bow:=pose and _time<9.5 and (leap or _time>3.32)
    hedi.pose(dt,a,eye if bow else b+Vector3.UP*egon.artist.height*.93,p,.0,weight,weight)
    egon.pose(dt,b,eye if bow else a+Vector3.UP*hedi.artist.height*.93,p,.0,weight,weight)
    if _lamp:
        _flash=maxf(.0,_flash-dt)
        _lamp.visible=_flash>.0
        _lamp.light_energy=3.15*smoothstep(.0,.15,_flash)

func _dance(dt: float,p: Vector3,free: bool,jump: bool) -> bool:
    var mid:=_floor.origin
    var d:=mid.distance_to(p)
    var here: bool=d<5.24 and (not loud or game.gleis._inside)
    if not here or not free:
        _clear_looks()
        _release()
        _goal(mid,"Zurück auf die Tanzfläche · Gleis 13" if loud else "Zurück zu Silberbild · Kaiserpassage")
        _ready_step=false
        if d>19.: _hide_pair()
        elif free: _couple(dt,p)
        return false
    if phase==COUNT:
        _goal(Vector3.INF,"Drei Schritte vorm Paar · %d/3   ·   %s"%[steps,music.phrase()])
        _ready_step=_time>.88
    elif phase==ROUND:
        _glances(dt)
        _frame(dt,p)
        # The duet shot orbits the player, but the movement axes retain
        # the previous yaw. Read the actual direction assigned to A / D.
        var sideways: float=game.camera.movement(Vector2.RIGHT).dot(game.player.velocity)
        var direction:=signi(roundi(sideways))
        if absf(sideways)>.93 and direction!=_sign and music.beat>1.:
            _sign=direction
        if jump and music.beat<Music.LENGTH-1:
            leap=true
            hedi.cans.shower(mid,1.54)
            _crowd("cheer",2.62)
            music.hit(mid,5,.31)
            if _lamp: _flash=.19
        _goal(Vector3.INF,"A / D zum Drehen · Spring für Konfetti")
        music.tick(dt,mid+Vector3.UP*.86,1.,_sign)
        if music.beat>=5. and talk.once("rings"): talk.secret()
        if music.beat>=12. and talk.once("toast"):
            _crowd("clap",4.8)
            if _lamp: _flash=.17
        if music.beat>=Music.LENGTH:
            if _lamp: _flash=.19
            _crowd("cheer",3.1)
            _clear_looks()
            if leap: _release()
            _change(AFTER)
            talk.last(loud,leap)
            if leap: hedi.wave()
            result=1<<((2 if loud else 0)+(1 if leap else 0))
            _stay=13.
    _couple(dt,p)
    return true

func tick(dt: float) -> void:
    var p: Vector3=game.player.global_position
    var moved:=p.distance_squared_to(_last)>64.
    _last=p
    _offer=""
    var free:=_foot()
    if free: _time+=dt
    _since_jump+=dt
    var jump: bool=free and game.player.velocity.y>3.7 and _since_jump>.55 and not moved
    if jump: _since_jump=.0
    if phase!=WAIT or p.distance_squared_to(path.nodes[0])<52.*52.:
        music.warm(game.klang.mix)
    if loud and phase in [COUNT,ROUND] and free and game.gleis._inside and p.distance_to(_floor.origin)<5.24:
        # Leave Armin a breath between lines without starting an unrelated
        # counter exchange in it. The next ambient line remains due.
        game.gleis._next_line=maxf(game.gleis._next_line,game.gleis._clock+.24)
    var hear:=false
    match phase:
        WAIT: hear=_waiting(dt,p,free)
        WALK,PARADE: hear=_band(dt,p,free,jump,moved)
        INVITE: hear=_choose(dt,p,free)
        COUNT,ROUND: hear=_dance(dt,p,free,jump)
    if hear: talk.tick(dt,game,hedi,egon)

# Pay on the cadence, then let the actors take a bow while the player
# retains the whole city, including the jukebox and conversations.
func epilogue(dt: float) -> bool:
    var p: Vector3=game.player.global_position
    if game.club.in_club or p.distance_to(_floor.origin)>12.:
        return false
    # Stay for a photograph instead of deleting the pair before the
    # player's eyes when the last line ends. Relinquish all audio and input.
    if _stay>.0:
        _stay-=dt
        if _stay<=.0: _leave_stage()
    elif p.distance_to(_floor.origin)>5.5 and game.camera.is_position_behind(_floor.origin):
        return false
    _time+=dt
    if not leap and _time<2.8 and _foot() and p.distance_to(_floor.origin)<4.:
        _frame(dt,p)
    else:
        _release()
    _couple(dt,p)
    if _stay>.0 and _foot() and game.encounter.remaining<=.0 and p.distance_to(_floor.origin)<5.4:
        talk.tick(dt,game,hedi,egon)
    return true

func _leave_stage() -> void:
    if not game.player.stepped.is_connected(_step): return
    game.player.stepped.disconnect(_step)
    if _jukebox>=0 and game.gleis._inside and not game.gleis.active and game.gleis.music.selected<0 and not game.gleis._silenced:
        game.gleis.music.start(_jukebox,false)
    music.close()

func close() -> void:
    if _closed: return
    _closed=true
    _release()
    game.departing.disconnect(_offstage)
    _leave_stage()
    if _offer!="" and game.prompt==_offer: game.prompt=""
    talk.cut(game.hud)
    _hide_pair()
    queue_free()
