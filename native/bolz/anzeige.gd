extends RefCounted
## A small score, brief local remarks, and the actual trajectory while E
## is held. Draw through the existing canvas so H also hides every cue.
const Ball=preload("res://bolz/ball.gd")
const GOLD:=Color("ffcc72")
const SEA:=Color("82e0d9")
const MILK:=Color("fff9ed")
const NIGHT:=Color("0d171cdf")
var _panel:=StyleBoxFlat.new()
var _speaker: Node3D
var _words:=""
var _speech:=.0
var _mark:=""
var _time:=.0
var _winner:=false
var _preview:=Ball.new()

func _init() -> void:
    _panel.bg_color=NIGHT
    _panel.set_corner_radius_all(7)
    _panel.border_color=Color(1.,.91,.73,.11)
    _panel.set_border_width_all(1)

func clear() -> void:
    _speaker=null
    _speech=.0
    _time=.0
    _winner=false

func mark(outcome: String,goals: int,saves: int,result: bool) -> void:
    _mark=outcome
    _time=1.8
    _winner=result
    if result:
        _time=3.15
        _mark="DEIN SPIEL" if goals>saves else "BENS SPIEL"

func tick(dt: float) -> void:
    _time-=dt
    _speech-=dt

func say(actor: Node3D,line: String,span: float) -> void:
    _speaker=actor
    _words=line
    _speech=span

func _board(d,pitch) -> void:
    var left:=Vector2(d.size.x*.5-101.,21.)
    var box:=Rect2(left,Vector2(202.,33.))
    d.draw_style_box(_panel,box)
    d.words("DU",left+Vector2(12.,22.),14,GOLD,true)
    d.words("BEN",left+Vector2(160.,22.),14,SEA,true)
    for i in 3:
        var p:=left+Vector2(49.+14.*i,16.5)
        var q:=left+Vector2(151.-14.*i,16.5)
        d.draw_circle(p,4.2,GOLD,i<pitch.goals,-1. if i<pitch.goals else 1.,true)
        d.draw_circle(q,4.2,SEA,i<pitch.saves,-1. if i<pitch.saves else 1.,true)
    d.draw_line(left+Vector2(101.,10.),left+Vector2(101.,23.),Color(1.,1.,1.,.32),1.)
    if _time>.0:
        var opacity:=smoothstep(.0,.32,_time)
        d.center(_mark,78.+4.*(1.-opacity),17 if _winner else 15,Color(MILK,opacity),true,true)

func _call(d,pitch,cam: Camera3D) -> void:
    if _speech<=.0 or not is_instance_valid(_speaker): return
    var where: Vector3=_speaker.global_position+Vector3.UP*2.13
    if cam.is_position_behind(where): return
    var pixel:=cam.unproject_position(where)
    if pixel.x<-.2*d.size.x or pixel.x>1.2*d.size.x: return
    var who: String="Mila" if _speaker==pitch.mate else "Ben"
    var ink:=GOLD if _speaker==pitch.mate else SEA
    var px:=14 if d.size.x<1120. else 16
    var width: float=d.width(_words,px,true)
    var name_width: float=d.width(who,px,true)
    var span:=width+name_width+36.
    if d.size.x<span+24.: return
    var x:=clampf(pixel.x-span*.5,12.,d.size.x-span-12.)
    var y:=clampf(pixel.y-23.,94.,d.size.y-154.)
    var rect:=Rect2(x,y,span,px+17.)
    var anchor:=Vector2(clampf(pixel.x,x+9.,x+span-9.),rect.end.y+2.)
    d.draw_style_box(_panel,rect)
    d.draw_circle(anchor,2.4,ink,true,-1.,true)
    d.words(who,Vector2(x+12.,y+px+5.),px,ink,true)
    d.words(_words,Vector2(x+24.+name_width,y+px+5.),px,MILK,true)

func _aim(d,pitch,cam: Camera3D) -> void:
    _preview.p=pitch.ball.p
    _preview.in_net=false
    _preview.wet=pitch.ball.wet
    _preview.kick(pitch.shot_velocity())
    var target:=Vector2.INF
    var end:=false
    for i in 24:
        _preview.step(.049,false)
        var q: Vector3=pitch.to_global(_preview.p)
        if cam.is_position_behind(q): continue
        target=cam.unproject_position(q)
        if _preview.p.z>=Ball.LINE-.02 or _preview.hits&Ball.FRAME:
            end=true
            break
        if not Rect2(Vector2.ZERO,d.size).has_point(target): continue
        var live: bool=float(i)/18.<pitch.power
        d.draw_circle(target,2.9 if live else 2.3,Color(.02,.04,.05,.6),true,-1.,true)
        d.draw_circle(target,1.88 if live else 1.38,GOLD if live else MILK,true,-1.,true)
    if target.is_finite() and end:
        d.draw_circle(target,8.,Color(.03,.065,.074,.72),false,3.,true)
        d.draw_circle(target,8.,MILK,false,1.45,true)
    var origin:=Vector2(d.size.x*.5-61.,d.size.y-93.)
    d.draw_line(origin,origin+Vector2.RIGHT*122.,NIGHT,6.,true)
    d.draw_line(origin,origin+Vector2.RIGHT*(1.+pitch.power*121.),GOLD,3.,true)

func draw(pitch,display) -> void:
    var d=display if display is Control else display.canvas
    var camera: Camera3D=pitch.game.camera
    if d.size.x<430. or pitch.game.hide_hud: return
    if pitch.playing>.0 and pitch._player.distance_squared_to(pitch.SPOT)<12.*12.:
        _board(d,pitch)
    if pitch.charging and pitch._hold>pitch.TAP: _aim(d,pitch,camera)
    elif pitch.game.hud._caption_left<=.0: _call(d,pitch,camera)
