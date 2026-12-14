extends RefCounted
## Maßstabsabhängige geografische Namen bleiben in der Fensterauflösung.
## Die HUD-Ebene zeichnet anschließend Ziele, Wegweiser und Routen.
const DISTRICTS:=[
    [-982,-1415,"WESTEND",.144],
    [458,-1840,"NORDEND",.088],
    [2180,-1810,"BORNHEIM",.12],
    [1850,-726,"OSTEND",.15],
    [425,764,"SACHSENHAUSEN",.084],
    [-2351,2450,"NIEDERRAD",.08],
    [-1170,3300,"STADTWALD",.08],
    [-680,27,"BAHNHOFSVIERTEL",.39],
    [-176,-405,"BANKENVIERTEL",.47],
    [462,-888,"INNENSTADT",.38],
    [502,-335,"ALTSTADT",.61],
    [1134,-570,"FISCHERFELD",.47],
    [1585,113,"MAIN",.23],
    [117,171,"MAIN",.64]
]
const CELL:=512.
var _grid: Dictionary={}
var _last:=Rect2()
var _last_box:=Rect2()
var _ink: Array=[]
var _used: Array[Rect2]=[]
var _names: Dictionary={}

func _init(streets: Array) -> void:
    for row: Array in streets:
        var key:=Vector2i((Vector2(row[0],row[1])/CELL).floor())
        if not _grid.has(key):
            _grid[key]=[]
        _grid[key].append(row)

func _place(font: Font,p: Vector2,angle: float,text: String,px: int,color: Color,room:=INF) -> void:
    if _names.has(text) or not _last_box.has_point(p):
        return
    var w:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
    if w+12.>room:
        return
    var line:=Vector2(w*.5,0.).rotated(angle)
    var area:=Rect2(p-line,line*2.).abs().grow(px*.77+3.)
    if not _last_box.grow(-6.).encloses(area):
        return
    for taken in _used:
        if area.intersects(taken):
            return
    _used.append(area.grow(18.))
    _names[text]=true
    _ink.append([p,angle,Vector2(-w*.5,px*.34),text,px,color])

func _layout(font: Font,box: Rect2,source: Rect2) -> void:
    _last=source
    _last_box=box
    _ink.clear()
    _used.clear()
    _names.clear()
    var ratio:=box.size/source.size
    var scale:=ratio.x
    if scale<1.38:
        for district in DISTRICTS:
            if scale<district[3]:
                continue
            var p:=box.position+(Vector2(district[0],district[1])-source.position)*ratio
            var text: String=district[2]
            var tint:=Color("96ccdd") if text=="MAIN" else Color("bcd1c8")
            var spaced:=" ".join(text.split(""))
            _place(font,p,.0,spaced,11 if scale<.28 else 12,Color(tint,.88))
    if scale<.72:
        return
    var candidates: Array=[]
    for y in range(floori(source.position.y/CELL),ceili(source.end.y/CELL)):
        for x in range(floori(source.position.x/CELL),ceili(source.end.x/CELL)):
            candidates.append_array(_grid.get(Vector2i(x,y),[]))
    candidates.sort_custom(func(a: Array,b: Array):return a[5]>b[5] or (a[5]==b[5] and a[2]>b[2]))
    for row: Array in candidates:
        if (row[5]<3 and scale<1.13) or row[2]*scale<36.:
            continue
        var p:=box.position+(Vector2(row[0],row[1])-source.position)*ratio
        _place(font,p,row[3],row[4],12 if row[5]>=3 else 11,Color("d4e0dae2"),row[2]*scale)
        if _ink.size()>=26:
            break

func draw(canvas: Control,box: Rect2,source: Rect2) -> void:
    var font:=canvas.get("font") as Font
    if not font:
        return
    if source!=_last or box!=_last_box:
        _layout(font,box,source)
    for row: Array in _ink:
        canvas.draw_set_transform(row[0],row[1])
        canvas.draw_string_outline(font,row[2],row[3],HORIZONTAL_ALIGNMENT_LEFT,-1,row[4],3,Color("152329d9"))
        canvas.draw_string(font,row[2],row[3],HORIZONTAL_ALIGNMENT_LEFT,-1,row[4],row[5])
    if not _ink.is_empty():
        canvas.draw_set_transform(Vector2.ZERO)
