extends RefCounted
## Small, drawn signs for the shopfronts. Everything is painted on the same
## native HUD as the handset, including the ten-unit passage diagram.
const MILK:=Color("fff3db")
const INK:=Color("202038")
const PICK:=Color("acebd2")
const MUTED:=Color("c0c6d6")
const APRICOT:=Color("ffb18e")
const LILAC:=Color("d4b8ff")
const GOLD:=Color("ffd285")
const TINT:=[PICK,Color("add8ff"),GOLD,LILAC,APRICOT]
const TAB_ID:=-10
const GO_ID:=-20

static func storefront(g,v:Vector2,c:Color,base:Color) -> void:
    var x:=v.x
    var y:=v.y
    g._r(x-12.,y-4.,24.,16.,c,3)
    g._r(x-9.,y+2.,7.,6.,base,1)
    g._r(x+1.,y+.5,8.,12.,base,1)
    g._r(x+2.,y+6.,2.,2.,c,1)
    g._r(x-11.,y-12.,22.,3.,c,1)
    for i in 5:
        var dx:=6.*i-12.
        var left:=Vector2(x+dx*.75,y-8.)
        var p:=Vector2(x+dx,y-3.)
        var ink:=c if i%2==0 else base
        g.d.draw_colored_polygon(PackedVector2Array([left+Vector2(-2.31,0.),left+Vector2(2.31,0.),p+Vector2(3.,.0),p+Vector2(-3.,.0)]),ink)
        g.d.draw_circle(p,3.,ink,true,-1.,true)

