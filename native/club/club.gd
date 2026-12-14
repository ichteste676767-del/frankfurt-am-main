extends Node3D
## Cabaret Rouge. One instance per game. World and camera remain owned by
## the caller. Both rooms are prepared offstage during city loading.
signal dance_won(hits: int)
const Hall=preload("res://club/saal.gd")
const Salon=preload("res://club/loge.gd")
const Bar=preload("res://club/bar.gd")
const Dancer=preload("res://club/tanz.gd")
const Human=preload("res://humans/human.gd")
const BASE="res://content/club/"
const DOOR:=Vector3(-529.60156,0.,-160.640625)
const OUTSIDE:=Vector3(-528.066905,.185,-157.109715)
const HEADING:=-2.73158949
const ORIGIN:=Vector3(2800.,0.,-2800.)
const LOGE:=ORIGIN+Vector3(36.,0.,.0)
const INSIDE:=Vector3(2800.,.06,-2793.6)
const PROMPTS={
    "enter":"Cabaret Rouge betreten   ·   18+","exit":"Zurück zur Taunusstraße",
    "bar":"Apfelschorle bestellen · 3,50 €","clap":"Der Revue applaudieren",
    "dance":"Dance Battle · bis 35 €","stop":"Battle abbrechen","host":"Nach dem Programm fragen",
    "stop_view":"Bühnenblick beenden",
    "dj":"Lichtwechsel wünschen","guest":"Mit Roxy flirten",
    "solo":"Privattanz mit Nadia","stop_solo":"Private Dance beenden"
}
var game
var programme:=preload("res://club/programm.gd").new()
var parkett:=preload("res://club/parkett_abend.gd").new()
var in_club:=false
var hall: Hall
var salon: Salon
var in_solo:=false
var _track: AudioStreamPlayer
var _seat_return:=Vector3.ZERO
var _seat_heading:=.0
var _seat_mode:=0
var _seat_view:=Vector3.ZERO
var _seat_actor:=""
var dancers: Array[Dancer]=[]
var guests: Array[Human]=[]
var music: AudioStreamPlayer
var bar: Bar
var _effects: Dictionary
var _stride:=0
var _mix:=-1.
var _signs: Dictionary
var _doorway:=Node3D.new()
var _street_light:=OmniLight3D.new()
var _contacts
var _saved_env: Environment
var _saved_far:=0.
var _sun_visible:=true
var _time:=0.
var _encore:=0.
var _cooldown:=0.
var _lock:=0.
var _dance:=false
var _last_prompt:=""
var _last_screen:=""
var _entry_wet:=0.
var _inside_time:=0.
var _roxy_visit:=0
var _roxy_time:=.0
var _street_wait:=.0
var _street_line:=0

var assets:=preload("res://club/vorladen.gd").new()

func setup(game_node) -> void:
    if game!=null:
        return
    game=game_node
    name="Cabaret"
    assets.upload()
    add_child(_doorway)
    _doorway.position=DOOR
    _doorway.rotation.y=HEADING+PI
    preload("res://club/eingang.gd").new().build(_doorway)
    _sign(_doorway,"strasse",Vector3(0.,2.97,1.52),Vector2(3.43,.643),.0,1.08)
    for s: float in [-1.,1.]:
        # Street programme and bar menu flank the double door.
        var mount:=MeshInstance3D.new()
        var plinth:=BoxMesh.new()
        plinth.size=Vector3(1.204,1.53,.093)
        var bronze:=StandardMaterial3D.new()
        bronze.albedo_color=Color("4b2b26")
        bronze.roughness=.33
        bronze.metallic=.55
        plinth.material=bronze
        mount.mesh=plinth
        _doorway.add_child(mount)
        mount.position=Vector3(1.5*s,1.43,.105)
        _sign(_doorway,"karte" if s<0. else "bar",Vector3(1.5*s,1.43,.186),Vector2(.864,1.395),.0,.76)
    _doorway.add_child(_street_light)
    _street_light.light_bake_mode=Light3D.BAKE_DISABLED
    _street_light.position=Vector3(0.,2.23,1.03)
    _street_light.light_color=Color("ff184a")
    _street_light.light_energy=4.2
    _street_light.omni_range=3.87
    _street_light.distance_fade_enabled=true
    _street_light.distance_fade_begin=30.
    _street_light.distance_fade_length=9.
    if game.has_signal("departing"):
        game.departing.connect(leave)
    _build()
    set_process(false)

