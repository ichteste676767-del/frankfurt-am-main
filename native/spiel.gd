extends Node3D
const Profile=preload("res://play/profil.gd")
const District = preload("res://world/district.gd")
const Verkehr=preload("res://verkehr/verkehr.gd")
const Player = preload("res://play/player.gd")
const Follow = preload("res://play/camera.gd")
const Crowd = preload("res://street/leben.gd")
const Reflection = preload("res://fx/mirror.gd")
const Model = preload("res://humans/model.gd")
const Navigation = preload("res://ui/navigation.gd")
const Display = preload("res://ui/hud.gd")
const SECTOR_NAMES := {
    "river":"Main und Uferwege","schifffahrt":"Schiffsverkehr auf dem Main",
    "landmarks":"Brücken und Plätze",
    "boden":"Straßen und Wege","hauser":"Häuser und Dächer","alltag":"Geschäftsstraßen und Wohnhäuser",
    "suedfassaden":"Fassaden in Niederrad",
    "strassenprofil":"Bordsteine und Straßenbahngleise",
    "hochhaus":"Hochhäuser und Aussichtsplattform","spuren":"Laub und Straßendetails",
    "waldstadion":"Stadtwald und Waldstadion",
    "milieu":"Kioske und Spieltag",
    "strasse":"Straßen und Beleuchtung","passage":"Schaufenster an der Zeil",
    "vorplatz":"Bahnhofsvorplatz",
    "tram":"Straßenbahn am Hauptbahnhof",
    "kneipe":"Gleis 13 · Taunusstraße",
    "kaiserstrasse":"Kaiserstraße",
    "kaiser":"Kaiserpassage",
    "suedleben":"Kennedyallee und Niederrad",
    "umkreis":"Frankfurter Stadtteile und Dächer",
    "kirche":"Katharinenkirche","platz":"Platz und B-Ebene","kaufhaus":"Zeilhaus",
    "markt":"Römer und Altstadt","baum":"Platanen und Uferbäume","uferpark":"Schiffsanleger und Mainufer","laden":"Läden und Innenräume"
}
const Club=preload("res://club/club.gd")
const Picture=preload("res://fx/bild.gd")
const RAIN := [["Heiter",.0,.068],["Bewölkt",.0,.83],["Niesel",.33,.23],["Regen",.88,.15],["Nach dem Schauer",.0,.22]]
const HOURS := [6.36,9.12,12.77,16.58,18.86,20.52,21.32,23.48]

signal loaded
signal departing
signal arrived
signal action
signal environment_changed

var city: District
var player: Player
var camera: Follow
var mirror: Reflection
var leben: Crowd
var verkehr: Verkehr
var fahren:=preload("res://play/fahren.gd").new()
var rad:=preload("res://rad/stadtrad.gd").new()
var wohnung:=preload("res://wohnungsmotor/etagen.gd").new()
var post:=preload("res://verabredung/post.gd").new()
var handy:=preload("res://telefon/handy.gd").new()
var linse:=preload("res://linse/kamera.gd").new()
var musikant:=preload("res://musikant/buehne.gd").new()
var bolz:=preload("res://bolz/bolz.gd").new()
var klang:=preload("res://klang/stadt.gd").new()
var volume:=.8
var club:=Club.new()
var funk:=preload("res://klang/funk.gd").new()
var jobs:=preload("res://play/nachtschicht.gd").new()
var ordnung:=preload("res://play/ordnung.gd").new()
var streit:=preload("res://play/streit.gd").new()
var jagd:=preload("res://play/verfolgung.gd").new()
var sprueche:=preload("res://play/sprueche.gd").new()
var nachtleben:=preload("res://play/nachtleben.gd").new()
var gleis:=preload("res://play/gleis.gd").new()
var kaiser:=preload("res://play/einkauf.gd").new()
var markt:=preload("res://play/strassenmarkt.gd").new()
var kater:=preload("res://play/kater.gd").new()
var outfit:=preload("res://play/kleiderschrank.gd").new()
var service:=preload("res://play/viertelleben.gd").new()
var encounter:=preload("res://play/begegnung.gd").new()
var lens_scope:=preload("res://play/fernglas.gd").new()
var handlight:=preload("res://fx/handlicht.gd").new()
var ripples:=preload("res://fx/wellen.gd").new()
var optik:=preload("res://fx/optik.gd").new()
var birds:=preload("res://world/vogel.gd").new()
var rain_field:=preload("res://fx/regen.gd").new()
var gischt:=preload("res://fx/gischt.gd").new()
var eyes:=preload("res://fx/auge.gd").new()
var contacts:=preload("res://fx/kontakt.gd").new()
var neighborhood:=preload("res://fx/viertel.gd").new()
var hud: Display
var nav:=Navigation.new()
var boot:=preload("res://play/motorboot.gd").new()
var tramfahrt:=preload("res://play/tramfahrt.gd").new()
var ausflug:=preload("res://play/ausflug.gd").new()
var hbf:=preload("res://hbf/hauptbahnhof.gd").new()
var taxi:=preload("res://play/taxidienst.gd").new()
var mietfahrt:=preload("res://ruecksitz/mietfahrt.gd").new()
var screen:="load"
var prompt:=""
var show_map:=true
var show_meters:=false
var hide_hud:=false
var manual:=false
var present_per_frame:=false
var _pose_delta:=.0
var pose_time_us:=0
var ready_to_play:=false
var quality:=2
var picture:=Picture.new()
var weather_index:=4
var hour_index:=5
var initial_place:=10
var initial_body:="kaan"
var _arriving_by_tram:=false
var cash:=12000
var elapsed:=0.
var _jump:=false
var _use:=false
var _clock:=.0
var _started:=0
var _move_stick:=Vector2.ZERO
var _look_stick:=Vector2.ZERO
var _pad_sprint:=false
var _pad_brake:=false
var _pad_slow:=false
# Filled only by local diagnostics when profiling complete walks.
var _profiling:=OS.has_environment("ASTRA_TIMING")
var phase_times:=PackedInt64Array([0,0,0,0,0,0,0])
var _timer:=0

func _stamp(i: int) -> void:
    var now:=Time.get_ticks_usec()
    if i>=0:
        phase_times[i]+=now-_timer
    _timer=now

var _shutdown:=false
var _fullscreen:=false
var _prior_screen:="play"
var _last_width:=0
var _last_height:=0
var _sensor_sleep:=false
var _input_delay:=.0
var _show_lens:=CameraAttributesPractical.new()
var _walk_lens: CameraAttributes

