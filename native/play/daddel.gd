extends "res://play/stand.gd"
## Nachtspiel, Kaiserpassage. One activity owns the counter, three upright
## cabinets, two pinball tables and the mechanical Kuss-Orakel.
const Ink=preload("res://play/daddel_bild.gd")
const Round=preload("res://play/daddel_runde.gd")
const Taxi=preload("res://play/daddel_taxi.gd")
const Bembel=preload("res://play/daddel_bembel.gd")
const Licht=preload("res://play/daddel_licht.gd")
const Flipper=preload("res://play/daddel_flipper.gd")
const Oracle=preload("res://play/daddel_orakel.gd")
const Help=preload("res://play/daddel_hilfe.gd")
const Console=preload("res://play/daddel_pult.gd")
const Music=preload("res://play/daddel_ton.gd")
const City=preload("res://play/daddel_main.gd")
const DARK:=Ink.INK
const PINK:=Ink.PINK
const GOLD:=Ink.GOLD
const BLUE:=Ink.ICE
const PAPER:=Ink.PAPER
const GREY:=Ink.DIM
const DESK:="salon_customer"
const RIDE:="salon_cabinet"
const APPLE:="salon_bembel"
const NET:="salon_lichtstau"
const PIN:="salon_flipper"
const SHIP:="salon_flipper2"
const KISS:="salon_orakel"
const NAMES:={RIDE:"Nachtlinie",APPLE:"Bembelbeben",NET:"Lichtstau",PIN:"Pech & Schwefel",SHIP:"Raumfähre 60329",KISS:"Kuss-Orakel"}
const COLORS:={RIDE:GOLD,APPLE:BLUE,NET:Ink.LILAC,PIN:GOLD,SHIP:BLUE,KISS:PINK}
const NOSES:={RIDE:"Taunusstraße  ›  Honsellbrücke",APPLE:"Die letzte Ernte in Seckbach",NET:"Unter Strom in der B-Ebene"}
const CARD_NAMES:=["Taxigelb","Mainwelle","Römerrot","Flieder"]
const CARD_PRICES:=[0,1,4,8]
const VIEW:=Vector2(960,720)
const CONTROLS:=[KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]
var credits:=1
var awarded: Dictionary={}
var records: Dictionary={}
var livery:=0
var rounds:=0
var round_: Round
var practice:=false
var previous:=0
var gain:=0
var after:=.0
var wide:=false
var zoom:=.0
var book:=false
var paused:=false
var card:=0
var choice:=0
var receipt:=""
var receipt_time:=.0
var age:=.0
var pad:=false
var music: Music
var ink: Ink
var console: Console
var hands
var _cooling: Console
var disconnecting:=false
var canvas: Control
var postcard: City
var _point:=Vector3.ZERO
var _yaw:=.0
var _restore:=Transform3D.IDENTITY
var _lens:=.0
var _mask:=0
var _unit:=1.
var _opening:=false
var _devices:=PackedInt32Array()

func stations() -> Dictionary:
    return {DESK:["Nachtspiel  ·  Marken und Preise",1.56],
        RIDE:["Nachtlinie  ·  Taxi fahren",1.19],
        APPLE:["Bembelbeben  ·  Äpfel fangen",1.12],
        NET:["Lichtstau  ·  Netz verbinden",1.12],
        PIN:["Pech & Schwefel  ·  Flipper",1.19],
        SHIP:["Raumfähre 60329  ·  Flipper",1.19],
        KISS:["Kuss-Orakel  ·  Puls testen",1.16]}

func _pin() -> bool:
    return site==PIN or site==SHIP

func _screen() -> bool:
    return site in [RIDE,APPLE,NET]

func _total() -> int:
    var count:=0
    for v: int in awarded.values(): count+=v
    return count

func _init() -> void:
    # The music node belongs to this venue even if nobody starts a game.
    # The city can synthesize its short sounds while loading.
    music=Music.new()
    add_child(music)

func prepare() -> void:
    if is_instance_valid(canvas): return
    ink=Ink.new()
    canvas=Control.new()
    canvas.name="Nachtspiel"
    canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
    canvas.clip_contents=true
    canvas.hide()
    game.hud.add_child(canvas)
    canvas.draw.connect(_glass)
    ink.d=canvas
    if game.klang.mix: music.setup(game.klang.mix.body)

