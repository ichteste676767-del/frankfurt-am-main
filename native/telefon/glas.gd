extends RefCounted
## Portrait artwork and glyphs are authored at 310 × 590 pt, then drawn
## directly on the native UI canvas so type stays sharp on Retina.
const W:=310.
const Local=preload("res://telefon/nebenan_glas.gd")
const H:=590.
const IVORY:=Color("fff9ee")
const AMBER:=Color("ffd39c")
const LIGHT:=Color("d4d7e6")
const DIM:=Color("aeb6ce")
const GLASS:=Color("14172a")
const AQUA:=Color("95e3dc")
const PALETTE:=[Color("60c5b9"),Color("e5cbaa"),Color("9ec5fa"),Color("ff927a"),Color("daaafa"),Color("f7c275"),Color("f1debb")]
var device
var d
var rects:=[]
var corner:=Vector2.ZERO
var scale:=1.
var now:=.0
var _art:GradientTexture2D
var _box:=StyleBoxFlat.new()

func at(pos:Vector2) -> int:
    var p:=(pos-corner)/scale
    for hit in rects:
        if hit[0].has_point(p): return hit[1]
    return -1

func _r(x:float,y:float,w:float,h:float,ink:Color,radius:=0) -> void:
    if radius<=0:
        d.draw_rect(Rect2(x,y,w,h),ink)
        return
    _box.bg_color=ink
    _box.set_corner_radius_all(radius)
    d.draw_style_box(_box,Rect2(x,y,w,h))

func _s(s:String,x:float,y:float,px:=14,ink:=IVORY,bold:=false,limit:float=0.) -> void:
    if limit>0. and d.width(s,px,bold)>limit:
        var end:=s.length()
        while end>0 and d.width(s.left(end)+"…",px,bold)>limit: end-=1
        s=s.left(end)+"…"
    d.words(s,Vector2(x,y),px,ink,bold)

func _cent(s:String,x:float,y:float,px:=14,ink:=IVORY,bold:=false) -> void:
    _s(s,x-d.width(s,px,bold)*.5,y,px,ink,bold)

func _line(a:float,b:float,x:float,y:float,col:Color,width:=1.5) -> void:
    d.draw_line(Vector2(a,b),Vector2(x,y),col,width,true)