func _ready() -> void:
    _started=Time.get_ticks_msec()
    manual=manual or DisplayServer.get_name()=="headless" or OS.get_environment("ASTRA_TEST")!=""
    present_per_frame=present_per_frame or not manual
    if not manual:
        get_tree().auto_accept_quit=false
        get_window().min_size=Vector2i(832,520)
        get_window().size_changed.connect(_resize)
    var overlay:=CanvasLayer.new()
    add_child(overlay)
    overlay.layer=10
    hud=Display.new()
    overlay.add_child(hud)
    hud.setup(self)
    hud.progress(.01,"Frankfurt wird geladen")
    _boot.call_deferred()

func _boot() -> void:
    await get_tree().process_frame
    _read_settings()
    _resize()
    club.assets.start()
    city=District.new()
    add_child(city)
    city.setup(HOURS[hour_index],RAIN[weather_index][1],quality,PackedStringArray(["river"]))
    city.weather.set_weather(HOURS[hour_index],RAIN[weather_index][1],RAIN[weather_index][2])
    hud.board.prepare(hud)
    nav.drive.setup()
    var k:=0
    for system in city.MODULES:
        hud.progress(.05+.39*float(k)/city.MODULES.size(),SECTOR_NAMES.get(system,"Frankfurt"))
        await get_tree().process_frame
        city.install(system)
        k+=1
    if weather_index==4:
        city.sectors.boden.after_rain(true)
    var names: Array=JSON.parse_string(FileAccess.get_file_as_string("res://content/people/cast.json"))
    for i in names.size():
        hud.progress(.46+.40*(i*1./names.size()),"Menschen und Bewegungen")
        await get_tree().process_frame
        Model.warmup(names,i)
    hud.progress(.87,"Unterwegs in der Stadt")
    await get_tree().process_frame
    player=Player.new()
    add_child(player)
    player.setup(city,initial_body,nav.point(initial_place),nav.heading(initial_place))
    outfit.setup(self)
    player.action_requested.connect(_action)
    player.recovered.connect(_recovered)
    await get_tree().physics_frame
    camera=Follow.new()
    add_child(camera)
    camera.setup(player)
    camera.far=7800. if player.global_position.y>104. else 2180.
    add_child(optik)
    optik.setup()
    add_child(handlight)
    lens_scope.setup(self)
    encounter.setup(self)
    optik.sync(camera,quality,false)
    mirror=Reflection.new()
    city.add_child(mirror)
    mirror.setup(camera,city.river,city.weather.env,quality,city.sectors.boden)
    _actors()
    add_child(rain_field)
    rain_field.setup(self)
    add_child(gischt)
    departing.connect(gischt.reset)
    add_child(klang)
    klang.master(volume)
    klang.setup(self)
    city.sectors.schifffahrt.bind_audio(klang.mix)
    city.sectors.tram.bind_audio(klang.mix)
    add_child(boot)
    boot.setup(self)
    add_child(tramfahrt)
    tramfahrt.setup(self)
    add_child(ausflug)
    ausflug.setup(self)
    add_child(birds)
    birds.setup(self)
    add_child(club)
    club.setup(self)
    add_child(funk)
    funk.setup(self)
    add_child(jobs)
    jobs.setup(self)
    add_child(jagd)
    jagd.setup(self)
    departing.connect(jagd.clear)
    add_child(sprueche)
    sprueche.setup(self)
    nachtleben.setup(self)
    add_child(gleis)
    gleis.setup(self)
    departing.connect(sprueche.reset)
    add_child(ordnung)
    ordnung.setup(self)
    add_child(streit)
    streit.setup(self)
    add_child(kaiser)
    kaiser.setup(self)
    add_child(markt)
    markt.setup(self)
    add_child(kater)
    kater.setup(self)
    add_child(hbf)
    hbf.setup(self)
    add_child(taxi)
    taxi.setup(self)
    departing.connect(taxi.reset)
    add_child(mietfahrt)
    mietfahrt.setup(self)
    add_child(rad)
    rad.setup(self)
    departing.connect(rad.reset)
    arrived.connect(rad.refresh)
    add_child(musikant)
    musikant.setup(self)
    departing.connect(musikant.reset)
    add_child(bolz)
    bolz.setup(self)
    departing.connect(bolz.reset)
    add_child(wohnung)
    wohnung.setup(self)
    departing.connect(wohnung.reset)
    arrived.connect(wohnung.refresh)
    add_child(post)
    post.setup(self)
    departing.connect(post.reset)
    add_child(handy)
    handy.setup(self)
    add_child(linse)
    linse.setup(self)
    departing.connect(streit.reset)
    departing.connect(_restore_lens)
    club.dance_won.connect(jobs.dance_won)
    nav.index=initial_place
    nav.update(.0,player.global_position,false)
    hud.progress(.95,nav.district)
    for i in 4:
        await get_tree().physics_frame
        step(1./60.)
    hud.progress(1.,nav.district)
    await get_tree().process_frame
    city.day_rate=.0 if manual else 1./720.
    ready_to_play=true
    _screen("play" if manual or get_window().has_focus() else "pause")
    print("Frankfurt bereit nach ",Time.get_ticks_msec()-_started," ms · ",city.metrics)
    loaded.emit()

func _actors() -> void:
    leben=Crowd.new()
    add_child(leben)
    leben.patrols=ordnung.remotes
    leben.tram=city.sectors.tram
    leben.setup(city,player,camera)
    city.sectors.kaiser.pedestrians=leben
    verkehr=Verkehr.new()
    add_child(verkehr)
    verkehr.setup(city,player,camera,leben)
    city.sectors.tram.bind_mobility(leben,verkehr)
    add_child(fahren)
    fahren.setup(self)
    add_child(service)
    service.setup(self)
    if "seats" in city.sectors.kneipe:
        service.chairs.append_array(city.sectors.kneipe.seats)
    service.chairs.append_array(city.sectors.kaiser.seats)
    add_child(contacts)
    add_child(neighborhood)
    neighborhood.quality(quality)

func _read_settings() -> void:
    if manual:
        if OS.has_environment("ASTRA_OPTIK"):
            optik.style=clampi(int(OS.get_environment("ASTRA_OPTIK")),0,2)
        if OS.has_environment("ASTRA_METALFX"):
            picture.choice=clampi(int(OS.get_environment("ASTRA_METALFX")),0,2)
        return
    var config:=Profile.read("user://einstellungen.cfg")
    if not config:
        return
    quality=clampi(int(Profile.number(config,"bild","stufe",quality)),0,3)
    picture.output=clampi(int(Profile.number(config,"bild","ausgabe",picture.output)),Picture.DISPLAY,Picture.PLAY)
    picture.choice=clampi(int(Profile.number(config,"bild","rekonstruktion",picture.choice)),0,2)
    volume=clampf(Profile.number(config,"ton","gesamt",volume),.0,1.)
    optik.style=clampi(int(Profile.number(config,"bild","optik",optik.style)),0,2)
    show_map=Profile.boolean(config,"bild","karte",true)
    var body: Variant=config.get_value("spiel","figur",initial_body)
    initial_body="jessi" if body is String and body=="jessi" else "kaan"
    outfit.read(config)
    _fullscreen=Profile.boolean(config,"bild","vollbild",false)
    if _fullscreen:
        get_window().mode=Window.MODE_FULLSCREEN