func begin(at: String) -> void:
    if not stations().has(at) or not venue.spots.has(at): return
    if active: finish()
    cool(1.)
    super.begin(at)
    prepare()
    _devices=PackedInt32Array(Input.get_connected_joypads())
    pad=not _devices.is_empty()
    _opening=true
    _point=venue.spots[at].point
    _yaw=venue.spots[at].yaw
    _restore=game.camera.global_transform
    _lens=game.camera.fov
    _mask=game.camera.cull_mask
    if hands: hands.begin(game.player,at,venue.spots[at])
    wide=false
    paused=false
    zoom=.0 if game.camera.movement_amount>.0 else 1.
    age=.0
    book=false
    choice=0
    card=livery
    receipt=""
    receipt_time=.0
    if site==DESK:
        if not postcard: postcard=City.new()
        _message("„Die erste Marke geht aufs Haus.“" if rounds==0 and credits==1 else "„Noch eine Runde oder was fürs Regal?“")
    else:
        _new_game()
    if _screen() and DisplayServer.get_name()!="headless":
        console=Console.new()
        console.mount(self,_point,Basis(Vector3.UP,_yaw-PI),_tube)
        if hands:
            console.left=hands.left
            console.right=hands.right
        if game.camera.mode==2: zoom=1.
    _camera()
    game.hud.queue_redraw()

func _new_game(retry:=false) -> void:
    var seed_value:=60329+rounds*177
    match site:
        RIDE: round_=Taxi.new(seed_value,livery)
        APPLE: round_=Bembel.new(seed_value)
        NET: round_=Licht.new(seed_value)
        PIN,SHIP: round_=Flipper.new(site==SHIP)
        KISS: round_=Oracle.new()
    round_.note.connect(music.play)
    previous=records.get(site,0)
    practice=credits==0 or (retry and practice)
    after=.0
    gain=0

func _start() -> void:
    if not practice:
        if credits<=0: return
        credits-=1
    rounds+=1
    music.stop()
    music.play("coin",1. if not practice else .8)
    round_.start()

func _complete() -> void:
    music.stop()
    music.play("end",1. if round_.stars>0 else .7)
    if practice: return
    records[site]=maxi(previous,round_.score)
    gain=maxi(0,round_.stars-awarded.get(site,0))
    awarded[site]=maxi(round_.stars,awarded.get(site,0))

func _message(msg: String) -> void:
    receipt=msg
    receipt_time=3.7

func _buy() -> void:
    if book:
        if CARD_PRICES[card]>_total():
            var diff: int=CARD_PRICES[card]-_total()
            _message("Noch 1 Stern bis zu diesem Druck." if diff==1 else "Noch %d Sterne bis zu diesem Druck."%diff)
            music.play("click",.58)
        else:
            livery=card
            _message(CARD_NAMES[card]+" fährt jetzt auf der Nachtlinie.")
            music.play("coin")
        return
    if choice==3:
        book=true
        card=livery
        receipt_time=.0
        music.play("click")
        return
    var price: int=[100,500,200][choice]
    if game.cash<price:
        _message("Das reicht leider nicht. Üben ist gratis.")
        music.play("click",.62)
        return
    if choice<2:
        var qty:=1 if choice==0 else 6
        credits+=qty
        game.earn(-price,"Nachtspiel  ·  "+("1 Marke" if qty==1 else "6 Marken"))
        _message("„Viel Spaß! Susis Rekord steht bei 88.410.“" if records.get(RIDE,0)<=Taxi.CLUB_BEST else "„Susi will eine Revanche.“")
    else:
        var before: int=game.ordnung.health
        game.ordnung.health=mini(100,before+18)
        game.earn(-price,"Nachtspiel  ·  Espresso")
        _message("Espresso  •  +%d Gesundheit"%(game.ordnung.health-before) if before<100 else "„Doppelt hält wach.“   •   100 / 100")
    music.play("coin",1.14 if choice==2 else 1.)