func _sunset() -> void:
    if not _art:
        _art=GradientTexture2D.new()
        _art.fill_to=Vector2(.16,.964)
        _art.width=64
        _art.height=256
        var grade:=Gradient.new()
        grade.offsets=PackedFloat32Array([0.,.37,.625,.77,1.])
        grade.colors=PackedColorArray([Color("222746"),Color("764860"),Color("da7160"),Color("ffb674"),Color("46314a")])
        _art.gradient=grade
    var shape:=PackedVector2Array([Vector2(10.,220.)])
    for i in 2:
        var origin:=Vector2(36.+i*238.,36.)
        for k in 16:
            shape.append(origin+Vector2.LEFT.rotated((i+float(k)/15.)*PI*.5)*26.)
    shape.append(Vector2(300.,220.))
    var uv:=PackedVector2Array()
    for v in shape: uv.append((v-Vector2(10.,10.))/Vector2(290.,210.))
    d.draw_colored_polygon(shape,Color.WHITE,uv,_art)
    d.draw_circle(Vector2(230.,126.),34.,Color("ffd1a315"),true,-1.,true)
    d.draw_circle(Vector2(230.,126.),27.,Color("ffdea3"),true,-1.,true)
    for k in 6:
        var y:=107.+k*8.
        _r(232.+sin(k*4.74+now*.026)*25.,y,51.,1.4,Color("ffe1cd56"))
    # The river-facing silhouettes, including the offset roof and antenna
    # of the highest bank building and the cylindrical observation deck.
    for i in 28:
        var h:=22.+absf(sin(i*12.47+2.18)*cos(i*9.111+1.49))*45.
        _r(10.+10.*i,198.-h,11.,h,Color("8b4b54"))
    var ink:=Color("472e49")
    for row in [[18,153,16],[39,130,13],[60,148,19],[85,122,16],[110,138,27],[139,152,14],[171,113,13],[186,111,8],[219,164,22],[250,145,12],[263,133,14],[278,157,11]]:
        _r(row[0],row[1],row[2],198.-row[1],ink)
    _line(177,113,177,93,ink,1.)
    _r(171.,113.,14.,3.,AMBER,1)
    _r(89.,116.,10.,7.,ink)
    _r(92.,113.,4.,5.,ink)
    _line(94,117,94,105,ink)
    _r(109.,133.,28.,6.,ink,2)
    _r(118.,129.,9.,6.,ink)
    _r(266.,129.,7.,5.,ink)
    _r(267.,126.,4.,4.,ink)
    _line(269,127,269,116,ink)
    # Three tiers of winter gardens and the narrow antenna mast.
    var pen:=Color("291f36")
    _r(138.,104.,18.,83.,pen)
    _r(141.,94.,8.,14.,pen)
    _r(148.,100.,5.,6.,pen)
    _r(136.,110.,5.,78.,pen)
    _line(143,99,143,80,pen,1.3)
    _r(147.,110.,8.,8.,Color("c27865"))
    _r(138.,127.,7.,9.,Color("a96960"))
    _r(147.,145.,8.,8.,Color("a76560"))
    d.draw_circle(Vector2(143,80),1.2,Color(AMBER,.47+.45*sin(now*2.7)))
    for i in 32:
        var y:=161.+8.*sin(i*1.623)+8.*cos(i*3.725)
        _r(10.+i*9.,y,10.,199.-y,pen)
    for i in 73:
        var x:=15.+float((i*1297)%277)
        var y:=175.+float((i*197)%17)
        _r(x,y,1.6,1.,Color(AMBER,.34+.21*sin(i*.96)))
    # Iron footbridge and two stone piers across the river.
    var span:=Color("171627")
    _r(10.,195.,290.,9.,span)
    _r(10.,204.,290.,48.,Color("39304a"))
    _r(10.,201.,290.,2.,Color("f39266"))
    for i in range(0,32):
        var x:=77.+float((i*71)%195)
        _r(x,206.+float((i*21)%41),2.+float(i%7),.9,Color(AMBER,.147+.092*sin(i+now*.68)))
    for p in [84.,213.]:
        _r(p-6.,185.,12.,30.,span)
        _r(p-2.,162.,4.,28.,span)
        _r(p-4.,165.,8.,2.,span)
        _r(p-3.,159.,6.,2.,span)
    _line(10.,192.,300.,192.,span,3.)
    _line(10.,187.,84.,166.,span,2.)
    _line(84.,166.,146.,191.,span,2.)
    _line(146.,191.,213.,166.,span,2.)
    _line(213.,166.,300.,187.,span,2.)
    for i in 10:
        var x:=91.+i*13.
        _line(x,191.,x,191.-absf(x-149.)*.38,span,.78)
    _r(10.,227.,290.,36.,GLASS,0)
    for i in 14: _r(10.,199.+i*2.,290.,2.,Color(GLASS,i/14.))
    var clock:String=d._time_string()
    _s(clock,25.,87.,43,IVORY,true)
    var area:String=device.game.nav.district
    _s(area,27.,109.,13,IVORY,true,132.)
    var weather=device.game.city.weather
    var description:String="Regen" if weather.rain>.46 else "Niesel" if weather.rain>.1 else "Wolkig" if weather.cover>.58 else "Klar"
    _s(description,276.-d.width(description,13,true),64.,13,IVORY,true)

func _status() -> void:
    var c:=Color("fff9ef")
    _s("069" if device.page==device.Page.HOME else d._time_string(),30.,34.,12,c,true)
    _r(127.,21.,57.,13.,Color("080a12"),7)
    d.draw_circle(Vector2(173.,27.),3.8,Color("1c2231"))
    d.draw_circle(Vector2(172.,26.),1.3,Color("333e56"))
    for i in 4: _r(233.+i*4.,30.-i*2.3,2.4,2.+i*2.3,c)
    _r(255.,23.,22.,10.,Color(c,.44),3)
    _r(257.,25.,16.,6.,c,1)
    _r(278.,26.,2.,4.,Color(c,.6),1)