func _save_settings() -> void:
    if manual or not ready_to_play:
        return
    var config:=ConfigFile.new()
    config.set_value("bild","stufe",quality)
    config.set_value("bild","ausgabe",picture.output)
    config.set_value("bild","optik",optik.style)
    config.set_value("bild","karte",show_map)
    config.set_value("bild","rekonstruktion",picture.choice)
    config.set_value("spiel","figur",player.subject)
    outfit.write(config)
    config.set_value("bild","vollbild",_fullscreen)
    config.set_value("ton","gesamt",volume)
    if Profile.store(config,"user://einstellungen.cfg")!=OK:
        push_warning("Einstellungen konnten nicht gespeichert werden.")

func _resize() -> void:
    picture.update(get_viewport(),quality)

func _screen(next: String) -> void:
    if next!="play" and screen=="play" and musikant.active: musikant.reset()
    if next!="play":
        linse.reset()
        handy.reset()
        kaiser.reset()
        markt.reset()
        streit.aim(false)
    _prior_screen=screen
    screen=next
    hud.menu.tick(.0,next)
    klang.paused(next!="play" or club.in_club)
    funk.sync()
    hud.board.dragging=false
    if next=="map":
        hud.board.layout(hud.map_area(hud.size))
    hud.actions.clear()
    _jump=false
    _use=false
    _input_delay=.09 if next=="play" else .0
    if not manual:
        Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if next=="play" else Input.MOUSE_MODE_VISIBLE
        Engine.max_fps=picture.fps_limit() if next=="play" else 24
    hud.queue_redraw()

func graphics_name() -> String:
    return Picture.NAMES[quality]

func weather_name() -> String:
    return RAIN[weather_index][0]

func set_quality(level: int) -> void:
    quality=clampi(level,0,3)
    _resize()
    city.weather.set_quality(quality)
    mirror.set_quality(quality)
    neighborhood.quality(quality)
    environment_changed.emit()

func set_sky(time: float,drops: float,cloudiness:=.08) -> void:
    city.weather.set_weather(time,drops,cloudiness)
    city.tick(.0,camera.global_position,player.global_position)
    if not club.in_club:
        eyes.tick(.0,self,true)
        rain_field.tick(.0,camera.global_position,city.weather)
    mirror.update(.02,true)
    environment_changed.emit()

func switch_body(what: String) -> void:
    handy.reset()
    linse.reset()
    kaiser.reset()
    markt.reset()
    kater.reset_pose()
    if player.state!="foot":
        hud.notice("Figur wechseln geht an Land.")
        return
    # A focus-loss pause can interrupt a pending fitting. Restore the
    # outgoing avatar before changing the owner of the inventory.
    wohnung.wardrobe.reset()
    player.switch_body(what)
    outfit.restore()
    streit.update_body()
    player.social_lock=.0
    player.avatar.advance(.001)
    hud.notice(what.capitalize(),1.75)

func travel(index: int) -> void:
    nav.index=wrapi(index,0,nav.PLACES.size())
    if nav.index==nav.bike_index:
        warp(nav.point(nav.index),nav.heading(nav.index))
        if jobs.active<0:
            nav.set_pin(Vector3.INF,"")
        rad.arrive()
        return
    if nav.index==nav.taxi_index:
        warp(nav.point(nav.index),nav.heading(nav.index))
        if jobs.active<0:
            nav.set_pin(Vector3.INF,"")
        taxi.arrive()
        return
    if nav.index==nav.express_index:
        warp(nav.point(nav.index),nav.heading(nav.index))
        nav.set_pin(Vector3.INF,"")
        if hbf.arrive():
            nav.update(.25,player.global_position,false)
            city.tick(.0,camera.global_position,player.global_position)
            mirror.update(.02,true)
        return
    if nav.index==nav.tram_index:
        warp(nav.point(12),nav.heading(12))
        nav.set_pin(Vector3.INF,"")
        if tramfahrt.arrive():
            _arriving_by_tram=true
            nav.update(.25,player.global_position,false)
            mirror.update(.02,true)
        return
    warp(nav.point(nav.index),nav.heading(nav.index))
    if nav.index==12:
        camera.pitch=.192
        camera.follow(.016)
        camera.reset_physics_interpolation()
    if nav.index==15 or (nav.index==16 and nav.tram_index!=16):
        boot.board(nav.point(nav.index),nav.heading(nav.index))
    if nav.index==14:
        hour_index=6
        weather_index=0
        city.sectors.boden.after_rain(false)
        set_sky(21.54,RAIN[weather_index][1],RAIN[weather_index][2])
        camera.panorama()
        mirror.update(.02,true)

func warp(where: Vector3,heading: float) -> void:
    _arriving_by_tram=false
    if nav.promenade:
        nav.set_pin(Vector3.INF,"")
    departing.emit()
    hud._caption_left=.0
    hud._timer=.0
    nav.drive.reset()
    hud.board.offset=Vector2.ZERO
    _pose_delta=.0
    _use=false
    _jump=false
    prompt=""
    player.social_lock=.0
    player.warp(where,heading)
    hbf.refresh()
    camera.far=7800. if where.y>104. else 2180.
    camera.reset()
    nav._time=.0
    nav.update(.0,where,player.state=="swim")
    nav.timer=4.
    eyes.reset()
    city.tick(.0,camera.global_position,player.global_position)
    mirror.update(.02,true)
    if verkehr:
        verkehr.tick(.0)
    arrived.emit()