func _sign(parent: Node3D,key: String,where: Vector3,size: Vector2,angle: float,power: float) -> void:
    if not _signs.has(key):
        _signs[key]=assets.texture(key)
    var panel:=MeshInstance3D.new()
    var board:=BoxMesh.new()
    board.size=Vector3(size.x+.032,size.y+.032,.068)
    var metal:=StandardMaterial3D.new()
    metal.albedo_color=Color("936138")
    metal.metallic=.69
    metal.roughness=.34
    board.material=metal
    panel.mesh=board
    panel.position=where
    panel.rotation.y=angle
    parent.add_child(panel)
    var face:=MeshInstance3D.new()
    var mesh:=QuadMesh.new()
    mesh.size=size
    var m:=ShaderMaterial.new()
    m.shader=preload("res://club/schrift.gdshader")
    m.set_shader_parameter("print_map",_signs[key])
    m.set_shader_parameter("gain",power)
    mesh.material=m
    face.mesh=mesh
    panel.add_child(face)
    face.position.z=.036

func _build() -> void:
    hall=Hall.new()
    hall.hide()
    add_child(hall)
    hall.position=ORIGIN
    hall.setup(game.quality,assets)
    _sign(hall,"marke",Vector3(0.,3.48,-8.25),Vector2(5.6,1.75),0.,1.01)
    _sign(hall,"ausgang",Vector3(0.,3.115,8.74),Vector2(.878,.22),PI,1.02)
    for side: float in [-1.,1.]:
        _sign(hall,"karte" if side<0. else "bar",Vector3(2.2*side,1.705,8.86),Vector2(.78,1.26),PI,.68)
    _programme()
    for i in 3:
        var d:=Dancer.new()
        hall.add_child(d)
        d.setup(assets.ARTISTS[i],i,false,assets)
        d.position=d.mark
        dancers.append(d)
    bar=Bar.new()
    hall.add_child(bar)
    _audience()
    _contacts=preload("res://fx/kontakt.gd").new()
    hall.add_child(_contacts)
    _contacts.top_level=true
    _contacts.global_transform=Transform3D.IDENTITY
    music=_voice("mainlicht",true)
    for cue: String in ["beifall","kristall","schritt","filz"]:
        _effects[cue]=_voice(cue)
    game.player.stepped.connect(_step)
    programme.setup(self)
    parkett.setup(self)
    salon=Salon.new()
    salon.hide()
    add_child(salon)
    salon.position=LOGE
    salon.build(hall,game.quality,assets,dancers)
    _track=_voice("nachtammain")

func _programme() -> void:
    # Brass easel at the aisle end of the last banquette on the right.
    var x:=8.614
    var z:=-3.81
    var stand:=StandardMaterial3D.new()
    stand.albedo_color=Color("ad7941")
    stand.metallic=.67
    stand.roughness=.32
    for part in 2:
        var pedestal:=CylinderMesh.new()
        pedestal.height=.043 if part==0 else .97
        pedestal.top_radius=.158 if part==0 else .021
        pedestal.bottom_radius=.209 if part==0 else .035
        pedestal.material=stand
        var item:=MeshInstance3D.new()
        item.mesh=pedestal
        item.position=Vector3(x,.023 if part==0 else .519,z)
        hall.add_child(item)
    _sign(hall,"privat",Vector3(x,1.485,z),Vector2(.635,1.025),-1.09,.86)
    hall.round_prop(x,z,.265,1.92)

