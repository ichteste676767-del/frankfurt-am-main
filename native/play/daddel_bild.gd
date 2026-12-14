extends RefCounted
## Drawing coordinates on the cabinet glass. The offscreen canvas clips the
## fast-moving foreground at the bezel, independently of screen resolution.
const INK:=Color("100e22")
const NIGHT:=Color("211536")
const PAPER:=Color("fff4d7")
const PINK:=Color("ff4772")
const GOLD:=Color("ffda63")
const ICE:=Color("5af4e6")
const LILAC:=Color("c89aff")
const DIM:=Color("b8adca")
var d: CanvasItem
var display:=SystemFont.new()
var mono:=SystemFont.new()
var plain:=SystemFont.new()
var disk:=GradientTexture2D.new()
var glow:=GradientTexture2D.new()
var blank:=PackedVector2Array()

func _radial(texture: GradientTexture2D,stops: PackedFloat32Array,alpha: PackedFloat32Array) -> void:
    texture.width=128
    texture.height=128
    texture.fill=GradientTexture2D.FILL_RADIAL
    texture.fill_from=Vector2(.5,.5)
    texture.fill_to=Vector2(1.,.5)
    var colors:=PackedColorArray()
    for a in alpha: colors.append(Color(1.,1.,1.,a))
    texture.gradient=Gradient.new()
    texture.gradient.offsets=stops
    texture.gradient.colors=colors

func _init() -> void:
    # Godot tessellates every antialiased circle separately. Two tiny
    # radial masks handle the skyline windows, lamp flares and sparks.
    _radial(disk,[.0,.969,1.],[1.,1.,.0])
    _radial(glow,[.0,.36,.52,.71,1.],[.31,.27,.15,.09,.0])
    display.font_names=PackedStringArray(["Impact","DIN Condensed","Arial Black","DejaVu Sans"])
    display.font_weight=900
    mono.font_names=PackedStringArray(["Menlo","Consolas","DejaVu Sans Mono"])
    mono.font_weight=700
    plain.font_names=PackedStringArray(["Helvetica Neue","Inter","Arial","DejaVu Sans"])
    plain.font_weight=680

func text(s: String,x: float,y: float,sz: int,c:=PAPER,w:=960.,align:=0,font: Font=null) -> void:
    if font==null: font=plain
    var width:=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
    if width>w:
        sz=maxi(8,floori(sz*w/width))
        width=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
    d.draw_string(font,Vector2(roundf(x-(1.-align)*.5*width),roundf(y)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)

func title(s: String,x: float,y: float,sz: int,c:=PAPER,w:=920.) -> void:
    text(s,x+3,y+5,sz,INK,w,0,display)
    text(s,x,y,sz,c,w,0,display)

func box(x: float,y: float,w: float,h: float,c: Color) -> void:
    d.draw_rect(Rect2(x,y,w,h),c)

func dot(x: float,y: float,r: float,c: Color) -> void:
    if r<1.6:
        box(x-r,y-r,2.*r,2.*r,c)
    else:
        d.draw_texture_rect(disk,Rect2(x-r,y-r,2.*r,2.*r),false,c)

func halo(x: float,y: float,r: float,c: Color) -> void:
    d.draw_texture_rect(glow,Rect2(x-r,y-r,2.*r,2.*r),false,c)

func ring(x: float,y: float,r: float,c: Color,w:=2.) -> void:
    d.draw_arc(Vector2(x,y),r,.0,TAU,40,c,w,true)

func line(x: float,y: float,x2: float,y2: float,c: Color,w:=2.) -> void:
    d.draw_line(Vector2(x,y),Vector2(x2,y2),c,w,true)

func poly(p: PackedVector2Array,c: Color) -> void:
    # The road and reflections are convex strips. Send their four corners
    # directly instead of generating an arbitrary polygon at 60 Hz.
    if p.size()==4:
        d.draw_primitive(p,PackedColorArray([c,c,c,c]),blank)
    elif p.size()==3:
        d.draw_primitive(p,PackedColorArray([c,c,c]),blank)
    else:
        d.draw_colored_polygon(p,c)

func shift(x:=.0,y:=.0,scale:=1.,angle:=.0) -> void:
    d.draw_set_transform(Vector2(x,y),angle,Vector2.ONE*scale)

func star(x: float,y: float,r: float,c: Color) -> void:
    var p:=PackedVector2Array()
    for i in 8:
        p.append(Vector2(x,y)+Vector2.from_angle(PI*i*.25)*r*(.32 if i%2 else 1.))
    poly(p,c)

func heart(x: float,y: float,r: float,c: Color) -> void:
    dot(x-r*.43,y-r*.29,r*.54,c)
    dot(x+r*.43,y-r*.29,r*.54,c)
    poly([Vector2(x-r*.859,y+r*.04),Vector2(x,y-r*.37),Vector2(x+r*.859,y+r*.04),Vector2(x,y+r*.96)],c)

func glass(w:=960,h:=720) -> void:
    for y in range(0,h,4):
        box(0,y,w,1,Color(INK,.115))
    for j in 9:
        d.draw_rect(Rect2(j,j,w-j*2,h-j*2),Color(INK,.62-.065*j),false,1.)
    poly([Vector2(0,0),Vector2(w*.44,0),Vector2(w*.13,h),Vector2(0,h)],Color(PAPER,.021))

static func number(n: int) -> String:
    if n<1000: return str(n)
    return "%d.%03d"%[n/1000,n%1000]