static func _sign(g,id:String,v:Vector2,c:Color,paper:Color) -> void:
    var x:=v.x
    var y:=v.y
    var d=g.d
    match id:
        "cup":
            g._r(x-8,y-4,13,11,c,4)
            d.draw_arc(Vector2(x+5,y),3.7,-PI*.5,PI*.5,11,c,1.9,true)
            g._line(x-9,y+8.5,x+7,y+8.5,c,1.45)
            for i in 2: g._line(x-4+5*i,y-6,x-5+5*i,y-9,c,1.45)
        "cat","heart":
            if id=="cat":
                d.draw_colored_polygon(PackedVector2Array([v+Vector2(-9,-9),v+Vector2(0,-3),v+Vector2(9,-9),v+Vector2(8,3),v+Vector2(-8,3)]),c)
                d.draw_circle(v+Vector2.DOWN,8.,c,true,-1.,true)
                for i in [-1,1]:
                    d.draw_circle(v+Vector2(i*3.7,.0),1.25,paper,true,-1.,true)
                    g._line(x+i*5.,y+3.,x+i*10.,y+2.,c,1.1)
                d.draw_circle(v+Vector2(0,3),1.2,paper)
            else:
                for i in [-1,1]: d.draw_circle(v+Vector2(4*i,-2),5.2,c,true,-1.,true)
                d.draw_colored_polygon(PackedVector2Array([v+Vector2(-8.,1.),v+Vector2(8.,1.),v+Vector2(0.,9.)]),c)
        "music","vinyl":
            if id=="vinyl":
                d.draw_circle(v,9.3,c,true,-1.,true)
                d.draw_arc(v,6.6,3.55,4.79,11,paper,1.2,true)
                d.draw_circle(v,3.9,paper,true,-1.,true)
                d.draw_circle(v,1.3,c)
            else:
                g._line(x-4,y-5.8,x+7,y-8.5,c,3.)
                for i in 2:
                    var at:=v+Vector2(i*11.-6.,6.-i*2.7)
                    d.draw_circle(at,3.25,c,true,-1.,true)
                    g._line(at.x+2.25,at.y,at.x+2.25,at.y-12,c,1.87)
        "fruit":
            d.draw_circle(v+Vector2(-2.6,2.),6.2,c,true,-1.,true)
            d.draw_circle(v+Vector2(2.6,2.),6.2,c,true,-1.,true)
            g._line(x,y-2,x-2,y-9,c,1.83)
            g._line(x+1,y-6,x+6,y-9,c,2.77)
            g._line(x-6,y+1,x-4,y-2,paper,1.39)
        "cut":
            for i in [-1,1]:
                d.draw_circle(v+Vector2(i*4.4,5.5),3.45,c,false,1.8,true)
                g._line(x+2.8*i,y+3,x-7*i,y-8,c,2.)
            d.draw_circle(v,1.,paper)
        "hanger":
            d.draw_arc(v+Vector2.UP*5.,2.8,PI,TAU+PI*.5,15,c,1.7,true)
            g._line(x,y-3,x,y-1,c,1.8)
            for i in [-1,1]: g._line(x,y-1,x+i*9.5,y+6,c,1.9)
            g._line(x-9.5,y+6,x+9.5,y+6,c,1.9)
        "tower":
            g._r(x-6,y-5,10,14,c,1)
            g._r(x-4,y-8,6,4,c,1)
            g._line(x-1,y-10,x-1,y-7,c)
            g._r(x+5.5,y-1,3.5,10,c)
            for j in 3: g._r(x-4,y-3+4*j,6,1.7,paper)
        "photo":
            g._r(x-10,y-5,20,13,c,3)
            g._r(x-4,y-8,8,4,c,1)
            d.draw_circle(v+Vector2.DOWN*1.5,4.,paper,true,-1.,true)
            d.draw_circle(v+Vector2.DOWN*1.5,2.,c,true,-1.,true)
        "train":
            g._r(x-8,y-9,16,15,c,4)
            g._r(x-6,y-6,12,6,paper,2)
            for k in [-1,1]:
                d.draw_circle(v+Vector2(k*4.,3.),1.24,paper)
                g._line(x+k*4,y+5,x+k*7,y+9,c,1.7)
        "taxi":
            g._r(x-9,y-2,18,8,c,3)
            g._r(x-6,y-6,12,6,c,2)
            g._r(x-4,y-4,8,2,paper)
            g._r(x-2,y-9,4,2,c,1)
            for i in [-1,1]:
                g._r(x+5*i-2,y+5,4,3,c,1)
                d.draw_circle(v+Vector2(5*i,2),1.3,paper)
        "bike":
            for i in [-1,1]: d.draw_circle(v+Vector2(i*6,4),4.,c,false,1.5,true)
            g._line(x-6,y+4,x-2,y-3,c)
            g._line(x-2,y-3,x+1,y+4,c)
            g._line(x-6,y+4,x+1,y+4,c)
            g._line(x+1,y+4,x+4,y-3,c)
            g._line(x-2,y-3,x+4,y-3,c)
            g._line(x+6,y+4,x+3,y-7,c)
            g._line(x+3,y-7,x+7,y-7,c)
            g._line(x-5,y-5,x-1,y-5,c)
        "boat":
            g._r(x-5,y-4,10,5,c,1)
            g._r(x-1,y-8,4,5,c,1)
            d.draw_colored_polygon(PackedVector2Array([v+Vector2(-10,1),v+Vector2(10,1),v+Vector2(5,6),v+Vector2(-5,6)]),c)
            g._line(x-8,y+8.5,x+8,y+8.5,c)
        "moon":
            d.draw_circle(v,9.,c,true,-1.,true)
            d.draw_circle(v+Vector2(4,-4),7.6,paper,true,-1.,true)
            g._line(x+5,y-8,x+5,y-1,c,1.65)
            g._line(x+1.5,y-4.5,x+8.5,y-4.5,c,1.65)
        "ball":
            d.draw_circle(v,9.3,c,true,-1.,true)
            var hex:=PackedVector2Array()
            for i in 5:
                var ray:=Vector2.UP.rotated(TAU*i*.2)
                hex.append(v+ray*4.)
                d.draw_circle(v+ray*9.5,2.45,paper,true,-1.,true)
            d.draw_colored_polygon(hex,paper)
        "dice":
            g._r(x-8.5,y-8.5,17,17,c,4)
            for a in [Vector2.ZERO,Vector2(-4,-4),Vector2(-4,4),Vector2(4,-4),Vector2(4,4)]:
                d.draw_circle(v+a,1.6,paper,true,-1.,true)
        "game":
            g._r(x-10,y-5.,20,12,c,5)
            g._line(x-4,y-2,x-4,y+4,paper,1.83)
            g._line(x-7,y+1,x-1,y+1,paper,1.83)
            for i in 2: d.draw_circle(v+Vector2(i*3.4+3.,2.-i*2.4),1.35,paper,true,-1.,true)
            g._line(x,y-8,x,y-3,c,1.6)
        "paper":
            g._r(x-8,y-9,16,18,c,2)
            g._r(x-6,y-6,6,6,paper,1)
            for i in 2: g._r(x+1,y-6+3*i,5,1.53,paper)
            for i in 2: g._r(x-6,y+2+3*i,12,1.53,paper)
        _:
            g._r(x-10,y-5.,20,11,c,6)
            for i in 3: g._line(x-6+5*i,y+3,x-3+5*i,y-3,paper,1.54)