func command(id: String) -> void:
    if id=="quit":
        stop()
        return
    if not ready_to_play:
        return
    if screen=="pause" and hud.menu.handle(hud,id): return
    if screen=="shop":
        if id=="play":
            service.close()
        if id.begins_with("buy_"):
            service.choose(int(id.trim_prefix("buy_")))
        return
    if id=="job_cancel":
        jobs.cancel()
        _screen("play")
        return
    if id.begins_with("job_"):
        jobs.order(int(id.trim_prefix("job_")))
        _screen("play")
        return
    if id.begins_with("pin_"):
        hud.board.focus(int(id.trim_prefix("pin_")))
        return
    if lens_scope.engaged and id in ["camera","body","map"]:
        lens_scope.close()
    if (fahren.active and id in ["camera","body"]) or ((rad.active or mietfahrt.active) and id=="body"):
        hud.notice("Erst aussteigen",1.3)
        return
    match id:
        "play","pause","map","jobs":
            if id=="jobs":
                lens_scope.close()
            _screen(id)
        "travel","travel_car":
            _map_trip(id=="travel_car")
        "body": switch_body("jessi" if player.subject=="kaan" else "kaan")
        "volume":
            volume=float((roundi(volume*5.)+1)%6)/5.
            klang.master(volume)
            funk.sync()
        "output":
            picture.output=(picture.output+1)%Picture.OUTPUT_NAMES.size()
            _resize()
            if screen=="play":
                if not manual: Engine.max_fps=picture.fps_limit()
                hud.notice("Ausgabe   ·   "+Picture.OUTPUT_NAMES[picture.output],1.7)
        "reconstruction":
            picture.choice=(picture.choice+1)%3
            _resize()
        "lens":
            optik.style=(optik.style+1)%3
            optik.sync(camera,quality,false)
        "quality": set_quality((quality+1)%4)
        "weather":
            weather_index=(weather_index+1)%RAIN.size()
            city.sectors.boden.after_rain(weather_index==4)
            set_sky(city.weather.hours,RAIN[weather_index][1],RAIN[weather_index][2])
        "hour":
            hour_index=(hour_index+1)%HOURS.size()
            set_sky(HOURS[hour_index],RAIN[weather_index][1],RAIN[weather_index][2])
        "fullscreen":
            if not manual:
                _fullscreen=not _fullscreen
                get_window().mode=Window.MODE_FULLSCREEN if _fullscreen else Window.MODE_WINDOWED
        "camera":
            if hbf.key(KEY_C): return
            if ausflug.active:
                ausflug.key(KEY_C)
                return
            if mietfahrt.active:
                mietfahrt.key(KEY_C)
                return
            if tramfahrt.active:
                tramfahrt.key(KEY_C)
                return
            if boot.active:
                boot.key(KEY_C)
                return
            camera.cycle()
            hud.notice(["Verfolgerkamera","Schulterblick","Ego-Perspektive","Weitwinkel"][camera.mode],1.3)
    hud.queue_redraw()

func draw_world_ui(display) -> void:
    if club.in_club:
        club.draw_overlay(display)
    else:
        if hbf.ride.active:
            hbf.draw(display)
        elif mietfahrt.active:
            mietfahrt.draw(display)
        elif tramfahrt.active:
            tramfahrt.draw(display)
        elif ausflug.active:
            ausflug.draw(display)
        elif boot.active:
            boot.draw(display)
        elif rad.active:
            rad.draw(display)
        else:
            fahren.draw(display)
        streit.draw_overlay(display)
        sprueche.draw_overlay(display)
        nachtleben.draw_overlay(display)
        gleis.draw_overlay(display)
        kater.draw(display)
        taxi.draw(display)
        musikant.draw(display)
        bolz.draw(display)
        wohnung.draw(display)

# Keep the street noise, but leave the dialogue channel to the person
# sharing the scene. A passerby can still be addressed explicitly.
func in_conversation() -> bool:
    if handy.active or linse.active or mietfahrt.active or kaiser.active or markt.active or musikant.active or hbf.at_counter(): return true
    if nachtleben.active or gleis.active or kater.active or wohnung.home: return true
    if hud._caption_left>.0: return true
    if is_instance_valid(post.actor):
        return post.actor.global_position.distance_squared_to(player.global_position)<11.*11.
    return false

func say_line(id: String,priority:=2) -> bool:
    return funk.say(id,priority)

func earn(cents: int, reason: String) -> void:
    var delta:=clampi(cash+cents,0,99999999)-cash
    cash+=delta
    club.programme.balance_changed()
    var trail: String=""
    if delta!=0:
        trail="  ·  "+("+" if delta>0 else "−")+euro(abs(delta))
        jobs.changed()
    hud.notice(reason+trail,2.75)
    if delta>0:
        funk.sound("cash")

func euro(cents: int) -> String:
    return "%d,%02d €"%[cents/100,cents%100]

func hurt(amount: int) -> void:
    funk.sound("hit")
    sprueche.event("hurt",false)
    ordnung.hurt(amount)

func street_event(kind: String, amount:=0) -> void:
    var heat: float={"hit":12.,"down":23.,"rob":21.,"car":25.,
        "cop_hit":26.,"cop_down":32.,"out":43.,"cop_out":65.,
        "impact":8.,"impact_down":24.,"impact_out":46.,
        "cop_impact":24.,"cop_impact_down":43.,"cop_impact_out":69.}.get(kind,0.)
    ordnung.raise_heat(heat)
    if kind=="rob":
        earn(amount,"Beute")
    elif "impact" in kind:
        funk.sound("hit" if kind.ends_with("impact") else "crash")
    elif kind not in ["car","out","cop_out"]:
        funk.sound("hit" if kind=="cop_hit" else "down" if kind=="cop_down" else kind)
    sprueche.event(kind,streit.last_female)

# Only a traversable surface with free headroom can be used as a custom
# travel target. The click itself can be on a roof, in the river or in a car.
func _pin_landing(mark: Vector3) -> Vector3:
    var ways=leben.ways
    var point:=Vector2(mark.x,mark.z)
    if point.distance_to(Vector2(-2187.7,4437.9))<117.:
        # The arena is streamed. Before its walls exist the pitch and
        # seating would both look like unoccupied terrain to the query.
        return nav.point(13)
    var space:=get_world_3d().direct_space_state
    var shape:=PhysicsShapeQueryParameters3D.new()
    shape.shape=player.collider.shape
    shape.collision_mask=1|4
    for ring: float in [.0,.85,1.8,3.2,5.4,8.,11.5,16.,22.]:
        var count:=1 if ring==.0 else 16
        for i in count:
            var sample:=point+Vector2.from_angle(TAU*i/count+ring)*ring
            var cell: int=ways.cell(sample)
            var outskirts: bool=not Rect2(ways._origin,ways._max-ways._origin).has_point(sample)
            if outskirts and not (city.sectors.boden.SOUTH.has_point(sample) or city.sectors.boden._area.has_point(sample)):
                continue
            if not outskirts and ((cell&63)<7 or (cell&192)==64 or not leben._space(sample,null,1.)):
                continue
            var surface: Vector3=Vector3(sample.x,.0,sample.y) if outskirts else ways.floor_at(sample)
            if outskirts:
                if city.river.water_at(surface):
                    continue
                # The southern walkable plane also runs under the buildings.
                # A hollow facade does not intersect the capsule inside it.
                var roof:=PhysicsRayQueryParameters3D.create(surface+Vector3.UP*256.,surface+Vector3.UP*.48,1)
                if not space.intersect_ray(roof).is_empty():
                    continue
            var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(surface+Vector3.UP*.48,surface-Vector3.UP*.48,1))
            if hit.is_empty() or hit.normal.y<.85 or absf(hit.position.y-surface.y)>.24:
                continue
            var feet: Vector3=hit.position+Vector3.UP*.075
            shape.transform=Transform3D(Basis.IDENTITY,feet+player.collider.position)
            if space.intersect_shape(shape,1).is_empty() and verkehr.nearby(feet,2.95).is_empty():
                return feet
    return Vector3.INF

