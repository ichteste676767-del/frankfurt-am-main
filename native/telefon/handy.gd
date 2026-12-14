extends Node3D
## A live handset. The world, timetables, jobs and conversations keep
## running. Arrow keys, the D-pad and the mouse are for the handset only.
enum Page { HOME, PEOPLE, THREAD, EVENTS, TAPE, RIDES, NEARBY }
const ICONS:=["Nachrichten","Kamera","Stadtplan","Ausgehen","Mein Tape","Aufträge","Unterwegs","Nebenan"]
const Display=preload("res://telefon/glas.gd")
var game
var panel:=Display.new()
var griff:=preload("res://telefon/griff.gd").new()
var active:=false
var page:=Page.HOME
var selected:=0
var cursor:=0
var focus:=""
var offset:=0
var memory:=""
var timer:=.0
var age:=.0
var pulse:=.0
var room:=""
var _known:={}
var _from:=""
var _quiet:=.0
var _sample:=.0
var _pending:=false
var _speaker:AudioStreamPlayer
var _sounds:Array[AudioStreamWAV]=[]
var contacts:Array=[]
var rows:Array=[]
var nearby:=preload("res://telefon/nebenan.gd").new()

func setup(owner_) -> void:
    name="Mainfunk"
    game=owner_
    panel.device=self
    add_child(griff)
    griff.setup(self)
    game.departing.connect(reset)

func _sound(which:int) -> void:
    if DisplayServer.get_name()=="headless" or game.volume<=.0: return
    if not _speaker:
        _speaker=AudioStreamPlayer.new()
        _speaker.name="Hörmuschel"
        add_child(_speaker)
        if game.klang.mix and game.klang.mix._active: _speaker.bus=game.klang.mix.body
    if _sounds.is_empty():
        for i in 3: _sounds.append(null)
    if not _sounds[which]:
        var wav:=AudioStreamWAV.new()
        var rate:=22050
        var n:=int(rate*[.041,.095,.35][which])
        var pcm:=PackedByteArray()
        pcm.resize(n*2)
        for i in n:
            var t:=float(i)/rate
            var f:=.0
            if which==0:
                f=.125*sin(TAU*916.*t)*exp(-t*123.)
            elif which==1:
                f=.2*sin(TAU*(412.-t*1120.)*t)*exp(-t*39.)
            else:
                for j in 2:
                    var x:=t-.089*j
                    if x>=.0:
                        var w:float=TAU*[659.25,987.77][j]*x
                        f+=.21*(sin(w)+.23*sin(w*2.016))*exp(-x*16.)*minf(1.,x*220.)
            pcm.encode_s16(i*2,roundi(f*32767.*smoothstep(.0,24.,i)*smoothstep(.0,240.,n-i)))
        wav.mix_rate=rate
        wav.format=AudioStreamWAV.FORMAT_16_BITS
        wav.data=pcm
        _sounds[which]=wav
    _speaker.stream=_sounds[which]
    _speaker.play()

func available() -> bool:
    if game.screen!="play" or game.player.state!="foot" or game.lens_scope.engaged or game.club.in_club: return false
    if game.wohnung.active or game.markt.active or game.kaiser.active or game.musikant.active or game.hbf.at_counter(): return false
    if game.sprueche.active or game.nachtleben.active or game.gleis.active or game.kater.active: return false
    if game.rad.active or game.fahren.active or game.ausflug.active or game.tramfahrt.active or game.hbf.ride.active: return false
    var street=game.nachtleben.viertel
    if street and (street.story.active or street.kiez.joined): return false
    return true

func begin() -> bool:
    if active or not available(): return false
    if game.streit.selected!=game.streit.HANDS: game.streit.stow()
    if game.streit._action!=game.streit.FREE or game.player.avatar.lock_pose: return false
    game.streit.aim(false)
    game._use=false
    game._jump=false
    active=true
    game.hud.queue_redraw()
    if not game.manual: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    age=.0
    pulse=.0
    _sample=.0
    _pending=false
    _page(Page.HOME)
    _sound(1)
    return true