func _desk_key(k: Key) -> void:
    if book and k in [KEY_Q,KEY_F,KEY_DOWN,KEY_S]:
        book=false
        receipt_time=.0
        return
    if k in [KEY_1,KEY_2,KEY_3,KEY_4]:
        if book: card=k-KEY_1
        else: choice=k-KEY_1
        _buy()
    elif k in CONTROLS:
        _buy()
    elif k in [KEY_LEFT,KEY_UP,KEY_A,KEY_W,KEY_RIGHT,KEY_DOWN,KEY_D,KEY_S]:
        var dir:=-1 if k in [KEY_LEFT,KEY_UP,KEY_A,KEY_W] else 1
        if book: card=posmod(card+dir,4)
        else: choice=posmod(choice+dir,4)
        music.play("click",1.+choice*.1)
        receipt_time=.0

func key(k: Key) -> void:
    if not active: return
    if k==KEY_ESCAPE or k==KEY_P:
        finish()
        return
    if hands: hands.key(k)
    if site==DESK:
        _desk_key(k)
    elif (k in [KEY_TAB,KEY_M] or (paused and k in CONTROLS)) and not round_.over:
        paused=not paused
        music.stop()
        music.play("click",.8 if paused else 1.3)
    elif paused:
        return
    elif k in [KEY_V,KEY_C] and site!=KISS:
        wide=not wide
    elif round_.over:
        # Never charge an extra credit through a last flipper/boost press.
        if after>.38 and k in CONTROLS: _new_game(true)
    elif not round_.playing:
        if k in [KEY_DOWN,KEY_S,KEY_UP,KEY_W] and credits>0:
            practice=not practice
            music.play("click")
        elif k in CONTROLS:
            _start()
    else:
        round_.key(k)
    game.hud.queue_redraw()

func step(dt: float,move: Vector2) -> void:
    if not active: return
    # E may have fired from inside Player.advance(). Restore our framing
    # after the final on-foot follow on that first simulation tick.
    if _opening:
        _camera()
        _opening=false
    age+=dt
    receipt_time=maxf(.0,receipt_time-dt)
    if site!=DESK and not paused:
        if not round_.over:
            var axis:=move
            # The normal on-foot input passes arrows to the camera. The
            # cabinets also accept them held, including simultaneous bats.
            if site in [RIDE,APPLE,PIN,SHIP]:
                var left:=Input.is_key_pressed(KEY_LEFT)
                var right:=Input.is_key_pressed(KEY_RIGHT)
                var down:=Input.is_key_pressed(KEY_DOWN)
                for device in _devices:
                    left=left or Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_LEFT)
                    right=right or Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_RIGHT)
                    down=down or Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_DOWN)
                axis.x=clampf(axis.x+float(right)-float(left),-1.,1.)
                if down: axis.y=-1.
                if _pin():
                    if Input.is_key_pressed(KEY_A) or left: round_.down[0]=.064
                    if Input.is_key_pressed(KEY_D) or right: round_.down[1]=.064
            round_.step(dt,axis)
            if round_.over:
                _complete()
            elif round_.playing and site!=KISS:
                if site==RIDE:
                    music.engine(round_.speed,round_.boost>.0,round_.brake)
                    music.rhythm(dt,122.+round_.speed*.56,1.,round_.customer or round_.boost>.0)
                elif site==APPLE:
                    music.rhythm(dt,117.,1.1892,round_.streak>=4)
                elif _pin() and round_.frenzy>.0:
                    music.rhythm(dt,142.,1.498 if site==SHIP else .89,true)
        else: after+=dt
    # The city HUD otherwise redraws at 30 Hz. Bat motion and the taxi must
    # follow every physics tick. No updates are requested while away.
    game.hud.queue_redraw()

func drive(dt: float,_move: Vector2) -> bool:
    if not active: return false
    _opening=false
    if hands:
        hands.walk(game.player,dt)
    else:
        game.player.turn_to(_yaw,dt)
        game.player.advance(dt,Vector3.ZERO,false,false,false,false)
    var reaching: bool=hands!=null and hands.weight<.92 and age<.82
    var linger: bool=console!=null and (reaching or (age<.46 and not round_.playing)) and game.camera.mode!=2 and game.camera.movement_amount>.0
    zoom=move_toward(zoom,.0 if wide or linger else 1.,dt*1.51 if game.camera.movement_amount>.0 else 1.)
    _camera()
    if console: console.operate(COLORS[site],round_.flash,dt)
    return true