func _map_trip(with_car: bool) -> void:
    if not jobs.travel():
        _screen("play")
        return
    # The highlighted list entry can refer to an earlier taxi, bike or
    # boat trip. Keep the requested transport before warp clears a free pin.
    var selected: int=-1 if nav.custom_pin else nav.index
    if selected<0:
        var landing:=_pin_landing(nav.mark)
        if not landing.is_finite():
            hud.notice("Kein freier Gehweg am Ziel. Setz den Punkt näher an die Straße.",3.)
            _screen("play")
            return
        var distance:=landing.distance_to(nav.mark)
        nav.set_pin(Vector3.INF,"")
        warp(landing,camera.yaw)
        if landing==nav.point(13):
            hud.notice("Waldstadion   ·   Gegengerade",2.5)
        elif distance>2.:
            hud.notice("Nächster freier Gehweg   ·   %d m vom Ziel"%roundi(distance))
    elif with_car and nav.index in [11,nav.home_index]:
        warp(wohnung.ROAD,wohnung.INWARD)
        if jobs.active<0:
            nav.set_pin(Vector3.INF,"")
        with_car=false
    elif with_car and nav.index in [nav.tram_index,nav.express_index]:
        warp(nav.point(nav.index),nav.heading(nav.index))
        with_car=false
    else:
        travel(nav.index)
    _screen("play")
    if with_car and selected==nav.bike_index:
        rad.mount()
    elif with_car and selected!=nav.taxi_index:
        if selected>=0 and boot.active:
            boot.key(KEY_I)
        else:
            fahren.call_car()

func _go_to_club() -> void:
    if club.in_club or not jobs.travel():
        return
    travel(9)
    club.enter()

func shop_ui(display) -> void:
    service.draw(display)

func _action() -> void:
    if wohnung.use() or hbf.use() or taxi.use(): return
    if prompt==rad.OFFER and rad.mount(): return
    if not club.in_club and post.use(): return
    if not club.in_club and jobs.use():
        return
    if musikant.use() or bolz.use(): return
    var was_inside:=club.in_club
    if club.use():
        if was_inside!=club.in_club:
            _restore_lens()
            eyes.reset()
        return
    if not kaiser.use() and not gleis.use() and not kater.use() and not markt.use() and not service.use() and not encounter.use():
        action.emit()

func _recovered() -> void:
    camera.reset()
    hud.notice("Zurück auf festem Boden")

func extra_controls() -> Array:
    return [["F / G","Einsteigen / eigenen Wagen rufen"],["S / Leertaste","Bremsen / Handbremse"],["Y / B","Radio / Babbelduell zu Fuß"],["I / N","Navi im Wagen / Aufträge"],["5 / 6","Pistole / Shotgun"],["X / 0","Wechseln / Wegstecken"],["Rechts / Links","Zielen / Schießen (auch T)"],["Q / R","Boxen / Überfall oder Nachladen"],["K / O","Rouge / Loge buchen"],["V","Augenhöhe ein oder aus"],["Tab","Minikarte umschalten"],[".  /  ,","Handy / Kamera öffnen"]]

func open_camera() -> void:
    handy.reset()
    if handy.available() and linse.begin():
        _jump=false
        _use=false
    elif not linse.active and player.state=="foot":
        hud.notice("Kurz stehen bleiben und die Hände frei machen.",1.8)