func _icon(id:int,v:Vector2) -> void:
    var ink:=Color("1e2035")
    var x:=v.x
    var y:=v.y
    match id:
        0:
            _r(x-14.,y-12.,28.,21.,ink,7)
            d.draw_colored_polygon(PackedVector2Array([v+Vector2(-7.,6.),v+Vector2(-9.,15.),v+Vector2(1.,8.)]),ink)
            for i in 3: d.draw_circle(v+Vector2(i*6.-6.,-1.),1.72,PALETTE[0],true,-1.,true)
        1:
            _r(x-14.,y-9.,28.,21.,ink,5)
            _r(x-6.,y-13.,12.,8.,ink,3)
            d.draw_circle(v+Vector2.DOWN*1.4,6.6,PALETTE[1],false,2.5,true)
            d.draw_circle(v+Vector2(9.,-5.),1.28,PALETTE[1])
        2:
            d.draw_circle(v+Vector2.UP*4.,10.,ink,true,-1.,true)
            d.draw_colored_polygon(PackedVector2Array([v+Vector2(-9.,0.),v+Vector2(9.,0.),v+Vector2(0.,15.)]),ink)
            d.draw_circle(v+Vector2.UP*4.,4.6,PALETTE[2],true,-1.,true)
        3:
            d.draw_colored_polygon(PackedVector2Array([v+Vector2(-15.,-12.),v+Vector2(15.,-12.),v+Vector2(0.,3.5)]),ink)
            _r(x-1.6,y-2.,3.,16.,ink)
            _r(x-8.,y+11.,16.,3.,ink,1)
            _line(x-9.,y-8.,x+9.,y-8.,PALETTE[3],2.)
        4:
            d.draw_circle(v,14.,ink,true,-1.,true)
            d.draw_circle(v,5.8,PALETTE[4],true,-1.,true)
            d.draw_circle(v,1.5,ink)
            d.draw_arc(v,10.,.57,1.36,12,PALETTE[4],1.,true)
            d.draw_arc(v,10.,3.71,4.5,12,PALETTE[4],1.,true)
        5:
            _r(x-14.,y-8.,28.,21.,ink,4)
            _r(x-7.,y-13.,14.,10.,ink,2)
            _r(x-4.,y-11.,8.,3.,PALETTE[5])
            _line(x-13.,y+1.,x+13.,y+1.,PALETTE[5],1.3)
            _r(x-2.,y-1.,4.,5.,PALETTE[5],1)

func _start() -> void:
    _sunset()
    _s("M A I N F U N K",27.,242.,11,DIM,true)
    _s(device.game.euro(device.game.cash),281.-d.width(device.game.euro(device.game.cash),12,true),242.,12,AMBER,true)
    for i in 6:
        var x:=60.+95.*(i%3)
        var y:=291.+97.*floorf(i/3.)
        var selected:bool=device.selected==i
        var color:Color=PALETTE[i]
        rects.append([Rect2(x-43.,y-34.,86.,89.),i])
        if selected: _r(x-31.,y-31.,62.,62.,Color(color,.32+device.pulse*1.6),20)
        _r(x-26.,y-26.,52.,52.,color,16)
        _icon(i,Vector2(x,y))
        _r(x-31.,y-30.,16.,16.,Color("232638"),8)
        _cent(str(i+1),x-23.,y-18.,11,IVORY,true)
        _cent(device.ICONS[i],x,y+45.,13,IVORY if selected else LIGHT,selected)
        if i==0:
            var count:=0
            for c in device.contacts:
                if c.unread: count+=1
            if count>0:
                _r(x+12.,y-31.,21.,21.,Color("eb5045"),11)
                _cent(str(count),x+22.,y-16.,13,IVORY,true)
    for i in 2:
        var hot:bool=device.selected==6+i
        var x:=20.+139.*i
        var accent:=Local.PICK if i else AMBER
        _r(x,452.,131.,68.,Color(accent,.24) if hot else Color("262a41"),17)
        _r(x+9.,464.,40.,43.,accent,13)
        if i: Local.storefront(self,Vector2(x+29.,486.),GLASS,accent)
        else: Local._sign(self,"train",Vector2(x+29.,486.),GLASS,accent)
        _r(x+4.,459.,16.,16.,GLASS,8)
        _cent(str(i+7),x+12.,471.,11,IVORY,true)
        _s(device.ICONS[6+i],x+55.,484.,13,IVORY,true)
        _s("Hier rein" if i else "Rad & Bahn",x+55.,501.,12,accent)
        rects.append([Rect2(x,452.,131.,68.),6+i])
    _cent("1 – 8   öffnen      ·      F1   wegstecken",155.,546.,13,DIM)