func _camera() -> void:
    var cam: Camera3D=game.camera
    var size: Vector2=game.hud.size
    var aspect:=maxf(.1,size.x/maxf(1.,size.y))
    var local:=Basis(Vector3.UP,_yaw-PI)
    var aim:=Vector3.ZERO
    var height:=1.
    var pitch:=.0
    cam.set_cull_mask_value(11,false)
    cam.set_cull_mask_value(12,false)
    cam.fov=49.5
    # Shoot along each screen normal. Compose the game on that exact plane
    # in the HUD pass, so a change of 3D resolution never blurs the controls.
    if _screen():
        aim=Vector3(0,1.430795,-.77408)
        pitch=-.2
        _unit=minf(lerpf(.425,.839,smoothstep(.0,1.,zoom)),aspect*.6975)
        height=.456/_unit
    elif _pin():
        aim=Vector3(0,1.008,-1.103)
        pitch=-PI*.5+.12
        _unit=minf(lerpf(.628,.869,smoothstep(.0,1.,zoom)),aspect*1.7)
        height=1.214/_unit
    elif site==KISS:
        height=1.665
        aim=Vector3(height*aspect*.217,1.48,-.68)
    else:
        height=2.07
        aim=Vector3(height*aspect*.195,1.366,-1.861)
        pitch=-.118
        cam.fov=54.
    var frame:=local*Basis(Vector3.RIGHT,pitch)
    cam.global_transform=Transform3D(frame,_point+local*aim+frame.z*(height*.5/tan(deg_to_rad(cam.fov*.5))))
    if console:
        console.live(zoom<.77)
        if console.tube.visible:
            var blend:=1.-smoothstep(.0,.77,zoom)
            var screen:=_point+local*aim
            var side:=minf(1.,blend*1.54)
            var eye:=cam.global_position.lerp(_point+local*Vector3(0,1.852,.27),blend)+local.x*(.553*side)
            cam.fov=lerpf(49.5,58.,blend)
            var look:=screen+local*Vector3(-.023,-.043,.05)*blend
            cam.look_at_from_position(eye,look)
            cam.set_cull_mask_value(11,blend>.54)
            cam.set_cull_mask_value(12,blend>.54)

func cool(dt: float) -> void:
    if _cooling and not _cooling.fade(dt):
        _cooling=null

func finish() -> void:
    if not active: return
    canvas.hide()
    if console:
        if disconnecting and game.camera.mode!=2 and game.camera.movement_amount>.0:
            _cooling=console
        console.close(_cooling==console,round_)
        console=null
    disconnecting=false
    music.stop()
    round_=null
    game.camera.global_transform=_restore
    game.camera.fov=_lens
    game.camera.cull_mask=_mask
    game.hud.queue_redraw()
    super.finish()

func _hint() -> String:
    if site==DESK:
        if book: return "‹ ›  Druck wählen      A  Aktivieren      ↓  Theke" if pad else "← →  Druck wählen       Enter  Aktivieren       ↓  Theke"
        return "↑ ↓  Wählen       A  Bestätigen" if pad else "↑ ↓  Auswählen       Enter  Bestätigen       1–4  Direkt"
    if paused: return "A  Weiter" if pad else "Tab  Weiter"
    if round_.over:
        return "A  Zurück zum Start" if pad else "Enter  Zurück zum Start"
    var press:="A" if pad else "Leertaste"
    if not round_.playing:
        return press+"  Start"+("       ↑ ↓  Marke / Üben" if credits>0 else "       Üben gratis")
    var sides:="← →" if pad else "A / D"
    match site:
        RIDE: return sides+"  Spur       "+press+"  Turbo       ↓  Bremse"
        APPLE: return sides+"  Krug       "+press+"  Beben"
        NET: return "Steuerkreuz  Feld     A  Drehen     Y  Hilfe" if pad else "Pfeile  Feld     Leertaste / Q  Drehen     H  Hilfe"
        PIN,SHIP: return sides+"  Flipper       "+press+"  Start / Stoß"
        KISS: return press+"  Herztaste"
    return ""