func _key(k: Key) -> void:
    if screen=="pause" and hud.menu.input(hud,k): return
    # Recording settings stay reachable when riding or using a venue.
    # The photo camera owns its framebuffer until the capture is closed.
    if k==KEY_F7 and screen in ["play","pause"] and not linse.active:
        command("output")
        return
    if screen=="play" and mietfahrt.active and mietfahrt.key(k): return
    if screen=="play" and linse.active and linse.key(k): return
    if screen=="play" and handy.active and handy.key(k): return
    if screen=="play" and k in [KEY_F1,KEY_F2,KEY_PERIOD,KEY_COMMA] and handy.available():
        if k in [KEY_F2,KEY_COMMA]: open_camera()
        else: handy.begin()
        return
    # A running radio quiz owns its answers even next to numbered
    # controls such as the lift panel. E dismisses the quiz only.
    if screen=="play" and sprueche.active and k in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_E,KEY_B] and sprueche.key(k):
        return
    if screen=="play" and wohnung.key(k):
        hud.queue_redraw()
        return
    if screen=="play" and rad.key(k): return
    if screen=="play" and musikant.key(k): return
    if screen=="play" and hbf.schalter and hbf.schalter.active and hbf.key(k):
        hud.queue_redraw()
        return
    if screen=="play" and markt.key(k):
        hud.queue_redraw()
        return
    if screen=="play" and kaiser.active and k not in [KEY_F3,KEY_F11]:
        kaiser.key(k)
        hud.queue_redraw()
        return
    if screen=="play" and taxi.key(k): return
    if k==KEY_I and screen=="play" and player.state=="foot" and not club.in_club and not lens_scope.engaged and jobs.active<0:
        if nav.promenade:
            nav.set_pin(Vector3.INF,"")
            hud.notice("Spaziergang ausgeblendet",1.3)
            return
        if nav.offer_stroll():
            nav.start_stroll()
            hud.notice("Durch die Kaiserpassage ins Gleis 13",2.)
            return
    if k==KEY_I and screen=="play" and fahren.active:
        if nav.mark.is_finite():
            nav.set_pin(Vector3.INF,"")
            hud.notice("Navi aus",1.3)
        else:
            nav.choose(9 if nav.point(9).distance_to(nav.here)>120. else 5)
            hud.notice("Navi   ·   "+nav.title+"     I   aus",2.4)
        return
    if k==KEY_U and screen=="play":
        earn(100000,"Bankenviertel  ·  Geld-Cheat")
        hud.queue_redraw()
        return
    if screen=="shop":
        service.menu_key(k)
        hud.queue_redraw()
        return
    if screen=="play" and lens_scope.engaged and k in [KEY_ESCAPE,KEY_V,KEY_C]:
        lens_scope.close()
        return
    if k==KEY_F11:
        command("fullscreen")
    elif k==KEY_F3:
        show_meters=not show_meters
    elif k==KEY_ESCAPE or k==KEY_P:
        command("play" if screen!="play" else "pause")
    elif k==KEY_N and screen in ["play","jobs","pause"]:
        command("play" if screen=="jobs" else "jobs")
    elif screen=="jobs":
        if k>=KEY_1 and k-KEY_1<mini(9,jobs.JOBS.size()):
            command("job_"+str(k-KEY_1))
        elif k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
            jobs.selected=wrapi(jobs.selected+(1 if k in [KEY_DOWN,KEY_S] else -1),0,jobs.JOBS.size())
            hud.queue_redraw()
        elif k in [KEY_ENTER,KEY_KP_ENTER]:
            command("job_"+str(jobs.selected))
        elif k==KEY_BACKSPACE:
            command("job_cancel")
    elif k==KEY_M:
        command("play" if screen=="map" else "map")
    elif screen=="map":
        if k==KEY_SPACE:
            hud.board.overview()
        elif k in [KEY_MINUS,KEY_KP_SUBTRACT]:
            hud.board.change_zoom(.72)
        elif k in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD]:
            hud.board.change_zoom(1./.72)
        elif k==KEY_G:
            command("travel_car")
        elif k in [KEY_ENTER,KEY_KP_ENTER]:
            command("travel")
        elif k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
            hud.board.focus(nav.index+(1 if k in [KEY_DOWN,KEY_S] else -1))
        else:
            var destination:=Navigation.PLACE_KEYS.find(k)
            if destination>=0 and destination<nav.PLACES.size():
                hud.board.focus(destination)
    elif screen=="pause" and k==KEY_ENTER:
        command("play")
    elif screen=="play":
        if hbf.key(k) or tramfahrt.key(k) or ausflug.key(k):
            return
        if streit.in_vehicle() and streit.loadout_key(k):
            return
        if boot.key(k):
            return
        if club.in_club and club.key(k):
            return
        if not club.in_club and not lens_scope.engaged:
            if post.key(k): return
            if gleis.key(k) or nachtleben.key(k):
                return
            if sprueche.key(k):
                return
            if not fahren.active and streit.loadout_key(k):
                return
            match k:
                KEY_G:
                    if not fahren.active:
                        fahren.call_car()
                    return
                KEY_K:
                    _go_to_club()
                    return
                KEY_Y:
                    if not fahren.active and kaiser.vinyl:
                        kaiser.vinyl.headphones()
                    else:
                        funk.tune()
                    return
                KEY_Q:
                    if not fahren.active:
                        streit.attack()
                    return
                KEY_1,KEY_2,KEY_3,KEY_4:
                    if not fahren.active:
                        encounter.reply(k-KEY_1)
                    return
                KEY_ENTER,KEY_KP_ENTER:
                    if jobs.active<0 and jobs.done.is_empty():
                        jobs.order(0)
                    return
        match k:
            KEY_SPACE: _jump=true
            KEY_F:
                if fahren.car_in_reach() or not rad.mount(): fahren.use()
            KEY_L:
                if not club.in_club and not fahren.active and not lens_scope.engaged:
                    handlight.enabled=not handlight.enabled
                    hud.notice("Taschenlampe an" if handlight.enabled else "Taschenlampe aus",1.3)
            KEY_Z:
                city.day_rate=1./720. if city.day_rate==.0 else .0
                hud.notice("Zeit läuft" if city.day_rate>.0 else "Uhrzeit bleibt stehen",1.6)
            KEY_E:
                if fahren.active:
                    fahren.honk()
                elif prompt!=rad.OFFER or not rad.mount():
                    _use=true
            KEY_C: command("camera")
            KEY_V:
                if fahren.active:
                    return
                camera.eyes()
                hud.notice("Augenhöhe" if camera.mode==2 else "Außenansicht",1.3)
            KEY_J: command("body")
            KEY_H: hide_hud=not hide_hud
            KEY_TAB: show_map=not show_map

func _input(event: InputEvent) -> void:
    if manual or not ready_to_play or _shutdown:
        return
    # The button can be released inside a modal even if the click started
    # outside. Always clear the held camera state before routing the event.
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed:
        streit.aim(false)
    if screen!="play" and hud.accept(event):
        get_viewport().set_input_as_handled()
        return
    if event is InputEventKey and event.pressed and not event.echo and not event.meta_pressed:
        _key(event.keycode)
    if event is InputEventMouseButton or event is InputEventMouseMotion:
        if handy.active:
            handy.mouse(event)
            return
        if linse.active:
            linse.mouse(event)
            return
        if kaiser.active or hbf.at_counter() or wohnung.active: return
    if event is InputEventMouseButton:
        if event.pressed and screen=="play" and _input_delay<=.0 and not club.in_club and not tramfahrt.active and not mietfahrt.active and not ausflug.active and not hbf.ride.active and not rad.active and not lens_scope.engaged:
            if event.button_index==MOUSE_BUTTON_LEFT:
                if streit.selected==streit.HANDS and not streit.in_vehicle():
                    streit.attack()
                else:
                    streit.shoot()
            elif event.button_index==MOUSE_BUTTON_RIGHT:
                streit.aim(true)
    if event is InputEventMouseMotion and screen=="play" and _input_delay<=.0:
        camera.turn(event.screen_relative)
    if event is InputEventJoypadButton:
        _pad(event)
    if event is InputEventJoypadMotion:
        var value: float=event.axis_value
        match event.axis:
            JOY_AXIS_LEFT_X: _move_stick.x=value
            JOY_AXIS_LEFT_Y: _move_stick.y=-value
            JOY_AXIS_RIGHT_X: _look_stick.x=value
            JOY_AXIS_RIGHT_Y: _look_stick.y=value