func _voice(key: String,loop:=false) -> AudioStreamPlayer:
    var stream:=AudioStreamWAV.new()
    stream.data=FileAccess.get_file_as_bytes(BASE+key+".pcm")
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.stereo=true
    stream.mix_rate=24000
    if loop:
        stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
        stream.loop_end=stream.data.size()>>2
    var voice:=AudioStreamPlayer.new()
    voice.stream=stream
    hall.add_child(voice)
    return voice

func _step(point: Vector3,speed: float) -> void:
    if not in_club or in_solo or game.screen!="play":
        return
    var p:=point-ORIGIN
    var soft:=p.z>5.86 or absf(p.x)>7.87
    var voice: AudioStreamPlayer=_effects["filz" if soft else "schritt"]
    _stride+=1
    voice.pitch_scale=.88+.025*speed+.046*sin(_stride*2.15)
    voice.play()

func _guest(key: String,x: float,y: float,z: float,yaw: float,clip: String,solid:=false) -> void:
    var h:=Human.new()
    hall.add_child(h)
    h.setup(key,1,guests.size()*.81)
    h.position=Vector3(x,y,z)
    h.rotation.y=yaw
    h.smile=.24
    h.variation(Vector3(.61,.45,.52) if guests.size()%2 else Vector3(.5,.53,.73),Vector3(.51,.45,.49))
    h.play(clip,0.,.92)
    h.seek(fmod(guests.size()*1.327,h.duration()))
    guests.append(h)
    if solid:
        hall.round_prop(x,z,.267,1.77,true)

func _audience() -> void:
    _guest("bouncer",-2.06,0.,6.82,1.87,"arms_crossed",true)
    _guest("gruen",-8.96,0.,3.61,1.57,"stand")
    _guest("hoodie",-9.95,0.,-4.25,1.57,"nod",true)
    _guest("studentin",6.91,0.,2.31,2.4,"talk",true)
    guests[3].variation(Vector3(.88,.18,.36),Vector3(.34,.21,.27))
    _guest("buero",7.61,0.,1.67,-.89,"listen",true)
    _guest("brille",10.29,.032,5.51,-1.69,"sit")
    _guest("banker",10.28,.032,1.38,-1.31,"sit2")
    var cast:=["buero","tourist","leder","pulli","gruen","fan","brille","banker",
        "hoodie","tuch","banker","tourist","buero","leder","gruen","pulli"]
    for i in cast.size():
        var seat: Vector3=hall.seats[i]
        _guest(cast[i],seat.x,-.022,seat.z,seat.y,"sit" if i%3 else "sit2")
        var tone:=Color.from_hsv(fposmod(.37*i,1.),.49,.74)
        guests[-1].variation(Vector3(tone.r,tone.g,tone.b),Vector3(.33,.31,.39))

# The map pin is on the footpath outside, beyond the walk-up trigger.
# Only the explicit club shortcut can skip the last steps to the door.
func enter() -> bool:
    if in_club or game.player.state!="foot" or game.player.global_position.distance_squared_to(OUTSIDE)>1.:
        return false
    _enter()
    _cooldown=.0
    game.player.social_lock=.0
    game.eyes.reset()
    return true

func _enter() -> void:
    _saved_env=game.camera.environment
    _saved_far=game.camera.far
    _sun_visible=game.city.weather.sun.visible
    _entry_wet=game.player.wet
    _inside_time=0.
    _roxy_time=.0
    in_club=true
    hall.show()
    game.city.weather.sun.visible=false
    game.camera.environment=hall.env
    game.camera.far=42.
    game.player.social_lock=.12
    game.player.warp(INSIDE,PI)
    game.camera.reset()
    game.camera.pitch=-.065
    _last_screen=""
    var outdoor=game.klang.mix.layers.get("rouge")
    if outdoor and outdoor.playing:
        _time=outdoor.get_playback_position()
    _sound()
    music.play(fposmod(_time,music.stream.get_length()))
    set_process(true)
    _cooldown=.38
    programme.enter()
    parkett.enter()
    game.hud.notice("Cabaret Rouge   /   18+      ·      Nachtgold",2.3)