func draw(d) -> void:
    if not active: return
    var size: Vector2=d.size
    var res:=VIEW
    var ratio:=size.y*_unit/VIEW.y
    var centre:=size*.5
    if site==DESK or site==KISS:
        res=Vector2(552,638) if site==DESK else Vector2(500,630)
        ratio=minf(size.x*.489/res.x,size.y*.828/res.y)
        centre=Vector2(size.x*.729,size.y*.484)
    elif _pin(): res=Vector2(384,720)
    canvas.position=(centre-res*ratio*.5).round()
    canvas.scale=Vector2.ONE*ratio
    canvas.size=res
    if console and console.tube.visible:
        canvas.hide()
        console.surface.queue_redraw()
    else:
        canvas.show()
        canvas.queue_redraw()
    if site==KISS:
        var machine: Oracle=round_
        var j:=machine.verdict if machine.over else clampi(roundi((1.-absf(1.-machine.phase()))*4.),0,4)
        # Each bulb on the cabinet has its own world position. Follow it
        # during the approach, bringing up its glow once clear of the player.
        var bulb:=_point+Basis(Vector3.UP,_yaw-PI)*Vector3(-.167,1.655-(4-j)*.126,-.652)
        var cam: Camera3D=game.camera
        var depth: float=(bulb-cam.global_position).dot(-cam.global_basis.z)
        if depth>cam.near and depth<2.3 and not cam.get_cull_mask_value(11):
            var location:=cam.unproject_position(bulb)*size/cam.get_viewport().get_visible_rect().size
            var scale:=size.y*.5/(tan(deg_to_rad(cam.fov*.5))*depth)
            var glow:=1.-smoothstep(1.84,2.3,depth)
            var c: Color=Oracle.INKS[j]
            d.draw_circle(location,scale*.064,Color(c,.18*glow))
            d.draw_circle(location,scale*.038,Color(c,.46*glow))
            d.draw_circle(location,scale*.023,Color(c,glow))
    var hint:=_hint()
    var escape:="B  Ende" if pad else "Esc  Ende"
    if site!=DESK and not paused:
        if site!=KISS: hint+="       R3  Ansicht" if pad else "       V  Ansicht"
        if not round_.over: hint+="       Back  Regeln" if pad else "       Tab  Regeln"
    var px:=clampi(roundi(size.y*.023),15,25)
    while px>11 and d.width(hint+"        "+escape,px,true)>size.x*.936: px-=1
    var w: float=d.width(hint,px,true)+d.width(escape,px,true)+px*4.4
    var start:=Vector2((size.x-w)*.5,size.y*.964).round()
    d.draw_rect(Rect2(start-Vector2(0,px*1.29),Vector2(w,px*1.92)),Color(DARK,.946))
    d.words(hint,start+Vector2(px*.85,.0),px,PAPER,true)
    d.words(escape,start+Vector2(w-px*.85-d.width(escape,px,true),.0),px,GOLD,true)

func _tube(target: Control) -> void:
    if not active or not console or target!=console.surface: return
    ink.d=target
    _glass()
    ink.d=canvas

func _glass() -> void:
    if not active: return
    var b:=ink
    b.shift()
    if site==DESK:
        _desk(b)
        return
    round_.paint(b)
    if paused: Help.paint(b,site,NAMES[site],COLORS[site],_pin(),site==KISS,round_.playing)
    elif round_.over: _result(b)
    elif not round_.playing: _title(b)
    if _screen(): b.glass()
    elif _pin(): b.glass(384)
    b.shift()

func _cost() -> String:
    if practice: return "ÜBEN   •   GRATIS"
    return "1 MARKE   •   START"

func _action(b: Ink,x: float,y: float,w: float,c: Color,sz:=27) -> void:
    var start:="A" if pad else "LEERTASTE"
    b.box(x-w*.5,y,w,54,c.lerp(PAPER,.09+.08*sin(age*5.)))
    b.text(start+"    "+_cost(),x,y+36,sz,DARK,w-21,0,b.mono)