func _pad(event: InputEventJoypadButton) -> void:
    var button:=event.button_index
    if button==JOY_BUTTON_A:
        _pad_brake=event.pressed
    if button==JOY_BUTTON_LEFT_STICK:
        _pad_sprint=event.pressed
    if button==JOY_BUTTON_LEFT_SHOULDER:
        _pad_slow=event.pressed
    if not event.pressed:
        return
    match button:
        JOY_BUTTON_A: _key(KEY_SPACE if screen=="play" else KEY_ENTER)
        JOY_BUTTON_X: _key(KEY_SPACE if screen=="pause" else KEY_E)
        JOY_BUTTON_Y: _key(KEY_F)
        JOY_BUTTON_RIGHT_STICK: _key(KEY_C)
        JOY_BUTTON_START: _key(KEY_ESCAPE)
        JOY_BUTTON_BACK: _key(KEY_M)
        JOY_BUTTON_RIGHT_SHOULDER: _key(KEY_Q)
        JOY_BUTTON_DPAD_UP:
            _key(KEY_PERIOD if screen=="play" and not handy.active and not linse.active and handy.available() else KEY_UP)
        JOY_BUTTON_DPAD_DOWN: _key(KEY_DOWN)
        JOY_BUTTON_DPAD_LEFT:
            if screen=="pause" or kaiser.active or handy.active or linse.active: _key(KEY_LEFT)
        JOY_BUTTON_DPAD_RIGHT:
            if screen=="pause" or kaiser.active or handy.active or linse.active: _key(KEY_RIGHT)
        JOY_BUTTON_B:
            if screen!="play" or kaiser.active or handy.active or linse.active or wohnung.active:
                _key(KEY_ESCAPE)

func _filtered(stick: Vector2) -> Vector2:
    var magnitude:=stick.length()
    if magnitude<.157:
        return Vector2.ZERO
    return stick.normalized()*clampf((magnitude-.157)/.842,.0,1.)

func _process(dt: float) -> void:
    if _pose_delta>.0:
        var started:=Time.get_ticks_usec() if _profiling else 0
        leben.present(_pose_delta)
        _contacts()
        _pose_delta=.0
        if _profiling:
            pose_time_us+=Time.get_ticks_usec()-started
    if is_instance_valid(hud):
        hud.tick(dt)
    if screen=="shop" and not manual:
        service.menu_tick(dt)
    _input_delay=maxf(.0,_input_delay-dt)

func _physics_process(dt: float) -> void:
    if manual or not ready_to_play or screen!="play":
        return
    var move:=_filtered(_move_stick)
    var look:=_filtered(_look_stick)
    move+=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S)))
    var arrows:=Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_UP))-float(Input.is_key_pressed(KEY_DOWN)))
    if fahren.active or boot.active or rad.active:
        move+=arrows
    else:
        look+=Vector2(arrows.x,-arrows.y)
    if not look.is_zero_approx() and not kaiser.active and not hbf.at_counter() and not wohnung.active and not handy.active:
        if linse.active: linse.turn(look*dt*2.52/camera.sensitivity)
        else: camera.turn(look*dt*2.52/camera.sensitivity)
    var slow:=Input.is_key_pressed(KEY_ALT) or _pad_slow
    if camera.mode==2 and not rad.active:
        slow=not slow
    step(dt,move.clampf(-1.,1.) if fahren.active or boot.active or rad.active else move.limit_length(1.),Input.is_key_pressed(KEY_SHIFT) or _pad_sprint,slow,_jump,_use)
    _jump=false
    _use=false

func step(dt: float,move:=Vector2.ZERO,sprint:=false,slow:=false,jump:=false,use:=false) -> void:
    if _profiling: _stamp(-1)
    elapsed+=dt
    optik.sync(camera,quality,screen=="shop")
    if (use or (jump and lens_scope.engaged)) and (lens_scope.engaged or player.global_position.y>180.) and lens_scope.use():
        use=false
        jump=false
    if not linse.active: streit.before_move(dt)
    if linse.active:
        linse.tick(dt,move)
    elif handy.active:
        player.advance(dt,camera.movement(move),false,true,false,false)
        camera.follow(dt)
    elif wohnung.active:
        wohnung.drive(dt,move)
    elif kaiser.active:
        kaiser.drive(dt,move)
    elif hbf.at_counter():
        player.advance(dt,Vector3.ZERO,false,false,false,false)
        camera.follow(dt)
    elif hbf.ride.active or (use and hbf.seat_requested()):
        hbf.drive(dt,move)
    elif tramfahrt.active or mietfahrt.active or ausflug.active:
        # Place passengers after the moving vehicle has advanced so
        # the deck or doorway and feet share the same simulation instant.
        pass
    elif rad.active:
        rad.step(dt,move,sprint,slow,jump,use)
    elif boot.active:
        boot.step(dt,move,sprint,jump or (not manual and (_pad_brake or Input.is_key_pressed(KEY_SPACE))))
        streit.helm_view(dt)
    elif lens_scope.engaged:
        player.advance(dt,Vector3.ZERO,false,false,false,false)
        lens_scope.turn(dt,move)
    elif fahren.active:
        fahren.step(dt,move,sprint,jump or (not manual and (_pad_brake or Input.is_key_pressed(KEY_SPACE))))
    else:
        if player.state=="seat":
            service.seating(dt,use or jump,move.length_squared()>.05)
        else:
            player.advance(dt,camera.movement(move),sprint,slow,jump,use)
        camera.follow(dt)
    if _profiling: _stamp(0)
    handlight.update(dt,self)
    if club.in_club:
        if streit.selected!=streit.HANDS: streit.stow()
        prompt=""
        rain_field.visible=false
        nav.here=Club.OUTSIDE
        nav.district="Cabaret Rouge"
        nav._time=.0
        club.tick(dt)
        _club_focus(dt)
        jagd.tick(dt)
        ordnung.tick(dt)
        sprueche.tick(dt)
        jobs.tick(dt)
        funk.tick(dt)
        return
    if camera.attributes==_show_lens:
        _restore_lens()
    city.tick(dt,camera.global_position,player.global_position)
    ausflug.step(dt,move)
    if tramfahrt.active:
        tramfahrt.step(dt,move)
    eyes.tick(dt,self)
    rain_field.tick(dt,camera.global_position,city.weather)
    if _profiling: _stamp(1)
    var defer_poses:=present_per_frame and ready_to_play
    leben.tick(dt,defer_poses)
    streit.tick(dt)
    birds.tick(dt)
    if _profiling: _stamp(2)
    verkehr.tick(dt)
    mietfahrt.step(dt,move)
    rad.tick(dt)
    if _profiling: _stamp(3)
    nav.update(dt,player.global_position,player.state=="swim" or boot.active or ausflug.active)
    nav.follow_foot(player.state=="foot" and jobs.active<0 and not fahren.active and not tramfahrt.active \
        and not mietfahrt.active and not rad.active and not rad.kurier.active and not boot.active \
        and not ausflug.active and not club.in_club and not hbf.ride.active and not wohnung.home,post._own_pin)
    if _arriving_by_tram and not tramfahrt.active:
        _arriving_by_tram=false
        if player.state=="foot" and jobs.active<0 and nav.offer_stroll():
            nav.start_stroll()
            hud.notice("Durch die Kaiserpassage ins Gleis 13     I   Route aus",4.4)
    if nav.promenade and (fahren.active or tramfahrt.active or mietfahrt.active or ausflug.active):
        nav.set_pin(Vector3.INF,"")
    nav.drive.update(dt,fahren.car if fahren.active else null,nav.mark)
    prompt=""
    if player.state=="swim" and city.river.exit_point(player.global_position)!=null:
        prompt="Aus dem Main steigen"
    service.tick(dt)
    club.tick(dt)
    fahren.tick(dt)
    lens_scope.locate()
    encounter.tick(dt)
    nachtleben.tick(dt)
    gleis.tick(dt)
    kaiser.tick(dt,move)
    markt.tick(dt)
    kater.tick(dt,move)
    hbf.tick(dt)
    musikant.tick(dt)
    wohnung.tick(dt)
    post.tick(dt)
    handy.tick(dt)
    bolz.tick(dt)
    if fahren.active or boot.active or tramfahrt.active or mietfahrt.active or ausflug.active or hbf.ride.active or rad.active:
        prompt=""
    elif rad.offered() and (prompt=="" or nav.index==nav.bike_index):
        prompt=rad.OFFER
    elif ausflug.near_door():
        prompt="Mainfahrt · Einsteigen"
    elif tramfahrt.near_door():
        prompt="Linie 16 einsteigen"
    elif boot.near_quay() and prompt=="":
        prompt="Motorboot nehmen"
    klang.tick(dt)
    jagd.tick(dt)
    ordnung.tick(dt)
    sprueche.tick(dt)
    jobs.tick(dt)
    funk.tick(dt)
    taxi.tick(dt)
    if _profiling: _stamp(4)
    if defer_poses:
        _pose_delta+=dt
    else:
        _contacts()
    if _profiling: _stamp(5)
    gischt.tick(dt,self)
    neighborhood.tick(dt,player.global_position,city.weather)
    if ripples.active or city.sectors.boden.reflection_needed():
        ripples.update(dt,self)
    mirror.update(dt)
    if _profiling: _stamp(6)

