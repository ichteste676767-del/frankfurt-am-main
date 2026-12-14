extends RefCounted
## Cut-paper skyline, river and traffic shared by the night run and souvenir
## prints. Each tower is drawn from its own blueprint, left bank to right.
const Ink=preload("res://play/daddel_bild.gd")
const GOLD:=Ink.GOLD
const PINK:=Ink.PINK
const BLUE:=Ink.ICE
const DARK:=Ink.INK
const PAPER:=Ink.PAPER
const SKY:=[Color("251344"),Color("140e30"),Color("102043"),Color("392954")]
const GLOW:=[Color("ff765a"),Color("b43176"),Color("4465ab"),Color("ffb06e")]
const BUILDINGS:=[
    [42,132,22,1],[103,81,39,0],[158,159,61,2],[213,110,33,0],[249,114,32,0],
    [326,63,54,0],[386,100,28,0],[455,179,67,3],[527,121,43,4],[579,72,48,0],
    [632,152,52,5],[695,87,46,0],[789,65,57,0],[847,109,32,6],[906,51,59,0],[961,62,47,0]]
var twinkle:=PackedVector3Array()
var cloud:=PackedVector4Array()
var blocks:=PackedVector4Array()
var river:=PackedVector4Array()

func _init() -> void:
    var r:=RandomNumberGenerator.new()
    r.seed=60329
    for i in 58:
        twinkle.append(Vector3(r.randf()*960.,r.randf()*167.,r.randf_range(.55,1.77)))
    for i in 13:
        cloud.append(Vector4(r.randf()*960.,r.randf_range(68.,201.),r.randf_range(31.,181.),r.randf_range(1.,4.)))
    for i in 69:
        blocks.append(Vector4(-70.+i*17.,r.randf_range(24.,84.),r.randf_range(17.,62.),r.randf_range(.15,.43)))
    for i in 165:
        river.append(Vector4(r.randf()*960.,r.randf()*100.,r.randf_range(8.,56.),r.randf_range(1.,4.)))

func _tower(b: Ink,x: float,base: float,plan: Array,t: float,palette: int) -> void:
    var h: int=plan[1]
    var w: int=plan[2]
    var style: int=plan[3]
    var y:=base-h
    var c:=Color("1a1531")
    var rim: Color=GLOW[palette].lerp(PAPER,.2)
    var lit:=BLUE if palette==2 else GOLD
    x=roundf(x)-floorf(w*.5)
    var mid:=x+w*.5
    if style==1:
        b.poly([Vector2(x,base),Vector2(mid-3,y-17),Vector2(mid+3,y-17),Vector2(x+w,base)],c)
        for j in 4:
            b.box(mid-23+j,y+j*5,46-j*2,5,c if j!=2 else lit)
        b.box(mid-1,y-41,2,39,c)
    elif style==6:
        b.box(x,y+24,w,h-24,c)
        b.box(x+3,y,w-6,29,c)
        b.poly([Vector2(x+2,y),Vector2(mid,y-46),Vector2(x+w-2,y)],c)
        b.ring(mid,y+13,5,lit)
        for j in 4:
            b.box(x+4+j*7,y+33,3,14,Color("d96852"))
        b.box(x-23,base-37,77,37,c)
        return
    else:
        b.box(x,y,w,h,c)
        b.box(x,y,w,2,rim)
        b.box(x,y,w*.27,h,Color("3b2047"))
        b.box(x+1,y+1,2,h-1,Color(rim,.42))
        if style==2:
            b.box(x+4,y-15,w-8,16,c)
            b.poly([Vector2(x+5,y-15),Vector2(mid,y-61),Vector2(x+w-5,y-15)],c)
            b.poly([Vector2(x+6,y-15),Vector2(mid,y-60),Vector2(mid-7,y-15)],Color("ad4666"))
            b.box(mid-5,y+5,4,h-5,Color(rim,.66))
        if style==3:
            b.box(x+12,y-19,w-17,21,c)
            b.box(x+23,y-34,w-33,37,c)
            b.box(x+w-13,y-68,3,74,lit)
            b.box(x+w-16,y-29,3,h+29,Color(lit,.87))
            b.box(x+19,y-22,2,h+22,rim)
            b.box(x+24,y-31,w-38,4,lit)
        if style==4 or style==5:
            b.box(mid-1,y-42,2,43,c)
            b.box(x+3,y-7,w-6,9,c)
        for j in range(7,h-4,9):
            var seed_: int=plan[0]+j*11
            if style==3 and j%36==7:
                b.box(x+3 if j%72==7 else x+16,y+j,w-23,6,lit)
            else:
                for k in range(5,w-5,9):
                    var m: int=(seed_*k+int(k/9)*3)%17
                    if m%4==0: continue
                    var window:=Color(lit,.93 if m<5 else .36) if m<9 else Color(rim,.27)
                    b.box(x+k,y+j,6,3 if style!=5 else 2,window)
    if style in [1,3,4,5]:
        var lamp:=Vector2(x+w-12 if style==3 else mid,y-(68 if style==3 else 42))
        if sin(t*3.+x*.011)>.0: b.halo(lamp.x,lamp.y,9,PINK)
        b.dot(lamp.x,lamp.y,2,PINK)