func _title(b: Ink) -> void:
    var c: Color=COLORS[site]
    var best: int=records.get(site,0)
    var stock:="%d MARKEN"%credits if credits!=1 else "1 MARKE"
    if credits==0: stock="MARKEN AN DER THEKE"
    if site==KISS:
        b.box(0,561,500,69,DARK)
        _action(b,250,569,456,c)
        b.box(0,0,500,57,DARK)
        b.text("NACHTSPIEL   •   "+stock,250,38,21,GOLD,467,0,b.mono)
        return
    if _pin():
        b.box(0,0,384,720,Color(DARK,.36))
        b.box(10,109,364,442,Color(DARK,.944))
        b.box(10,109,364,5,c)
        b.text("NACHTSPIEL",192,161,23,c,305,0,b.mono)
        b.title("PECH &" if site==PIN else "RAUMFÄHRE",192,226,56,PAPER,334)
        b.title("SCHWEFEL" if site==PIN else "60329",192,285,56,c,334)
        b.text("Alle Puffer treffen",192,344,26,PAPER,321)
        b.text("für dreifache Punkte.",192,376,26,PAPER,321)
        b.text("3 Kugeln  •  "+stock,192,437,22,c,325)
        _action(b,192,471,330,c,22)
        b.text("BESTE  %06d"%best,192,698,23,PAPER,342,0,b.mono)
        return
    b.box(0,0,960,57,DARK)
    b.text("NACHTSPIEL  •  069",30,39,23,c,363,1,b.mono)
    b.text(stock+"   /   BESTE %06d"%best,929,39,23,PAPER,487,-1,b.mono)
    b.shift(480,149+3.*sin(age*2.),1.,-.041)
    var label: String=NAMES[site].to_upper()
    b.text(label,5,12,105,PINK,780,0,b.display)
    b.title(label,0,0,105,c,780)
    b.box(-249,26,498,40,DARK)
    b.text(NOSES[site],0,54,24,PAPER,480)
    b.shift()
    b.box(0,439,960,281,Color(DARK,.966))
    b.box(0,439,960,4,c)
    var guide: Array
    match site:
        RIDE: guide=["Am gelben Tor einsteigen lassen, am blauen absetzen.","3 Sterne laden den Turbo. Er schützt und sammelt für dich.","SUSI / OSTEND    88.410"]
        APPLE: guide=["Fang ganze Äpfel. Meide die durchgestrichenen Butzen.","Das Beben rettet weite Würfe und schleudert Butzen weg.","3 HERZEN   •   49 WÜRFE"]
        NET: guide=["Dreh die Leitungen, bis jede Station leuchtet.","Die Blitze speisen das Netz. Rote Enden sind offen.","3 NETZE   •   OHNE ZEITDRUCK"]
    b.text(guide[0],480,503,31,PAPER,889)
    b.text(guide[1],480,548,26,GREY,893)
    _action(b,480,576,530,c)
    b.text(guide[2],480,680,23,c,856,0,b.mono)

func _result(b: Ink) -> void:
    var c: Color=COLORS[site]
    if site==RIDE:
        Taxi.Radio.table(b,round_.score,round_.report,round_.stars,practice,gain,records.get(site,0),credits,after)
        return
    if site==KISS:
        b.box(0,570,500,60,DARK)
        var footer:="ÜBUNG" if practice else ("+1 STERN" if gain==1 else "+%d STERNE"%gain)
        b.text(footer+"   •   BESTE %d"%(records.get(site,0)/100),250,610,23,GOLD,457,0,b.mono)
        return
    var small:=_pin()
    var w:=384 if small else 960
    var mid:=w*.5
    var span:=w-40.
    b.box(0,0,w,720,Color(DARK,.82))
    b.box(0,101,w,506,Color(DARK,.94))
    b.box(0,101,w,5,c)
    var head: String=NAMES[site].to_upper()
    if round_.score>previous and not practice: head="NEUE BESTLEISTUNG"
    if practice: head="ÜBUNGSRUNDE"
    b.text(head,mid,170,34,c,span,0,b.display)
    b.title(Ink.number(round_.score),mid,285,109,PAPER,span)
    b.text(round_.report,mid,346,28,c,span)
    for i in 3:
        b.star(mid+81.*(i-1),419,34 if round_.stars>i else 22,GOLD if round_.stars>i else Color("4a3558"))
    var info:="Training zählt nicht für Preise." if practice else ("+1 Stern an der Theke" if gain==1 else ("+%d Sterne an der Theke"%gain if gain else "Beste Runde zählt für Preise"))
    b.text(info,mid,506,26,PAPER,span)
    b.text("BESTE %06d   •   "%records.get(site,0)+("1 MARKE" if credits==1 else "%d MARKEN"%credits),mid,562,24,GREY,span,0,b.mono)
    if after>.38: b.text("A   •   WEITER" if pad else "ENTER   •   WEITER",mid,666,25,GOLD,span,0,b.mono)

