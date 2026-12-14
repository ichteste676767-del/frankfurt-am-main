extends RefCounted
## The street controllers still supply the exact offer and decide if a key
## works. Collect just their non-interactive labels for the play HUD. A game,
## conversation, vehicle, shop or movie always gets the real canvas instead.

var canvas
var game
var size: Vector2
var INK: Color
var AMBER: Color
var AQUA: Color
var LIGHT: Color
var _caption_left:=.0
var _intro:=.0
var car:=""
var extra:=""
var nearby:=PackedStringArray()
var speaker_color: Color
var _key_name:=""

func collect(hud) -> void:
    canvas=hud
    game=hud.game
    size=hud.size
    INK=hud.INK
    AMBER=hud.AMBER
    AQUA=hud.AQUA
    LIGHT=hud.LIGHT
    # F and 7 are now independent of the intro and subtitle timers.
    car=""
    extra=""
    nearby.clear()
    _key_name=""
    game.draw_world_ui(self)

func width(text: String,px: int,strong:=false) -> float:
    return canvas.width(text,px,strong)

func _key(k: String,_at: Vector2,_ink: Color) -> float:
    _key_name=k
    return maxf(24.,width(k,13,true)+14.)

func words(text: String,p: Vector2,px: int,ink: Color,strong:=false,edge:=false) -> void:
    if _key_name=="F":
        car=text
    elif _key_name=="7":
        extra=text
    elif text=="7" and px==13:
        # The pub draws its own cap for the alternate seat action.
        _key_name="7"
        return
    elif edge:
        canvas.words(text,p,px,ink,strong,edge)
    else:
        if nearby.is_empty():
            speaker_color=ink
        nearby.append(text)
    _key_name=""

func draw_rect(rect: Rect2,ink: Color,fill:=true,stroke:=-1.) -> void:
    # Panel and key backgrounds are drawn once, after measuring the labels.
    # Keep the separate world progress indicator at its original position.
    if rect.size.y<=4.:
        canvas.draw_rect(rect,ink,fill,stroke)

func draw_circle(pos: Vector2,radius: float,ink: Color) -> void:
    # The speaker marker stays at the projected location in the world.
    canvas.draw_circle(pos,radius,ink)

func draw_line(a: Vector2,b: Vector2,ink: Color,stroke: float,aa:=false) -> void:
    canvas.draw_line(a,b,ink,stroke,aa)

func center(text: String,y: float,px: int,ink: Color,strong:=false,edge:=false) -> void:
    canvas.center(text,y,px,ink,strong,edge)