func skyline(b: Ink,t: float,base: float,palette: int,scroll: float,sun_x:=694.,dissolve:=.0) -> void:
    var high: Color=SKY[palette]
    var low: Color=GLOW[palette]
    if dissolve>.0:
        high=high.lerp(SKY[palette+1],dissolve)
        low=low.lerp(GLOW[palette+1],dissolve)
    for i in 54:
        b.box(0,i*base/54.,960,base/54.+1.,high.lerp(low,pow(float(i)/53.,1.4)))
    for p in twinkle:
        b.dot(p.x,p.y,p.z,Color(PAPER,.61+.25*sin(p.x*5.+t*2.)))
    var moon:=PAPER if palette in [1,2] else GOLD
    if dissolve>.0: moon=moon.lerp(PAPER if palette+1 in [1,2] else GOLD,dissolve)
    b.halo(sun_x,base-139,129,moon)
    b.dot(sun_x,base-139,64,moon)
    for i in 7:
        b.box(sun_x-65,base-134+i*9,130,1.+i*.65,high.lerp(low,.56))
    for p in cloud:
        b.box(fposmod(p.x+t*3.,1130.)-153.,p.y,p.z,p.w,Color(low,.46))
    for v in blocks:
        var x:=fposmod(v.x-scroll*.4+110.,1180.)-110.
        b.box(x,base-v.y,v.z,v.y,DARK.lerp(low,v.w))
        b.box(x+5,base-v.y-6,9,6,DARK.lerp(low,v.w))
    for v: Array in BUILDINGS:
        var x:=fposmod(v[0]-scroll+56.,1024.)-56.
        _tower(b,x,base,v,t,palette)
    b.box(0,base-7,960,8,DARK)
    for i in 36:
        b.box(i*27,base-5,18,3,BLUE if i%7==0 else GOLD)

func water(b: Ink,t: float,base: float,h: float,palette: int) -> void:
    var col: Color=GLOW[palette]
    b.box(0,base,960,h,Color("241935"))
    for j in 17:
        var xx:=fposmod(j*123.7+sin(t*2.+j)*3.,960.)
        var length:=h*(.41+.36*sin(j*6.86))
        var tint:=GOLD if j%3==0 else PINK
        b.poly([Vector2(xx-12,base),Vector2(xx+12,base),Vector2(xx+40,base+length),Vector2(xx-31,base+length)],Color(tint,.08))
        for k in 6:
            b.box(xx+sin(t*7.+k)*9.-8,base+(k+.3)*length/6.,15+k,3,Color(tint,.31-.042*k))
    for j in 18:
        var c:=col if j%3 else BLUE
        b.box(j*56,base,32,h,Color(c,.13))
    var i:=0
    for p in river:
        var y:=p.y*.01
        var c: Color=[col,BLUE,PINK,PAPER,GOLD][i%5]
        b.box(p.x+cos(i+t*2.)*5.,base+y*h,p.z,p.w,Color(c,.18+.57*(1.-y)))
        i+=1

func tram(b: Ink,x: float,y: float,scale: float) -> void:
    b.shift(x,y,scale)
    b.line(44,-40,63,-52,DARK,3.)
    b.line(63,-52,37,-61,DARK,3.)
    for j in 3:
        var u:=j*115.
        b.box(u,-41,114,41,DARK)
        b.box(u+2,-38,110,32,Color("2cc1bf"))
        b.box(u+4,-34,106,17,Color("334267"))
        for k in 6:
            b.box(u+8+k*17,-31,13,12,PAPER if k%4==0 else GOLD)
            b.dot(u+14+k*17,-22,3,DARK)
        b.box(u+4,-12,106,4,PINK)
        b.box(u+44,-36,24,31,DARK)
        b.box(u+46,-32,8,14,GOLD)
        b.box(u+57,-32,8,14,GOLD)
        for a in [13,92]:
            b.dot(u+a,-3,6,DARK)
    b.box(338,-13,4,5,PAPER)
    b.shift()