func _notification(what: int) -> void:
    if manual:
        return
    if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT or what==NOTIFICATION_APPLICATION_FOCUS_OUT:
        _look_stick=Vector2.ZERO
        _move_stick=Vector2.ZERO
        _pad_sprint=false
        _pad_brake=false
        _pad_slow=false
        if screen=="play" and ready_to_play and not _shutdown:
            _screen("pause")
    if what==NOTIFICATION_WM_CLOSE_REQUEST:
        stop()

func stop() -> void:
    if _shutdown:
        return
    _shutdown=true
    handy.reset()
    linse.reset()
    _save_settings()
    if ready_to_play:
        jobs.save()
    if not manual:
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
        Engine.max_fps=0
    get_tree().quit()

func _exit_tree() -> void:
    # The scene may close during city loading, before the club joins the tree.
    club.assets.finish()
    preload("res://humans/hold.gd").release()
    Model.release()
    drain_background_queue()
    if not ready_to_play:
        _discard_unattached(self,{})

# Closing the window between two loading frames leaves systems whose
# constructors ran but whose setup() hasn't attached their nodes yet.
# Only visit script-owned object fields, after the workers have stopped.
# Attached nodes are released normally by the scene tree.
static func _discard_unattached(component: Object,seen: Dictionary) -> void:
    if seen.has(component.get_instance_id()): return
    seen[component.get_instance_id()]=true
    for field in component.get_property_list():
        if field.type!=TYPE_OBJECT or not (field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
            continue
        var item=component.get(field.name)
        if typeof(item)!=TYPE_OBJECT or not is_instance_valid(item) or seen.has(item.get_instance_id()):
            continue
        if item is Node:
            if item.get_parent()!=null or item.is_inside_tree(): continue
            _discard_unattached(item,seen)
            item.free()
        elif item is RefCounted and not item is Resource and item.get_script()!=null:
            _discard_unattached(item,seen)

static func drain_background_queue() -> void:
    # Godot 4.7.2 can miss the idle notification on exit with queued
    # low-priority jobs (godotengine/godot#126038). Let earlier FIFO work
    # reach the workers before the engine starts detaching script threads.
    # A high-priority task would bypass the queue we need to drain.
    var fence:=WorkerThreadPool.add_task(func(): pass,false,"Mainhattan shutdown")
    WorkerThreadPool.wait_for_task_completion(fence)

func _contacts() -> void:
    contacts.update(camera,player,leben,service.visible_actors)
    if hbf.ride.active or rad.active:
        contacts.actor(player.avatar,player.global_position)
    for actor in gleis.visible_actors:
        contacts.actor(actor,actor.global_position)
    for actor in kaiser.visible_actors:
        contacts.actor(actor,actor.global_position)
    if kater.studio.nadja.visible:
        contacts.actor(kater.studio.nadja,kater.studio.nadja.global_position)
    for p in ordnung.remotes:
        contacts.actor(p.avatar,p.global_position,p.down)
    for actor in bolz.visible_actors:
        contacts.actor(actor,actor.global_position)
    contacts.multimesh.visible_instance_count=contacts.count

func _restore_lens() -> void:
    if camera.attributes==_show_lens:
        camera.attributes=_walk_lens
        _walk_lens=null

func _club_focus(dt: float) -> void:
    # Use a separate camera resource so street conversations and normal
    # free look retain their original focal plane when a show ends.
    if not club.in_club or quality<1 or optik.style==0 or (not club.in_solo and club.programme.star<0):
        _restore_lens()
        return
    var artist=club.salon.performer if club.in_solo else club.dancers[club.programme.star]
    var anchor: Vector3=artist.joint("Head").lerp(artist.joint("Hips"),.48)
    var depth: float=(anchor-camera.global_position).dot(-camera.global_basis.z)
    var plane:=maxf(.75,depth+.53)
    if camera.attributes!=_show_lens:
        _walk_lens=camera.attributes
        _show_lens.dof_blur_far_enabled=true
        _show_lens.dof_blur_far_distance=plane
        camera.attributes=_show_lens
    _show_lens.dof_blur_far_distance=lerpf(_show_lens.dof_blur_far_distance,plane,1.-exp(-dt*5.25))
    _show_lens.dof_blur_far_transition=2.62 if club.in_solo else 3.25
    _show_lens.dof_blur_amount=.029 if club.in_solo else .046