func reset(soft:=false) -> void:
    griff.reset(soft)
    if not active: return
    active=false
    _quiet=2.
    _sample=.0
    panel.rects.clear()
    if not game.manual and game.screen=="play": Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
    game._use=false
    game._jump=false
    game._input_delay=.105
    game.hud.queue_redraw()

func _page(next:Page) -> void:
    page=next
    offset=0
    selected=cursor if next==Page.HOME else 0
    timer=.0
    panel.rects.clear()
    if page==Page.NEARBY: nearby.open(game)
    _refresh()
    _sample=.0
    game.hud.queue_redraw()

func _back() -> void:
    if page==Page.HOME:
        reset(true)
    elif page==Page.THREAD:
        _page(Page.PEOPLE)
        for i in rows.size():
            if rows[i].id==focus: selected=i
    else:
        _page(Page.HOME)

func _alert(msg:String) -> void:
    memory=msg
    timer=2.2
    game.hud.queue_redraw()

func _moments() -> Array:
    var nav=game.nav
    var late:bool=game.city.weather.hours>=18. or game.city.weather.hours<5.
    var rain:bool=game.city.weather.rain>.18
    var result:=[]
    if nav.offer_stroll() or nav.promenade: result.append(["stroll","Durch die Passage","Hbf   ›   Kaiserpassage   ›   Gleis 13"])
    var list:=[
        [nav.arcade_index,"Kaiserpassage","Platten, Friseur und Nachtspiel"],
        [nav.pub_index,"Gleis 13","Darts, Musik und Kneipentisch"],
        [9,"Cabaret Rouge","Revue und Logen   ·   18+"],
        [nav.cruise_index,"Mainfahrt","Am Anleger aufs Schiff steigen"],
        [nav.express_index,"Gleis 12","Mainstern und Bahnhofshalle"],
        [7,"Backstube Kranz","Kaffee, Süßes und ein Platz am Tisch"],
        [3,"Zeil","Markt, Geschäfte und Straßenmusik"],
        [11,"Main Tower","Vom Empfang bis über die Dächer"],
        [1,"Eiserner Steg","Uferweg und Badestelle"],
        [nav.taxi_index,"Wagen 69","Taxischicht am Hauptbahnhof"],
    ]
    var sequence:=[1,2,0,9,7,4,3,6,8,5] if late else ([0,4,5,7,1,6,9,2,3,8] if rain else [6,3,5,4,8,0,9,7,1,2])
    for id in sequence: result.append(list[id])
    return result

func _rides() -> Array:
    var things:=[]
    var nav=game.nav
    things.append(["call","Eigenen Wagen rufen","Einen Stellplatz in der Nähe suchen"])
    var closest:=-1
    var best:=INF
    for s in game.rad.depots.stands:
        var d:float=s.centre.distance_squared_to(game.player.global_position)
        if d<best:
            best=d
            closest=s.number
    if closest>=0: things.append(["rad","Nächstes Stadtrad","Standort   ·   %d m"%roundi(sqrt(best)),closest])
    things.append(["cab",game.mietfahrt.offer(),"Als Fahrgast am Taxistand einsteigen"])
    things.append([nav.tram_index,"Linie 16","Straßenbahn zum Hauptbahnhof"])
    things.append([nav.express_index,"Mainstern","Fernzug   ·   Frankfurt Hbf"])
    things.append([nav.cruise_index,"Ausflugsschiff","Rundfahrt ab Mainkai"])
    things.append([nav.taxi_index,"Taxischicht","Fahrgäste am Hauptbahnhof"])
    things.append([15,"Motorboot","MONA an der Maininsel"])
    return things

func _tape() -> Array:
    var store=game.kaiser.vinyl
    var crate=store.crate
    var list:=[]
    if not crate.tape.is_empty():
        list.append([-1,"Kopfhörer absetzen" if store.worn else "Kopfhörer aufsetzen",str(crate.tape.size())+" auf Band"])
        for i in crate.tape:
            var song:Dictionary=crate.releases[i]
            list.append([i,song.title,song.artist])
    else:
        list.append([-2,"Zum Nadelsteg","Plattenladen in der Kaiserpassage"])
    return list