func _start_solo(index:=3) -> void:
    if in_solo:
        return
    parkett.leave()
    _seat_return=game.player.global_position
    _seat_heading=game.player.yaw
    _seat_actor=game.player.subject
    _seat_mode=game.camera.mode
    _seat_view=Vector3(game.camera.yaw,game.camera.pitch,game.camera.fov)
    in_solo=true
    hall.hide()
    bar.reset()
    for voice: AudioStreamPlayer in _effects.values():
        voice.stop()
    salon.begin(game,index)
    _last_screen=""
    _sound()
    _track.play()
    programme.solo(true)
    _cooldown=.25
    game.hud.notice(programme.NAMES[index]+"   ·   −"+programme.price_label(index)+"     V   Blick wechseln",2.5)

func _end_solo(travel:=false) -> void:
    if not in_solo:
        return
    in_solo=false
    programme.solo(false)
    _track.stop()
    salon.hide()
    game.camera.mode=_seat_mode
    game.camera.fov=_seat_view.z
    game.player.social_lock=.0
    if travel:
        return
    hall.show()
    game.camera.environment=hall.env
    game.player.warp(_seat_return,_seat_heading)
    game.camera.reset()
    game.camera.yaw=_seat_view.x
    game.camera.pitch=_seat_view.y
    game.camera.follow(.016)
    game.camera.fov=_seat_view.z
    game.camera.reset_physics_interpolation()
    _cooldown=.38
    _last_screen=""
    _sound()

func leave() -> void:
    if not in_club:
        return
    parkett.leave()
    _end_solo(true)
    programme.leave()
    in_club=false
    _dance=false
    _lock=0.
    _encore=0.
    _cooldown=.32
    _last_prompt=""
    set_process(false)
    music.stop()
    for voice: AudioStreamPlayer in _effects.values():
        voice.stop()
    bar.reset()
    hall.hide()
    game.camera.environment=_saved_env
    game.camera.far=_saved_far
    game.city.weather.sun.visible=_sun_visible
    game.klang.paused(game.screen!="play")
    game.prompt=""
    game.player.social_lock=.12
    game.player.warp(OUTSIDE,HEADING+PI)
    game.camera.reset()

func _sound() -> void:
    var v: float=game.volume
    if parkett.partner:
        parkett.foley.sync(v,game.screen!="play")
    if _mix!=v:
        _mix=v
        music.volume_db=linear_to_db(maxf(.00001,.48*v))
        if _track:
            _track.volume_db=linear_to_db(maxf(.00001,.54*v))
        for cue in _effects:
            var gain: float={"beifall":.385,"kristall":.147,"schritt":.074,"filz":.04}[cue]
            _effects[cue].volume_db=linear_to_db(maxf(.00001,gain*v))
    if game.screen!=_last_screen:
        if programme.reel.active:
            programme.reel.visible=game.screen=="play"
            programme.reel.clip.paused=game.screen!="play"
        _last_screen=game.screen
        music.stream_paused=in_solo or _last_screen!="play"
        if _track:
            _track.stream_paused=_last_screen!="play"
        for voice: AudioStreamPlayer in _effects.values():
            voice.stream_paused=_last_screen!="play"
        # The main pause menu also resumes the city bus on closing.
        game.klang.paused(true)

func _process(_dt: float) -> void:
    if in_club:
        _sound()