func car(b: Ink,x: float,y: float,s: float,paint: Color,taxi: bool,t: float,lean:=.0,boost:=.0,van:=false) -> void:
    b.shift(x,y,s,lean*.048)
    var low:=paint.darkened(.48)
    var trim:=paint.lerp(PAPER,.54)
    var glass:=Color("30284e")
    var roof:=-102. if van else -81.
    var side:=70. if van else 49.
    b.box(-93,2,186,8,Color(DARK,.66))
    for sign_: int in [-1,1]:
        var u:=sign_*62.
        b.poly([Vector2(u-13,-8),Vector2(u+12,-8),Vector2(u+sign_*25+25,68),Vector2(u+sign_*25-25,68)],Color(PINK,.17))
        b.box(u-15,-22,30,24,DARK)
        b.box(u-9,-14,3,16,Color("403548"))
        if boost>.0:
            var l:=71.+19.*sin(t*39.+sign_)
            b.poly([Vector2(u-23,-14),Vector2(u+23,-14),Vector2(u*1.35,l)],BLUE)
            b.poly([Vector2(u-14,-14),Vector2(u+14,-14),Vector2(u*1.2,l*.7)],PAPER)
    b.poly([Vector2(-85,-8),Vector2(-88,-48),Vector2(-70,-57),Vector2(-side,roof),
        Vector2(side,roof),Vector2(70,-57),Vector2(88,-48),Vector2(85,-8)],DARK)
    b.poly([Vector2(-82,-21),Vector2(-84,-46),Vector2(-66,-55),Vector2(3*lean-side+2,roof+3),
        Vector2(3*lean+side-2,roof+3),Vector2(66,-55),Vector2(84,-46),Vector2(82,-21)],paint)
    b.poly([Vector2(-59,-55),Vector2(4*lean-side+7,roof+7),Vector2(4*lean+side-7,roof+7),Vector2(59,-55)],glass)
    b.poly([Vector2(-48,-56),Vector2(-33,roof+8),Vector2(4,roof+8),Vector2(-21,-56)],Color("56558c"))
    for u in [-32,32]:
        b.dot(u,-59,6,DARK)
        b.box(u-12,-56,24,3,DARK)
    if taxi:
        b.box(-22,roof-13,44,15,DARK)
        b.box(-20,roof-11,40,12,GOLD)
        b.text("TAXI",0,roof-1,11,DARK,38,0,b.mono)
        for i in 19:
            b.box(-66+i*7,-52+(i%2)*4,7,4,DARK)
    b.box(-80,-44,160,4,trim)
    b.box(-82,-39,164,18,DARK)
    b.box(-82,-21,164,7,low)
    b.box(-77,-18,154,3,trim)
    for sign_: int in [-1,1]:
        b.box(sign_*80-10,-57,20,7,DARK)
        b.box(sign_*80-8,-56,16,3,paint)
        var u:=sign_*57.
        b.halo(u,-31,24,PINK)
        b.box(u-21,-36,42,10,PINK)
        b.box(u-18,-34,28,4,Color("ffb69e"))
        b.box(u+13,-34,5,6,GOLD)
        b.box(sign_*48-9,-14,18,4,Color("817189"))
    b.box(-21,-34,42,11,PAPER)
    if taxi: b.text("F · 069",0,-25,10,DARK,40,0,b.mono)
    b.shift()

func cutter(b: Ink,x: float,y: float,scale: float,t: float) -> void:
    # River-bus cabin windows and a three-part reflected wake.
    b.shift(x,y+sin(t*3.)*1.6,scale)
    for i in 3:
        var dx:=fposmod(t*23.+i*17.,48.)
        b.box(-52.-dx,3.+i*4.,63.+dx,2,Color(BLUE,.59))
    b.poly([Vector2(-5,-17),Vector2(146,-17),Vector2(133,0),Vector2(6,0)],DARK)
    b.box(6,-16,127,7,PINK)
    b.box(8,-31,113,15,PAPER)
    b.box(75,-46,32,14,BLUE)
    b.box(77,-45,27,9,DARK)
    b.box(72,-50,37,5,DARK)
    b.box(88,-62,3,14,PAPER)
    b.dot(89,-63,3,PINK)
    b.box(1,-34,125,4,DARK)
    for i in 8:
        b.box(12+i*13,-28,10,9,DARK)
        b.box(13+i*13,-27,8,7,GOLD if i%3 else BLUE)
        b.box(12+i*13,5+i%2*4,11,2,Color(GOLD,.47))
    b.shift()

func crane(b: Ink,x: float,y: float,s: float,t: float) -> void:
    b.shift(x,y,s)
    var steel:=Color("281635")
    for leg: int in [-1,1]:
        b.line(leg*33.,0,leg*9.,-88,steel,11.)
    b.box(-31,-102,59,23,steel)
    b.box(8,-99,16,12,GOLD)
    b.line(0,-95,20,-170,steel,10.)
    b.line(-41,-111,149,-208,steel,10.)
    b.line(-41,-111,16,-184,steel,4.)
    b.line(16,-184,149,-208,steel,3.)
    b.line(16,-184,96,-182,steel,2.)
    b.line(146,-208,146,-113,steel,2.)
    b.box(143,-112,7,9,steel)
    b.box(-51,-125,28,21,steel)
    b.dot(16,-184,3,PINK)
    b.dot(149,-208,3,PINK)
    if sin(t*2.7)>.0: b.halo(149,-208,13,PINK)
    b.shift()