func _desk(b: Ink) -> void:
    b.box(0,0,552,638,Color("1b1020f8"))
    b.box(0,0,552,6,PINK)
    b.title("NACHTSPIEL",157,72,49,PAPER,265)
    b.text(game.euro(game.cash),522,63,25,GOLD,203,-1,b.mono)
    b.box(26,94,500,2,Color(PINK,.5))
    b.text("%d MARKEN"%credits if credits!=1 else "1 MARKE",30,136,24,GOLD,235,1,b.mono)
    b.star(396,128,15,GOLD)
    b.text("%d / 18"%_total(),522,136,23,PAPER,103,-1,b.mono)
    if book:
        b.shift(27,156,.51875)
        postcard.skyline(b,age,362.,card,card*93.,718.)
        postcard.water(b,age,362.,74.,card)
        b.shift()
        match card:
            1: postcard.cutter(b,338,361,1.08,age)
            2: postcard.tram(b,269,342,.67)
            3: postcard.crane(b,369,346,.805,age)
        postcard.car(b,139,356,.86,Taxi.PAINT[card],true,age)
        b.shift(27,156,.51875)
        b.box(0,405,960,55,DARK)
        b.text("FRANKFURT AM MAIN     //     0%d"%(card+1),480,441,30,PAPER,873,0,b.mono)
        b.shift()
        b.box(27,394,498,26,Color("1b1020"))
        b.box(0,156,27,240,Color("1b1020"))
        b.box(525,156,27,240,Color("1b1020"))
        for i in 4:
            b.box(27+127*i,402,118,7,Taxi.PAINT[i] if card==i else Color("5f3851"))
        b.text(CARD_NAMES[card],29,458,33,Taxi.PAINT[card],257,1)
        var tag: String="1 Stern" if CARD_PRICES[card]==1 else "%d Sterne"%CARD_PRICES[card]
        if CARD_PRICES[card]<=_total(): tag="Am Taxi" if livery==card else "Freigespielt"
        b.text(tag,523,458,23,GOLD,230,-1)
        b.text("Druck und Lack für dein Taxi",276,505,25,PAPER,493)
    else:
        var health:=mini(18,100-game.ordnung.health)
        var espresso:="Espresso" if health==0 else "Espresso  /  +%d"%health
        var entries:=["1 Spielmarke","6 Spielmarken",espresso,"Preise abholen"]
        var tags:=["1 €","5 €","2 €","Album"]
        for i in 4:
            var y:=161.+i*79.
            var focus:=choice==i
            b.box(27,y,498,68,GOLD if focus else Color("3c2036"))
            b.box(39,y+15,36,38,DARK if focus else Color("5b2b45"))
            b.text(str(i+1),57,y+42,21,GOLD if focus else PAPER,32,0,b.mono)
            b.text(entries[i],91,y+45,27,DARK if focus else PAPER,292,1)
            b.text(tags[i],503,y+44,24,DARK if focus else BLUE,107,-1,b.mono)
        b.text("Marken und Preise gelten für diese Sitzung.",276,516,21,GREY,499)
    b.box(29,543,494,1,Color(PINK,.5))
    var msg: String=receipt if receipt_time>.0 else ("Dein bester Lauf pro Gerät zählt." if book else "1 Marke je Spiel. Üben ist kostenlos.")
    b.text(msg,276,593,23,PAPER,501)