func _context() -> String:
    if game.player.state!="foot" or _cooldown>0.:
        return ""
    var world: Vector3=game.player.global_position
    if not in_club:
        if world.distance_squared_to(DOOR)>4.41:
            return ""
        var near:=_doorway.to_local(world)
        return "enter" if near.z>.0 and absf(near.x)<1.32 and absf(near.y)<.82 else ""
    if programme.booking:
        return ""
    if in_solo:
        return "stop_solo"
    if programme.star>=0:
        return "stop_view"
    if _dance:
        return "stop"
    var p:=world-ORIGIN
    if p.z>7.06 and absf(p.x)<1.44:
        return "exit"
    if p.x>6.64 and p.x<9.78 and absf(p.z+2.67)<1.53:
        return "solo"
    if _lock>0.:
        return ""
    if p.distance_to(Vector3(-2.06,0.,6.82))<1.53:
        return "host"
    if p.x< -6.13 and p.z> -2.94 and p.z<5.29:
        return "bar"
    if p.x< -7.46 and p.z< -3.08 and p.z> -5.68:
        return "dj"
    if p.distance_to(Vector3(7.21,0.,2.))<1.84:
        return "guest"
    if Vector2(p.x,p.z-.4).length()<3.54 or (p.z<-.83 and p.z> -5.1 and absf(p.x)<2.57):
        return "clap"
    if absf(p.x)<1.93 and p.z>3.76 and p.z<6.45:
        return "dance"
    return ""

func key(k: Key) -> bool:
    if not in_club or game.screen!="play":
        return false
    return parkett.key(k) or programme.key(k)

func draw_overlay(display) -> void:
    if in_club and game.screen=="play":
        if not parkett.partner:
            programme.draw(display)
        parkett.draw(display)

func order(index: int) -> void:
    if _context()!="bar":
        return
    var cost: int=[350,600,900,2500][index]
    var drink: String=["Apfelschorle","Sauergespritzter","Rote Lola","Champagner"][index]
    if game.cash<cost:
        game.hud.notice("Dafür reicht dein Bargeld nicht.",1.8)
        return
    game.earn(-cost,drink)
    game.player.stamina=1.
    game.player.play_event("drink",2.3)
    bar.serve([Color("d57d27"),Color("e9ab57"),Color("c70537"),Color("f9d690")][index])
    _effects.kristall.pitch_scale=1.
    _effects.kristall.play()
    game.say_line(["club_m1","club_m2","host_4","host_7"][index],2)
    if index==3:
        programme.petals.burst(game.player.global_position,1.22)
        _encore=8.53
    _lock=2.48

func use() -> bool:
    if parkett.partner:
        parkett.cancel()
        return true
    var action:=_context()
    match action:
        "enter": _enter()
        "exit": leave()
        "solo": programme.book(3)
        "stop_solo": _end_solo()
        "stop_view": programme.end_view()
        "host":
            guests[0].play("talk",.23,1.,true)
            game.say_line("host_4",2)
            game.hud.notice("Links die Bar. Rechts die Loge. Mit O die Show auswählen.")
            _lock=2.6
        "bar": order(0)
        "guest":
            var cue: String=["rl_roxy_1","rl_roxy_3","rl_roxy_2"][_roxy_visit%3]
            if game.say_line(cue,2):
                _roxy_visit+=1
                _roxy_time=maxf(2.1,game.funk.time_left(cue))
                _lock=_roxy_time
                guests[3].play("talk2",.24,.94,true)
                guests[4].play("listen",.28,.88,true)
                game.player.play_event("nod",1.27)
        "dj","clap":
            _encore=8.53
            if action=="clap":
                _effects.beifall.play()
                game.say_line("dance_1",2)
            else:
                game.say_line("club_dj1",2)
            game.player.play_event("clap" if action=="clap" else "wave",1.72)
            guests[3].play("clap",.21,1.,true)
            guests[4].play("cheer",.21,1.,true)
            _lock=2.36
        "dance": programme.start_dance()
        "stop": programme.end_dance()
    return action!="" or in_club