func _refresh() -> void:
    var source=game.post
    contacts=source.chats()
    match page:
        Page.HOME: rows=ICONS
        Page.PEOPLE:
            var contact: String=rows[selected].id if selected<rows.size() and rows[selected] is Dictionary else ""
            rows=contacts
            for i in rows.size():
                if rows[i].id==contact: selected=i
        Page.THREAD: rows=source.answers(focus)
        Page.EVENTS: rows=_moments()
        Page.TAPE: rows=_tape()
        Page.RIDES: rows=_rides()
        Page.NEARBY:
            var old:=nearby.entries
            selected=nearby.refresh(game,selected)
            rows=nearby.entries
            if not is_same(old,rows): panel.rects.clear()
    selected=clampi(selected,0,maxi(0,rows.size()-1))

func _go(index:int) -> void:
    reset()
    game.nav.choose(index)
    if index==11: game.nav.set_pin(game.wohnung.ROAD,"Main Tower · Eingang")
    if index==15:
        game.command("map")
        game.hud.board.focus(index)
    else:
        game.hud.notice("Ziel   ·   "+game.nav.title,1.9)

func _record(id:int) -> void:
    var store=game.kaiser.vinyl
    var crate=store.crate
    if game.wohnung.home and game.wohnung.stereo.playing and id!=-2:
        _alert("Zuerst die Nadel anheben")
        return
    if id==-2:
        _go(game.nav.arcade_index)
        game.nav.nadelsteg()
        return
    if id==-1 or (crate.current==id and store.worn):
        store.headphones()
    else:
        crate.current=id
        crate.write(game.jobs.vinyl)
        game.jobs.changed()
        if not store.worn: store.headphones()
        else: store.sync()
    _refresh()

func _press(id:int) -> void:
    if id<0 or id>=rows.size(): return
    selected=id
    var record=rows[id]
    pulse=.14
    _sound(0)
    match page:
        Page.HOME:
            cursor=id
            match id:
                0: _page(Page.PEOPLE)
                1:
                    reset()
                    game.open_camera()
                2:
                    reset()
                    game.command("map")
                3: _page(Page.EVENTS)
                4: _page(Page.TAPE)
                5:
                    reset()
                    game.command("jobs")
                6: _page(Page.RIDES)
                7: _page(Page.NEARBY)
        Page.PEOPLE:
            focus=record.id
            room=record.name
            game.post.opened(focus)
            _known.erase(focus)
            _page(Page.THREAD)
        Page.THREAD:
            game.post.reply(focus,id)
            offset=0
            selected=0
            _refresh()
        Page.RIDES,Page.EVENTS:
            if record[0] is int:
                _go(record[0])
            elif record[0]=="rad":
                var place:Vector3=game.rad.depots.stands[record[3]].centre
                game.nav.set_pin(place,"Stadtrad")
                reset()
                game.hud.notice("Stadtrad auf der Karte markiert",2.)
            elif record[0]=="cab":
                reset()
                game.mietfahrt.begin()
            elif record[0]=="call":
                reset()
                game.fahren.call_car()
            elif record[0]=="stroll":
                if game.nav.promenade: game.nav.set_pin(Vector3.INF,"")
                else: game.nav.start_stroll()
                reset()
        Page.TAPE: _record(record[0])
        Page.NEARBY:
            var message:=nearby.choose(game,record)
            if message=="": reset(true)
            else: _alert(message)

func _category(tab:int) -> void:
    nearby.category(tab)
    selected=0
    timer=.0
    rows=nearby.entries
    panel.rects.clear()
    _sound(0)
    game.hud.queue_redraw()

func _scroll(n:int) -> void:
    if page==Page.THREAD:
        offset=clampi(offset+n,0,maxi(0,game.post.history(focus).size()-1))
    else: _next(-n)
    game.hud.queue_redraw()

func _next(delta:int) -> void:
    selected=wrapi(selected+delta,0,maxi(1,rows.size()))
    if page==Page.HOME: cursor=selected
    if page==Page.NEARBY:
        nearby.show(selected)
        timer=.0
    game.hud.queue_redraw()