func _heading(title:String) -> void:
    _line(36.,61.,29.,68.,AMBER,2.2)
    _line(36.,75.,29.,68.,AMBER,2.2)
    rects.append([Rect2(12.,44.,37.,50.),-2])
    _s(title,52.,75.,21,IVORY,true,234.)
    _r(24.,93.,262.,1.,Color(IVORY,.16))

func _list() -> void:
    var y:=105.
    var start:=clampi(device.selected-5,0,maxi(0,device.rows.size()-7))
    var contacts:bool=device.page==device.Page.PEOPLE
    var songs:bool=device.page==device.Page.TAPE
    var store=device.game.kaiser.vinyl
    var is_night:bool=device.page==device.Page.EVENTS
    if device.rows.is_empty():
        _s("Noch keine Nachrichten",26.,140.,15,LIGHT,true)
        _s("Heute schon jemanden begrüßt?",26.,165.,14,DIM)
    for i in range(start,mini(start+7,device.rows.size())):
        var r=device.rows[i]
        var active:bool=device.selected==i
        if active: _r(19.,y,272.,55.,Color("30354d"),13)
        var num:=str(i+1) if i<9 else "0" if i==9 else "›"
        var title:String
        var detail:String
        var tone:=LIGHT
        if contacts:
            title=r.name
            detail=r.status
            tone=PALETTE[absi(String(r.id).hash())%6]
            _r(27.,y+10.,34.,34.,tone,17)
            _cent(title.left(1).to_upper(),44.,y+32.,16,GLASS,true)
            if r.unread: d.draw_circle(Vector2(55.,y+14.),5.6,Color("ef6554"),true,-1.,true)
        else:
            title=r[1]
            detail=r[2]
            if is_night and r[0] is int:
                var metres:=roundi(device.game.nav.point(r[0]).distance_to(device.game.player.global_position))
                detail=("%d m   ·   "%metres)+detail
            if songs and r[0]>=0:
                var cover:Texture2D=store.crate.jacket(r[0])
                if cover: d.draw_texture_rect(cover,Rect2(27.,y+10.,34.,34.),false)
                if store.crate.current==r[0] and store.worn: tone=AQUA
            else:
                _r(27.,y+10.,34.,34.,Color(IVORY,.08),11)
                _cent(num,44.,y+32.,15,AMBER,true)
        _s(title,72.,y+23.,15,tone if contacts or tone==AQUA else IVORY,true,201.)
        _s(detail,72.,y+42.,12,LIGHT,false,208.)
        rects.append([Rect2(19.,y,272.,55.),i])
        y+=60.
    if device.rows.size()>7:
        var height:=413.*7./float(device.rows.size())
        _r(293.,105.+(413.-height)*start/float(device.rows.size()-7),2.,height,DIM,1)
    _cent("↑ ↓   wählen      ↵   öffnen      Esc   zurück",155.,549.,12,DIM)

func _wrap(s:String,space:float,px:int) -> PackedStringArray:
    var lines:=PackedStringArray()
    var row:=""
    for word in s.split(" ",false):
        var next:=word if row.is_empty() else row+" "+word
        if not row.is_empty() and d.width(next,px)>space:
            lines.append(row)
            row=word
        else: row=next
    lines.append(row)
    return lines