func tick(dt: float) -> void:
    _cooldown=maxf(.0,_cooldown-dt)
    _street_wait=maxf(.0,_street_wait-dt)
    if not in_club and game.fahren.active and _street_wait<=.0:
        _drive_by()
    if in_club:
        _inside_time+=dt
        _roxy_time=maxf(.0,_roxy_time-dt)
        _encore=maxf(0.,_encore-dt)
        _lock=maxf(0.,_lock-dt)
        game.player.wet=maxf(0.,_entry_wet-_inside_time*.017)
        game.player.avatar.wetness=game.player.wet
        if in_solo:
            if game.player.subject!=_seat_actor or game.player.social_lock<=.0 or salon.time+dt>=salon.performer.duration:
                _end_solo()
            else:
                salon.play_frame(game,dt)
                programme.tick(dt)
                _sound()
                _prompt()
                return
        _time+=dt
        hall.quality(game.quality)
        for d in dancers:
            d.advance(dt)
        programme.tick(dt)
        hall.advance(_time,1. if _encore>.0 else .0,dt,programme.star)
        bar.advance(dt,game.player.avatar)
        bar.service(dt,guests[1],game.player.global_position-ORIGIN)
        parkett.tick(dt)
        var eye: Vector3=game.camera.global_position
        var lead: Vector3=dancers[0].joint("Head")
        var talking:=fposmod(_time,9.3)<5.2
        for i in guests.size():
            var h: Human=guests[i]
            var delta: Vector3=game.player.global_position-h.global_position
            var close: bool=delta.length_squared()<10.
            if i==3:
                h.speak=.68 if _roxy_time>.0 and game.funk.speaker()=="Roxy" else .0
                h.attention=game.player.global_position+Vector3.UP*1.58 if _roxy_time>.0 else Vector3.INF
            h.set_detail(0 if eye.distance_squared_to(h.global_position)<13. else 1)
            if i!=1 and i<5 and _lock<=0. and _encore<=0. and (not _dance or i<3):
                var idle: String=["arms_crossed","stand","nod","talk","listen"][i]
                if i>=3 and not talking:
                    idle="listen" if i==3 else "talk"
                h.play(idle,.29,.89)
            var aim: float=atan2(delta.x,delta.z)-h.rotation.y
            h.look_yaw=clampf(wrapf(aim,-PI,PI),-.71,.71) if close and i<5 else .22*sin(.64*_time+float(i))
            h.look_pitch=.042*cos(.57*_time+i)
            if i>=5:
                var focus: Vector3=lead-h.global_position
                if i>=7 and sin(.58*_time+floorf(float(i-7)*.5)*2.46)>.38 and _encore<=.0:
                    focus=guests[7+((i-7)^1)].global_position-h.global_position
                var yaw: float=wrapf(atan2(focus.x,focus.z)-h.rotation.y,-PI,PI)
                var attention:=.6+.38*sin(.49*_time+float(i)*2.1)
                h.look_yaw=lerpf(h.look_yaw,clampf(yaw,-.66,.66),attention)
                h.look_pitch-=attention*.116
            h.advance(dt,i>=7 and parkett.crowd.ripple>=.0)
            if i>=7:
                parkett.crowd.audience(h,i,dt)
        _contacts.update(game.camera,game.player,null)
        for dancer in dancers:
            dancer.stamp(_contacts)
        parkett.stamp(_contacts)
        # Seated rigs are offset vertically to suit the cushions. Their
        # foot shadows still belong on the floor, never below the parquet.
        for h in guests:
            var ground: Vector3=h.global_position
            ground.y=ORIGIN.y
            _contacts.actor(h,ground)
        _contacts.multimesh.visible_instance_count=_contacts.count
        _sound()
    _prompt()

func _drive_by() -> void:
    _street_wait=.48
    var car=game.fahren.car
    if car.position.distance_squared_to(DOOR)>16.*16. or absf(car.speed)>3.2:
        return
    if game.funk.busy() or game.ordnung.level()>0 or game.jobs.active>=0:
        return
    for who in game.leben.nearby(car.position,9.):
        if who.busy or who.down or who.flee_time>.0 or game.sprueche.night_role(who)=="":
            continue
        if game.say_line("rl_auto_"+str(1+_street_line%2),1):
            _street_wait=95.
            _street_line+=1
        return

func _prompt() -> void:
    if game.prompt==_last_prompt:
        game.prompt=""
    _last_prompt="" if parkett.partner else PROMPTS.get(_context(),"")
    if _last_prompt==PROMPTS.solo:
        _last_prompt+=" · "+programme.price_label(3)
    if _last_prompt!="":
        game.prompt=_last_prompt
