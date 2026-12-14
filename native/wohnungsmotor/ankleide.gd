extends RefCounted
## The wardrobe and the fashion shop use a single inventory. The mirror
## reflects the actual actor, including unconfirmed fabric changes.
const Flat=preload("res://wohnung/wohnung.gd")
const PLACE:=Flat.ORIGIN+Vector3(-4.35,.0,4.14)
const GLASS:=Flat.ORIGIN+Vector3(-4.35,1.752,3.081)
var game
var active:=false
var choice:=0
var eye:=0
var confirm:=false
var _filming:=false
var _ready:=false
var _time:=.0
var _mask:=0
var _turn:=.0
var _worn:=0
var _names:PackedStringArray

func setup(owner_) -> void:
    game=owner_

func begin() -> bool:
    if active or game.player.state!="foot": return false
    _turn=.0
    eye=0
    _names=game.outfit.names("mode")
    _worn=game.outfit.current("mode")
    choice=_worn
    confirm=false
    _time=.0
    _ready=false
    _mask=game.camera.cull_mask
    # Fitting and confirmation must show what this purchase will cost.
    # Return to the recorded view on every exit, even travel and reset.
    _filming=game.hide_hud
    game.hide_hud=false
    if game.streit.selected!=game.streit.HANDS: game.streit.stow()
    active=true
    return true

func reset() -> void:
    if not active: return
    active=false
    confirm=false
    game.hide_hud=_filming
    _filming=false
    if choice!=game.outfit.current("mode"): game.outfit.restore()
    game.camera.cull_mask=_mask
    game.camera.reset()
    game.player.view_yaw=INF

func _choose(ix:int) -> void:
    if not _ready: return
    confirm=false
    var which:=wrapi(ix,0,_names.size())
    if not game.outfit.preview("mode",which): return
    choice=which
    game.wohnung.sound("wardrobe",GLASS,choice)

func key(k:Key) -> bool:
    if not active or k in [KEY_F3,KEY_F11]: return false
    match k:
        KEY_ESCAPE:
            if confirm: confirm=false
            else: reset()
        KEY_A,KEY_LEFT: _choose(choice-1)
        KEY_D,KEY_RIGHT: _choose(choice+1)
        KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
            _choose(k-KEY_1)
        KEY_C,KEY_V:
            eye=1-eye
            if _ready: _lens(true)
        KEY_SPACE: _turn=PI if _turn<1. else .0
        KEY_E,KEY_ENTER,KEY_KP_ENTER:
            if not _ready: return true
            if game.hide_hud:
                confirm=false
                game.hide_hud=false
                return true
            var cost:int=game.outfit.price("mode",choice)
            if choice==_worn:
                reset()
            elif cost>game.cash:
                confirm=false
            elif cost>0 and not confirm:
                confirm=true
            elif game.outfit.confirm("mode",choice):
                game.wohnung.sound("wardrobe",GLASS,choice)
                reset()
    return true

func _lens(cut:bool) -> void:
    var c=game.camera
    c.cull_mask=_mask|(1<<10)|(1<<11)
    var middle:=PLACE+Vector3(.0,.974,.0)
    var pivot:=PLACE+Vector3(-.546,1.41,1.777)
    if eye==1:
        pivot=PLACE+Vector3(.88,1.747,.84)
        middle=GLASS+Vector3(.12,-.187,.0)
    c.fov=63. if eye==0 else 41.
    c.look_at_from_position(pivot,middle)
    if cut: c.reset_physics_interpolation()

func drive(dt:float) -> void:
    _time+=dt
    var p=game.player
    var delta:Vector3=PLACE-p.global_position
    delta.y=.0
    var heading:=PI+_turn
    if not _ready and delta.length()>.23:
        heading=atan2(delta.x,delta.z)
    p.view_yaw=p.yaw+clampf(angle_difference(p.yaw,heading),-.403,.403)
    p.advance(dt,delta.limit_length(.24)/.24 if not _ready else Vector3.ZERO,false,true,false,false)
    p.view_yaw=INF
    if not _ready:
        game.camera.follow(dt)
        if delta.length()<.10 and p.pace<.27:
            _ready=true
            game.wohnung.sound("wardrobe",GLASS,choice)
            _lens(true)
        elif _time>3.97:
            reset()
    else:
        _lens(false)

func draw(d) -> void:
    if not _ready: return
    var cost:int=game.outfit.price("mode",choice)
    var label:="Im Schrank" if _worn!=choice else "Angezogen"
    var info:="E  Anziehen" if _worn!=choice else "E  Fertig"
    if cost>0:
        label="Nachtfalter   /   "+game.euro(cost)
        if cost>game.cash:
            label="Es fehlen "+game.euro(cost-game.cash)
            info="Nur Anprobe"
        elif confirm:
            label="Für "+game.euro(cost)+" kaufen?"
            info="E  Kauf bestätigen"
        else:
            info="E  Bestellen"
    var close:bool=d.size.x<950.
    var start:=Vector2(d.size.x*.045,d.size.y*.102).round()
    var w:=226. if close else 257.
    var width_px:=15 if close else 17
    var row:=30. if close else 36.
    var gold:=Color("f7c77f")
    var pale:=Color("f2eadc")
    var a:=Color("0c191af2")
    d.draw_rect(Rect2(start,Vector2(w,119.+row*_names.size())),a)
    d.draw_rect(Rect2(start,Vector2(w,2.)),gold)
    var p:=start+Vector2(15.,29.)
    d.words("GARDEROBE",p,14,gold,true)
    var balance:String=game.euro(game.cash)
    d.words(balance,Vector2(start.x+w-15.-d.width(balance,14),p.y),14,pale)
    for i in _names.size():
        p.y+=row
        if i==choice: d.draw_rect(Rect2(p+Vector2(-15.,-row*.70),Vector2(w,row)),Color("365450"))
        d.words("%02d"%(i+1),p,13,gold,true)
        d.words(_names[i],p+Vector2(34.,.0),width_px,pale,i==choice)
        if game.outfit.price("mode",i)==0:
            d.draw_circle(Vector2(start.x+w-21.,p.y-5.),3.,gold)
    p.y+=33.
    d.words(label,p,15,gold,true)
    p.y+=27.
    d.words(info,p,15,pale,true)
    var hint:="A / D   Blättern      Leertaste   Umdrehen      C   Spiegel      Esc   Zurück"
    d.center(hint,d.size.y*.947,13 if close else 15,pale,true,true)