func _thread() -> void:
    var answers:Array=device.rows
    var bottom:=522.
    for n in answers.size():
        var i:=answers.size()-n-1
        var lines:=_wrap(answers[i],219.,14)
        var h:=19.*lines.size()+16.
        var hot:bool=device.selected==i
        bottom-=h+5.
        _r(22.,bottom,266.,h,Color("f9ce9d") if hot else Color("2c3149"),11)
        _s(str(i+1),33.,bottom+22.,14,GLASS if hot else AMBER,true)
        for j in lines.size(): _s(lines[j],54.,bottom+22.+19.*j,14,GLASS if hot else IVORY)
        rects.append([Rect2(22.,bottom,266.,h),i])
    bottom-=13.
    var history:Array=device.game.post.history(device.focus)
    var start:=maxi(0,history.size()-1-device.offset)
    var first:=start
    for i in range(start,-1,-1):
        if i>=history.size(): break
        var item:Dictionary=history[i]
        var text:=_wrap(item.text,216.,14)
        var w:=.0
        for line in text: w=maxf(w,d.width(line,14))
        var block:=19.*text.size()+17.
        if bottom-block<98.: break
        first=i
        var mine:bool=item.mine
        var x:=261.-w if mine else 23.
        bottom-=block
        _r(x,bottom,w+24.,block,Color("a6e2d9") if mine else Color("373b55"),14)
        for j in text.size(): _s(text[j],x+12.,bottom+22.+j*19.,14,GLASS if mine else IVORY)
        bottom-=7.
    if first>0 or device.offset>0:
        _cent("← →   Verlauf        1 – 3   Antwort",155.,548.,13,DIM)
    else:
        _cent("Esc   zurück      ·      F1   wegstecken",155.,548.,13,DIM)

func paint(canvas) -> void:
    d=canvas
    now=device.game.elapsed
    scale=clampf(minf((d.size.y-32.)/H,d.size.x*.37/W),.55,maxf(1.,minf(d.size.x/1420.,d.size.y/840.)))
    var phase:=1.-smoothstep(.0,.241,device.age)
    corner=Vector2(d.size.x-W*scale-maxf(19.,d.size.x*.029),d.size.y-H*scale-maxf(14.,d.size.y*.05)+phase*H*scale).round()
    # On a small window use the whole safe height.
    corner.y=maxf(8.,corner.y)
    d.draw_set_transform(corner,.0,Vector2.ONE*scale)
    rects.clear()
    _r(-4.,3.,319.,595.,Color("04051150"),39)
    _r(-1.,68.,5.,21.,Color("50474e"),2)
    _r(-2.,109.,6.,43.,Color("b1a099"),3)
    _r(-2.,161.,6.,43.,Color("b1a099"),3)
    _r(305.,131.,7.,72.,Color("8b7e7d"),3)
    _r(.0,.0,W,H,Color("c9b8a5"),36)
    _r(1.65,1.65,W-3.3,H-3.3,Color("6b5b58"),34)
    _r(3.9,3.9,W-7.8,H-7.8,Color("08090f"),32)
    _r(10.,10.,W-20.,H-20.,GLASS,26)
    match device.page:
        device.Page.HOME: _start()
        device.Page.PEOPLE:
            _heading("Nachrichten")
            _list()
        device.Page.THREAD:
            _heading(device.room)
            _thread()
        device.Page.EVENTS:
            _heading("Heute in Frankfurt")
            _list()
        device.Page.TAPE:
            _heading("Mein Tape")
            _list()
        device.Page.RIDES:
            _heading("Unterwegs")
            _list()
        device.Page.NEARBY:
            Local.paint(self,device)
    _status()
    if device.timer>.0:
        _r(19.,506.,272.,52.,Color("d0ece8"),13)
        _cent(device.memory,155.,537.,13,GLASS,true)
    _r(114.,566.,82.,4.,Color(IVORY,.89),2)
    rects.append([Rect2(97.,556.,116.,24.),-3])
    d.draw_set_transform(Vector2.ZERO)