func key(k:Key) -> bool:
    if not active or k in [KEY_F3,KEY_F11]: return false
    griff.key(k)
    if k in [KEY_PERIOD,KEY_F1]:
        reset(true)
    elif k in [KEY_ESCAPE,KEY_BACKSPACE]:
        _back()
    elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
        _press(selected)
    elif page==Page.NEARBY and k in [KEY_LEFT,KEY_RIGHT]:
        _category(nearby.tab+(-1 if k==KEY_LEFT else 1))
    elif page==Page.NEARBY and k in [KEY_PAGEUP,KEY_PAGEDOWN]:
        _next(-nearby.COUNT if k==KEY_PAGEUP else nearby.COUNT)
    elif k in [KEY_PAGEUP,KEY_PAGEDOWN]:
        _scroll(1 if k==KEY_PAGEUP else -1)
    elif k in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
        if page==Page.THREAD and k in [KEY_LEFT,KEY_RIGHT]:
            _scroll(1 if k==KEY_LEFT else -1)
        elif page==Page.HOME and k in [KEY_UP,KEY_DOWN]:
            if k==KEY_UP: selected=[6,7,7,0,1,2,3,5][selected]
            else: selected=[3,4,5,6,7,7,0,2][selected]
            cursor=selected
        else: _next(-1 if k in [KEY_LEFT,KEY_UP] else 1)
    elif page==Page.NEARBY and k>=KEY_0 and k<=KEY_9:
        if k>=KEY_1 and k<=KEY_5: _press(nearby.first+k-KEY_1)
    elif k==KEY_0 and rows.size()>=10: _press(9)
    elif k>=KEY_1 and k<=KEY_9:
        _press(k-KEY_1)
    elif k in [KEY_COMMA,KEY_F2]:
        reset()
        game.open_camera()
    game.hud.queue_redraw()
    return true

func mouse(event:InputEvent) -> void:
    var id:int=panel.at(event.position)
    if event is InputEventMouseMotion:
        if id>=0 and selected!=id:
            selected=id
            game.hud.queue_redraw()
    elif event is InputEventMouseButton and event.pressed:
        match event.button_index:
            MOUSE_BUTTON_LEFT:
                if id>=0:
                    griff.key(KEY_ENTER)
                    _press(id)
                elif page==Page.NEARBY and id==Display.Local.GO_ID:
                    griff.key(KEY_ENTER)
                    _press(selected)
                elif page==Page.NEARBY and id<=Display.Local.TAB_ID:
                    griff.key(KEY_RIGHT)
                    _category(Display.Local.TAB_ID-id)
                elif id==-2:
                    griff.key(KEY_BACKSPACE)
                    _back()
                elif id==-3: reset(true)
            MOUSE_BUTTON_RIGHT:
                griff.key(KEY_BACKSPACE)
                _back()
            MOUSE_BUTTON_WHEEL_UP:
                griff.key(KEY_PAGEUP)
                _scroll(1)
            MOUSE_BUTTON_WHEEL_DOWN:
                griff.key(KEY_PAGEDOWN)
                _scroll(-1)

func tick(dt:float) -> void:
    griff.tick(dt)
    nearby.tick(game)
    _quiet=maxf(.0,_quiet-dt)
    _sample-=dt
    if active:
        if not available():
            reset()
            return
        age+=dt
        pulse=maxf(.0,pulse-dt)
        timer=maxf(.0,timer-dt)
        if _sample<=.0:
            _refresh()
            _sample=.15
            if page==Page.THREAD: game.post.opened(focus)
        if game.hide_hud or age<.35: game.hud.queue_redraw()
    elif _sample<=.0:
        _sample=.88
        var seen:={}
        for row in game.post.chats():
            if not row.unread: continue
            if not _known.has(row.id):
                _from=row.name
                _pending=true
            seen[row.id]=true
        _known=seen
        if seen.is_empty(): _pending=false
        if _pending and available() and not game.hide_hud and not game.linse.active and _quiet<=.0 and game.hud._timer<=.0 and game.hud._intro<=.0 and game.hud._caption_left<=.0 and game.jobs.active<0 and game.ordnung.level()==0:
            game.hud.notice(_from+"   ·   Nachricht     F1   →   1",3.1)
            _sound(2)
            _pending=false

func draw(canvas) -> void:
    if active: panel.paint(canvas)