static func _directory(g,n,device) -> void:
    var area:String=n.district
    var x:=25.
    g._line(35,52,28,59,PICK,2.35)
    g._line(35,66,28,59,PICK,2.35)
    g.rects.append([Rect2(12.,40.,34.,38.),-2])
    g._s("Nebenan",47.,68.,23,g.IVORY,true)
    var w:=minf(125.,g.d.width(area,12,true))
    g._s(area,282.-w,65.,12,PICK,true,125.)
    g._r(21.,80.,268.,30.,Color("25293e"),11)
    for i in n.TABS.size():
        var size:float=[44.,58.,63.,45.,50.][i]
        if n.tab==i: g._r(x,83.,size,24.,TINT[i],8)
        g._cent(n.TABS[i],x+size*.5,99.,12,INK if n.tab==i else MUTED,true)
        g.rects.append([Rect2(x,78.,size,34.),TAB_ID-i])
        x+=size
    var y:=116.
    for i in range(n.first,mini(n.first+n.COUNT,device.rows.size())):
        var row=device.rows[i]
        var hot:bool=i==device.selected
        var accent:Color=TINT[n.tab] if hot else (GOLD if row.bay else MUTED)
        var bg:Color=accent if hot else Color("262b41")
        if hot: g._r(19.,y,272.,48.,Color("33394e"),12)
        g._r(26.,y+8.,32.,32.,bg,10)
        _sign(g,row.icon,Vector2(42,y+24),INK if hot else accent,bg)
        g._r(21.,y+3.,13.,13.,INK,6)
        g._cent(str(i-n.first+1),27.5,y+13.,10,accent,true)
        var distance:String="Aktiv" if n.follows(device.game,row) else n.metres(row.metres)
        var right:float=282.-g.d.width(distance,12,true)
        g._s(distance,right,y+20.,12,accent,true)
        g._s(row.name,67.,y+20.,15,g.IVORY,true,right-72.)
        g._s(row.activity,67.,y+37.,12,MUTED,false,216.)
        g.rects.append([Rect2(19.,y,272.,50.),i])
        y+=50.
    if device.rows.size()>n.COUNT:
        var height:=maxf(15.,242.*n.COUNT/device.rows.size())
        var start:float=n.first/float(device.rows.size()-n.COUNT)
        g._r(293.,119.+(242.-height)*start,2.,height,Color(MUTED,.72),1)

static func _slip(g,n,device) -> void:
    var row=device.rows[device.selected]
    var accent:Color=TINT[n.tab]
    g._r(19.,372.,272.,154.,MILK,14)
    var second:String=row.landmark
    if row.bay!=0:
        var bay:int=6-row.bay if n.from_north else row.bay
        var flank:int=-row.side if n.from_north else row.side
        second=("Ab Taunusstr." if n.from_north else "Ab Kaiserstr.")+" · %d. "%bay+("links" if flank<0 else "rechts")
        # Turn the two shop rows with the reader's end of the arcade.
        # The entrance named below the heading is always on the left.
        for i in 5:
            for side in [-1,1]:
                var marked:bool=i+1==bay and flank==side
                var x:=212.+14.*i
                var y:float=393.+side*7.
                g._r(x,y,11.,8.,Color("c84930") if marked else Color("c5b7a3"),2)
                if marked: g.d.draw_circle(Vector2(x+5.5,y+4.),1.68,MILK)
        g._line(199.,397.,208.,397.,INK,1.4)
        for side in [-1,1]: g._line(205.,397.+side*3.,208.,397.,INK,1.4)
    else:
        var index:="%d / %d"%[device.selected+1,device.rows.size()]
        g._s(index,278.-g.d.width(index,12,true),396.,12,Color("726450"),true)
    var stacked:=second!=""
    g._s(row.where,31.,392. if stacked else 397.,14,Color("8b422e"),true,197.)
    if stacked: g._s(second,31.,408.,12,Color("695447"),true,167. if row.bay else 249.)
    var lines:PackedStringArray=g._wrap(row.story,249.,13)
    for i in mini(3,lines.size()):
        g._s(lines[i],31.,(425. if stacked else 420.)+15.*i,13,INK,false,249.)
    g._s(n.advice(device.game,row),31.,472.,13,INK,true,249.)
    var block:String=n.block(device.game,row)
    var active:bool=n.follows(device.game,row)
    var text:String="Fußweg beenden" if active else ("Du bist hier" if row.metres<.46 else "Fußweg anzeigen")
    if block!="": text=block
    g._r(25.,482.,260.,38.,INK,10)
    g._s(("↵   " if block=="" else "")+text,37.,506.,14,accent if block=="" else MUTED,true,234.)
    if block=="" and not active and row.metres>=.46:
        var distance:String=n.metres(row.metres)
        g._s(distance,272.-g.d.width(distance,14,true),506.,14,accent,true)
    g.rects.append([Rect2(19.,480.,272.,46.),GO_ID])

static func paint(g,device) -> void:
    var n=device.nearby
    _directory(g,n,device)
    if device.rows.is_empty():
        g._cent("Hier ist es gerade still.",155.,222.,15,MUTED,true)
    else: _slip(g,n,device)
    g._cent("↑ ↓  wählen     ← →  Rubrik     1 – 5  direkt",155.,549.,12,MUTED)

