extends RefCounted
## The chalkboard, bottle green paint and finch on Pit's actual signs.
const PINE:=Color("003e38")
const DEEP:=Color("062b29f7")
const INK:=Color("102426")
const MINT:=Color("99e3c2")
const IVORY:=Color("fff1ce")
const GOLD:=Color("ffbf30")
const RED:=Color("cb321e")
const CORAL:=Color("ff8062")
const BONE:=Color("eee4ce")
const GREY:=Color("c0d0bf")
const TILE:=Color("fff7dd")
const SHADE:=Color("001412b5")
const SPOTS:=[
    [],[4],[0,8],[0,4,8],[0,2,6,8],[0,2,4,6,8],[0,1,2,6,7,8]
]
var serif: SystemFont
var condensed: SystemFont

func _box(d,x:float,y:float,w:float,h:float,col:Color) -> void:
    d.draw_rect(Rect2(roundf(x),roundf(y),roundf(w),roundf(h)),col)

func _word(d,msg: String,x:float,y:float,sz:int,col:Color,w:float,align:=0,strong:=true) -> void:
    var wide: float=d.width(msg,sz,strong)
    if wide>w:
        sz=maxi(10,floori(sz*w/wide))
        wide=d.width(msg,sz,strong)
    var dx:=0. if align==0 else ((w-wide)*.5 if align==1 else w-wide)
    d.words(msg,Vector2(x+dx,y),sz,col,strong)

func _wrap(d,msg: String,span:float,px:int,strong:=false) -> Array[String]:
    var lines: Array[String]=[]
    for block in msg.split("\n"):
        var row:=""
        for word in block.split(" ",false):
            var next:=word if row=="" else row+" "+word
            if row!="" and d.width(next,px,strong)>span:
                lines.append(row)
                row=word
            else:
                row=next
        lines.append(row)
    return lines

func _logo(d,p:Vector2,s:float) -> void:
    d.draw_circle(p,s,IVORY,true,-1.,true)
    d.draw_circle(p+Vector2(-.1,-.11)*s,s*.52,PINE,true,-1.,true)
    d.draw_colored_polygon(PackedVector2Array([p+Vector2(-.56,-.27)*s,p+Vector2(.23,.17)*s,p+Vector2(-.69,.55)*s]),PINE)
    d.draw_colored_polygon(PackedVector2Array([p+Vector2(.26,-.27)*s,p+Vector2(.72,-.09)*s,p+Vector2(.26,.04)*s]),RED)
    d.draw_circle(p+Vector2(.12,-.29)*s,s*.092,IVORY,true,-1.,true)
    d.draw_line(p+Vector2(.12,.4)*s,p+Vector2(.32,.68)*s,PINE,1.8,true)
    d.draw_line(p+Vector2(.22,.68)*s,p+Vector2(.54,.68)*s,PINE,1.8,true)

func _panel(d,x:float,y:float,w:float,h:float) -> void:
    _box(d,x+4,y+6,w,h,SHADE)
    _box(d,x,y,w,h,DEEP)
    _box(d,x,y,w,3,GOLD)
    _box(d,x,y,66,3,RED)

func _brand(d,k,x:float,y:float,w:float,head:String) -> void:
    _logo(d,Vector2(x+15,y-4),14.)
    _word(d,"DURSTFINK",x+37,y+1,15,GOLD,95)
    _word(d,head.to_upper(),x+151,y,14,IVORY,w-322.)
    var value: int=k.stamps.size()%4
    if k.coupons()>0: value=4
    for i in 4:
        d.draw_circle(Vector2(x+w-159.+14.*i,y-4.),4.6,GOLD if i<value else MINT,i<value,-1. if i<value else 1.1,true)
    var total: String=k.game.euro(k.game.cash)
    _word(d,total,x+w-98,y,15,MINT,98.,2)

func _exit(k) -> String:
    return "B  Ende" if k.pad else "Esc  Ende"

func _footer(d,k,x:float,y:float,w:float,help:String) -> void:
    _word(d,help,x,y,13,GREY,w-93.)
    _word(d,_exit(k),x+w-90.,y,13,IVORY,90.,2)

func _menu(d,k,x:float,y:float,w:float,pitch:float,sz:int) -> void:
    var cols: int=k.columns
    var cell:=floorf((w+7.)/cols)
    for i in k.choices.size():
        var pos:=Vector2(x+i%cols*cell,y+floorf(float(i)/cols)*pitch)
        var picked: bool=i==k.cursor
        var accent:=GOLD if picked else MINT
        _box(d,pos.x,pos.y,cell-7,pitch-5,GOLD if picked else Color("18504a"))
        _box(d,pos.x+5,pos.y+4,22,pitch-13,PINE if picked else Color("0d3736"))
        _word(d,str(i+1),pos.x+5,pos.y+(pitch-5.)*.5+5,14,accent,22,1)
        _word(d,k.choices[i],pos.x+35,pos.y+(pitch-5.)*.5+5,sz,INK if picked else IVORY,cell-48.)

func _dialogue(d,k) -> void:
    var wide: bool=d.size.x>=1040
    var w:=minf(812. if wide else 734.,d.size.x-36.)
    var sz:=18 if wide else 16
    var rows:=ceili(float(k.choices.size())/k.columns)
    var pitch:=38. if wide else 34.
    var sub: String=k.line
    var head: String=k.title
    var shift: bool=k.mode=="shift"
    if shift:
        var data: Array=k.shift.line[k.shift.which]
        head="%s   /   %d von 6   •   %d richtig"%[data[0],k.shift.which+1,k.shift.points]
        sub="„%s“"%data[1]
    var body:=_wrap(d,sub,w-40.,sz)
    var details:=.0
    match k.mode:
        "shift": details=36.
        "stamps": details=124.
        "rank": details=60.
        "final","puzzle_win","puzzle_loss": details=57.
        "caps_end": details=40.
    var h:=85.+(sz+5.)*body.size()+rows*pitch+details
    var x:=floorf((d.size.x-w)*.5)
    var y:=roundf(d.size.y-maxf(16.,d.size.y*.04)-h+maxf(.0,1.-k.age*7.)*12.)
    _panel(d,x,y,w,h)
    _brand(d,k,x+20.,y+28.,w-40.,head)
    var top:=y+56.
    for row in body:
        _word(d,row,x+20,top,sz,IVORY,w-40.,0,false)
        top+=sz+5.
    if shift:
        var names:=PackedStringArray()
        for item in k.shift.tray: names.append(k.GOODS[item])
        var msg: String="Theke   ·   "+("  +  ".join(names) if not names.is_empty() else "noch leer")
        if k.shift.pause>.0:
            msg=k.shift.comment
            var list:=PackedStringArray()
            for item in k.shift.line[k.shift.which][2]: list.append(k.GOODS[item])
            msg+="     "+", ".join(list)
        _word(d,msg,x+20,top+3,15,MINT,w-125.)
        _word(d,("%.1f s"%k.shift.left).replace(".",","),x+w-120,top+3,15,GOLD,100.,2)
        _box(d,x+20,top+12,w-40,4,INK)
        _box(d,x+20,top+12,(w-40)*k.shift.left/k.shift.limit,4,CORAL if k.shift.left<3. else GOLD)
        top+=36.
    elif details>.0:
        _detail(d,k,Vector2(x+20.,top-3.),w-40.)
        top+=details
    _menu(d,k,x+20.,top-2.,w-40.,pitch,16 if wide else 15)
    var help:="Steuerkreuz wählen    A bestätigen" if k.pad else "Zahl direkt    •    Pfeile wählen    E bestätigen"
    if k.mode=="stamps": help="Alles Goldene hast du.   •   "+("A" if k.pad else "E")+"   Zurück"
    elif k.stamp_time>.0 and not shift:
        help+=("    +    Stempel: %s"%k.last_stamp if k.coupons()==0 else "    +    Freikaffee bei Pit!")
    _footer(d,k,x+20.,y+h-12.,w-40.,help)
    if k.note_time>.0: _notice(d,k,x,y-41.,w)

func _detail(d,k,p:Vector2,w:float) -> void:
    if k.mode=="stamps":
        for i in k.STAMPS.size():
            var field: String=k.STAMPS[i]
            var won: bool=k.stamps.has(field)
            var slot:=Vector2(p.x+i%4*w*.25,p.y+floorf(i*.25)*29.)
            var tint:=GOLD if won else GREY
            _box(d,slot.x,slot.y,w*.25-5.,25.,Color("3f4a32") if won else Color("123e39"))
            d.draw_circle(slot+Vector2(14.,12.),8.,tint,won,-1. if won else 1.,true)
            if won:
                d.draw_line(slot+Vector2(10.,12.),slot+Vector2(13.,15.),INK,2.,true)
                d.draw_line(slot+Vector2(13.,15.),slot+Vector2(18.,9.),INK,2.,true)
            _word(d,field,slot.x+31.,slot.y+17.,14,tint,w*.25-44.)
    elif k.mode=="rank":
        var names: Array=k.ranking()
        for i in names.size():
            var player: bool=names[i][0] in ["Du",k.alias_name]
            var slot:=p+Vector2(w*.2*i,0.)
            _box(d,slot.x,slot.y,w*.2-6,49.,GOLD if player else IVORY)
            _word(d,"%d   %s"%[i+1,names[i][0]],slot.x+4,slot.y+18,14,PINE,w*.2-14,1)
            _word(d,str(names[i][1]),slot.x+4,slot.y+41,21,INK if player else RED,w*.2-14,1)
    elif k.mode=="caps_end":
        for i in 6:
            var x:=p.x+(i%2)*w*.5+72.+floorf(i/2.)*52.
            if i<2: _word(d,"Du" if i==0 else "Horst",x-72,p.y+19,14,IVORY,63.)
            _cap(d,Vector2(x,p.y+13.),GOLD if i%2==0 else MINT)
            _word(d,"+"+str(k.caps.points(k.caps.pos[i])),x+16,p.y+18,14,IVORY,28.)
    else:
        for i in 2:
            var tiles: Array=k.table.me if i==0 else k.table.horst
            var start:=p+Vector2(i*w*.5,.0)
            _word(d,"Deine Hand" if i==0 else "Horsts Hand",start.x,start.y+13.,13,MINT,w*.5-10.)
            if tiles.is_empty(): _word(d,"Leer!",start.x,start.y+38.,15,GOLD,w*.5)
            for j in tiles.size():
                _domino(d,start+Vector2(j*47.,19.),21.,tiles[j])

func _notice(d,k,x:float,y:float,w:float) -> void:
    _box(d,x,y,w,34,IVORY)
    _box(d,x,y,5,34,RED)
    _word(d,k.note,x+15,y+22,15,INK,w-30.)

func _domino(d,p:Vector2,s:float,tile:Vector2i,lit:=true,accent:=false) -> void:
    var color:=TILE if lit else Color("87a196")
    if accent: color=GOLD
    var ink:=INK if lit else Color("395551")
    _box(d,p.x,p.y+3,s*2,s,SHADE)
    _box(d,p.x,p.y+1,s*2,s+1,Color("d29c50") if accent else Color("a99d87"))
    _box(d,p.x,p.y,2*s,s,color)
    _box(d,p.x+s-1.,p.y+2,1,s-4,Color("756c57"))
    for j in 2:
        for index: int in SPOTS[tile[j]]:
            var dx:=s*(j+.21+.29*(index%3))
            var dy:=s*(.21+.29*floorf(index/3.))
            d.draw_circle(p+Vector2(dx,dy),maxf(1.,s*.094),ink,true,-1.,true)

func _game(d,k) -> void:
    var t=k.table
    var w:=minf(d.size.x-32.,874.)
    var x:=floorf((d.size.x-w)*.5)
    var h:=238. if d.size.y>560. else 222.
    var y: float=d.size.y-h-maxf(14.,d.size.y*.032)
    var mid:=x+w*.5
    _panel(d,x,y,w,h)
    var head: String="Letzter Stein    /    Du %d    Horst %d"%[k.wins,k.rounds-k.wins-k.draws]
    if t.puzzle>=0: head="Rätsel %d    /    "%(t.puzzle+1)+t.NAMES[t.puzzle]
    _word(d,head.to_upper(),x+19,y+26,15,GOLD,w*.47)
    _word(d,"Horst   × %d"%t.horst.size(),mid,y+26,14,IVORY,105.)
    for j in t.horst.size():
        if t.puzzle>=0:
            _domino(d,Vector2(x+w-16.-(t.horst.size()-j)*51.,y+8.),23.,t.horst[j])
        else:
            _box(d,x+w-15.-(t.horst.size()-j)*30.,y+13.,25.,14.,MINT)
            _box(d,x+w-13.-(t.horst.size()-j)*30.,y+15.,21.,10.,PINE)
    var tile:=minf(24.,floorf(((w-134.)/t.line.size()-3.)*.5))
    var span: float=t.line.size()*(tile*2.+3.)-3.
    var first: float=mid-span*.5
    var top:=y+48.
    _box(d,x+18,top-8,w-36,tile+18,Color("0a4941"))
    var ends: Vector2i=t.ends()
    var legal: Array=t.options(t.me,ends)
    var can: bool=t.turn and not legal.is_empty()
    for i in t.line.size():
        var last: bool=t.last_side>=0 and i==(0 if t.last_side==0 else t.line.size()-1)
        var bounce:=maxf(.0,1.-t.age*5.) if last else .0
        var pos:=Vector2(first+i*(tile*2.+3.),top+bounce*(30. if t.last_from_me else -30.))
        _domino(d,pos,tile,t.line[i],true,last and t.age<.61)
    for i in 2:
        var hot: bool=can and i==t.side
        var at:=Vector2(first-26 if i==0 else first+span+26,top+tile*.5)
        d.draw_circle(at,16. if hot else 13.,GOLD if hot else MINT,true,-1.,true)
        _word(d,str(ends[i]),at.x-14,at.y+6,18,INK,28.,1)
    var action: String="Horst ist dran …"
    if can:
        var next: Vector2i=t.exposed(t.me[t.selected],ends,t.side)
        action=("Links" if t.side==0 else "Rechts")+" an %d    →    %d und %d offen"%[ends[t.side],next.x,next.y]
    elif t.turn: action="Nichts passt.   "+("A" if k.pad else "E")+"   Klopfen"
    var message: String=k.note if k.note_time>.0 else t.chatter
    _word(d,message,x+20,y+103,15,IVORY,w*.58)
    _word(d,action,x+w*.61,y+103,15,GOLD,w*.39-20.,2)
    var size:=minf(43.,floorf(((w-68.)/7.-14.)*.5))
    var stride:=2.*size+14.
    for i in t.me.size():
        var lit: bool=can and (Vector2i(i,0) in legal or Vector2i(i,1) in legal)
        var picked: bool=lit and t.selected==i
        var pos:=Vector2(mid+(i-t.me.size()*.5)*stride+7.,y+h-107.-(6. if picked else 0.))
        _domino(d,pos,size,t.me[i],lit,picked)
        _word(d,str(i+1),pos.x,pos.y+size+20,14,GOLD if picked else GREY,2.*size,1)
    var help:="Steuerkreuz   Stein & Ende    •    A legen / passen" if k.pad else "1–7 direkt   •   Pfeile wählen Stein & Ende   •   E legen / passen"
    _footer(d,k,x+19.,y+h-13.,w-38.,help+"    •    Bleibt liegen")

func _caps(d,k) -> void:
    var c=k.caps
    var w:=minf(822.,d.size.x-30.)
    var x: float=floorf((d.size.x-w)*.5)
    var y: float=d.size.y-306.
    _panel(d,x,y,w,291.)
    _word(d,"FENSTERBANK     /     KRONKORKEN",x+20,y+27,15,GOLD,w*.48)
    _word(d,"Du  %d      •      Horst  %d      /      %d von 6 gespielt"%[c.result[0],c.result[1],c.pos.size()],x+w*.45,y+27,15,IVORY,w*.55-20.,2)
    var at:=Vector2(x+.5*(w-c.LANE.x),y+43.)
    var target: Vector2=at+c.GOAL
    _box(d,at.x-4,at.y-4,c.LANE.x+8,c.LANE.y+8,Color("8b5630"))
    _box(d,at.x,at.y,c.LANE.x,c.LANE.y,Color("c28952"))
    for i in 9:
        _box(d,at.x,at.y+14.+17.*i,c.LANE.x,1,Color("a062335e"))
    for radius in [68.,42.,19.]:
        d.draw_circle(target,radius,IVORY if radius==68. else (RED if radius==42. else PINE),true,-1.,true)
    _word(d,"3",target.x-13,target.y+6,17,IVORY,26.,1)
    _word(d,"2",target.x-13,target.y-25,14,IVORY,26.,1)
    _word(d,"1",target.x-13,target.y-49,14,INK,26.,1)
    var origin: Vector2=at+c.START
    if c.mode in [c.AIM,c.POWER]:
        var aim:=Vector2.RIGHT.rotated(c.angle)
        # Show where the first cushion sends a bank shot. Leave the actual
        # stopping distance to the player and the power meter.
        var dot:=origin+aim*17.
        for j in 24:
            dot+=aim*17.
            if dot.y<at.y+c.R or dot.y>at.y+c.LANE.y-c.R:
                dot.y=clampf(dot.y,at.y+c.R,at.y+c.LANE.y-c.R)
                aim.y*=-.71
            d.draw_circle(dot,2.4,IVORY,true,-1.,true)
        _cap(d,origin,GOLD)
    for i in c.pos.size():
        _cap(d,at+c.pos[i],GOLD if i%2==0 else MINT)
    if c.mode==c.POWER or c.mark>=.0:
        var left:=origin.x+52.
        var length:=301.
        _box(d,left,at.y+141,length,16,INK)
        var value: float=c.strength if c.mode==c.POWER else c.mark
        _box(d,left+2.,at.y+143,(length-4)*value,12,GOLD)
        if c.mark>=.0: _box(d,left+c.mark*length-1,at.y+137,2,24,IVORY)
    _word(d,c.words,x+20,y+247,16,IVORY,w-40.)
    var press: String="A" if k.pad else "E"
    var help: String="Pfeile zielen    •    "+press+" Kraft starten    •    "+press+" schnippen"
    if c.mode==c.POWER: help=press+"   Jetzt schnippen!   •   Weißer Strich = letzter Versuch"
    _footer(d,k,x+20,y+276,w-40.,help)

func _cap(d,p:Vector2,color:Color) -> void:
    d.draw_circle(p+Vector2(.0,3.),12.,SHADE,true,-1.,true)
    d.draw_circle(p,12.,color,true,-1.,true)
    d.draw_arc(p,9.,.0,TAU,24,PINE,1.4,true)
    d.draw_circle(p,4.,PINE,true,-1.,true)

func draw(d,k) -> void:
    match k.mode:
        "game": _game(d,k)
        "caps": _caps(d,k)
        "view","watch","watched": _watch(d,k)
        "read","archive": _paper(d,k)
        _: _dialogue(d,k)

func _watch(d,k) -> void:
    var pane=k.pane
    var marker: Vector3=pane.aim()
    if pane.crossing.is_finite(): marker=pane.crossing+Vector3.UP*1.52
    var pos: Vector2=d.size*Vector2(.5,.46)
    if k.game.kaiser.people:
        var camera=k.game.camera
        if not camera.is_position_behind(marker): pos=camera.unproject_position(marker)
    var x:=clampf(pos.x,75.,d.size.x-75.)
    var top:=clampf(pos.y-68.,40.,d.size.y*.51)
    var tint:=GOLD if pane.result==0 else (MINT if pane.result==pane.guess else CORAL)
    for i in 12:
        _box(d,x-1.,top+12.+i*9.,3.,5.,SHADE)
        _box(d,x-1.,top+11.+i*9.,2.,5.,tint)
    var mark:="ZIELLINIE" if pane.result==0 else ("←    LINKS" if pane.result<0 else "RECHTS    →")
    _box(d,x-59,top-19,118,25,PINE)
    _word(d,mark,x-56,top-1,14,tint,112,1)
    if k.mode!="watch":
        _dialogue(d,k)
        return
    var w:=minf(d.size.x-40.,598.)
    var left: float=floorf((d.size.x-w)*.5)
    var y: float=d.size.y-93.
    _panel(d,left,y,w,74.)
    var direction: String="LINKS" if pane.guess<0 else "RECHTS"
    _word(d,"Dein Tipp   /   "+direction,left+16,y+29,17,GOLD,w*.52)
    _word(d,"Serie %d    •    %d s"%[pane.streak,ceili(pane.left)],left+w*.56,y+29,16,IVORY,w*.44-16.,2)
    _box(d,left,y+40,w*pane.left/18.,2.,MINT)
    _footer(d,k,left+16,y+63,w-32.,("A" if k.pad else "E")+"   Tipp zurücknehmen   •   Leere Passage zählt nicht")

func _type(d,font: Font,msg: String,x:float,y:float,w:float,sz:int,col:Color) -> void:
    var wide:=font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
    if wide>w: sz=maxi(10,floori(sz*w/wide))
    d.draw_string(font,Vector2(x,y).round(),msg,HORIZONTAL_ALIGNMENT_CENTER,w,sz,col)

func _paper(d,k) -> void:
    if not serif:
        serif=SystemFont.new()
        serif.font_names=PackedStringArray(["Times New Roman","Georgia","DejaVu Serif"])
        serif.font_weight=800
        condensed=SystemFont.new()
        condensed.font_names=PackedStringArray(["DIN Condensed","Arial Black","DejaVu Sans"])
        condensed.font_weight=900
    var issue: Dictionary=k.sheet
    var page: Dictionary=issue.pages[k.page]
    var h:=minf(694.,d.size.y-32.)
    var w:=minf(h*.895,d.size.x*.565)
    var col:=minf(d.size.x-w-56.,318.)
    var left: float=floorf((d.size.x-col-w-20.)*.5)
    var x:=left+col+20.
    var y: float=floorf((d.size.y-h)*.5)
    var m:=floorf(w*.038)
    var span:=w-2.*m
    _box(d,x+7,y+6,w,h,SHADE)
    _box(d,x,y,w,h,BONE)
    _box(d,x+m,y+m*.66,span,h*.122,RED)
    _type(d,serif,"Taunus-Echo",x+m,y+m*.66+h*.10,span,int(h*.113),IVORY)
    var base:=y+m*.66+h*.122
    _word(d,"FRANKFURT AM MAIN    /    "+issue.part+"AUSGABE",x+m,base+19,13,INK,span*.64)
    _word(d,"Nr. %02d   •   %s   •   2 €"%[issue.nr,issue.clock],x+m+span*.64,base+19,13,INK,span*.36,2)
    _box(d,x+m,base+25,span,2,INK)
    _word(d,page.tag,x+m,base+44,14,RED,span*.77)
    _word(d,issue.sky,x+m+.77*span,base+44,13,INK,.23*span,2)
    var head: String=page.head
    var split:=PackedStringArray()
    if head.length()>15:
        var cut:=-1
        for i in head.length():
            if head[i]==" " and absf(i-.46*head.length())<absf(cut-.46*head.length()): cut=i
        if cut>0: split=PackedStringArray([head.left(cut),head.substr(cut+1)])
    var upper:=base+51.
    var lower:=y+h*.437
    if split.is_empty():
        _type(d,condensed,head,x+m,upper+(lower-upper)*.84,span,int((lower-upper)*1.01),INK)
    else:
        _type(d,condensed,split[0],x+m,upper+(lower-upper)*.46,span,int((lower-upper)*.504),INK)
        _type(d,condensed,split[1],x+m,upper+(lower-upper)*.95,span,int((lower-upper)*.504),RED)
    var sy:=y+h*.693
    _photo(d,page.art,Vector2(x+m,lower+5.),span,sy-lower-10.)
    var size:=clampi(floori(w/27.),15,20)
    var lines:=_wrap(d,page.text,span,size)
    while lines.size()*(size+4.)>h*.218 and size>13:
        size-=1
        lines=_wrap(d,page.text,span,size)
    for i in lines.size():
        _word(d,lines[i],x+m,sy+size+i*(size+4.),size,INK,span,0,false)
    var last_line:=sy+lines.size()*(size+4.)
    var extra:=y+h-40.-last_line
    if extra>=38.:
        var ad: Array=k.Echo.ADS[(issue.nr+k.page-1)%k.Echo.ADS.size()]
        var baseline:=last_line+extra*.55+4.
        _box(d,x+m,last_line+extra*.15,span,1,INK)
        _word(d,ad[0],x+m,baseline,13,RED,span*.19)
        _word(d,ad[1],x+m+.21*span,baseline,14,INK,span*.79,0,false)
    _box(d,x+m,y+h-40,span,26,INK)
    var teaser: String="AUCH IM HEFT   /   "+str(issue.pages[(k.page+1)%issue.pages.size()].head)
    _word(d,teaser,x+m+8,y+h-22,14,IVORY,span-16,1)
    var prompt:=_wrap(d,k.line,col-32,15)
    var v:=minf(41.,h*.078)
    var height: float=137.+v*k.choices.size()+prompt.size()*19.
    var top:=y+(h-height)*.5
    _panel(d,left,top,col,height)
    _logo(d,Vector2(left+30,top+29),14.)
    _word(d,"PRESSE",left+52,top+34,16,GOLD,col-181.)
    _word(d,k.game.euro(k.game.cash),left+col-129,top+34,14,MINT,114.,2)
    _word(d,k.title,left+16,top+67,20,IVORY,col-32.)
    for j in prompt.size():
        _word(d,prompt[j],left+16,top+91+j*19,15,IVORY,col-32.,0,false)
    _menu(d,k,left+16,top+88+prompt.size()*19,col-32,v,15)
    _footer(d,k,left+16,top+height-16,col-32,"Steuerkreuz   A" if k.pad else "Zahl   /   Pfeile & E")
    if k.note_time>.0:
        var notice_y:=minf(d.size.y-38.,top+height+6.)
        _notice(d,k,left,notice_y,col)

func _photo(d,art:String,p:Vector2,w:float,h:float) -> void:
    var sky:=Color("d9a95b")
    var dark:=Color("123837")
    var mid:=Color("49756d")
    _box(d,p.x,p.y,w,h,sky)
    d.draw_circle(p+Vector2(w*.72,h*.42),h*.36,RED,true,-1.,true)
    var blocks:=[3,5,4,8,7,3,5,4,6,9,3,10,8,6,4,5,3,4,3,6,9,7,5,3]
    for i in blocks.size():
        var x:=p.x+w*i/blocks.size()
        var y: float=p.y+h*(.91-.075*blocks[i])
        _box(d,x,y,w/blocks.size()+1,p.y+h-y,mid)
        if i in [3,11,20]: _box(d,x+4,y-h*.13,2,h*.14,mid)
        for j in range(1,blocks[i]):
            _box(d,x+4,y+j*h*.071,w/blocks.size()*.46,2,BONE)
    _box(d,p.x,p.y+h*.78,w,h*.22,dark)
    var c:=p+Vector2(w*.5,h*.5)
    match art:
        "domino":
            _domino(d,c-Vector2(h*1.11,h*.24),h*.51,Vector2i(6,1))
            _domino(d,c+Vector2(h*.075,-h*.24),h*.51,Vector2i(1,5),true,true)
        "vinyl","dart":
            d.draw_circle(c,h*.465,INK,true,-1.,true)
            for i in 7:
                d.draw_arc(c,h*(.22+i*.035),.0,TAU,90,BONE if art=="dart" and i%2 else mid,3. if art=="dart" else 1.,true)
            d.draw_circle(c,h*.18,RED,true,-1.,true)
            d.draw_circle(c,h*.05,BONE,true,-1.,true)
        "cup":
            d.draw_arc(c+Vector2(h*.33,3.),h*.185,.0,TAU,32,BONE,9.,true)
            _box(d,c.x-h*.35,c.y-h*.18,h*.7,h*.52,BONE)
            _box(d,c.x-h*.48,c.y+h*.36,h*.96,5.,BONE)
            _logo(d,c+Vector2(.0,h*.085),h*.218)
            for i in 3:
                var a:=c+Vector2((i-1)*h*.15,-h*.26)
                d.draw_line(a,a-Vector2(h*.045,h*.14),IVORY,3.4,true)
        "sky":
            _box(d,p.x,p.y+h*.78,w,h*.22,mid)
            for i in 16:
                _box(d,p.x+w*.062*i,p.y+h*(.825+.035*(i%4)),w*.05,2.,BONE)
            _box(d,p.x,p.y+h*.69,w,6,dark)
            for i in 4:
                _box(d,p.x+w*(.12+i*.25),p.y+h*.7,6,h*.2,dark)
        _:
            var x:=p.x+w*.105
            _box(d,x,p.y+h*.37,w*.79,h*.47,BONE)
            _box(d,x,p.y+h*.68,w*.79,h*.16,Color("006c68"))
            for i in 12:
                _box(d,x+w*(.011+.065*i),p.y+h*.417,w*.055,h*.22,dark)
                if i%4==1: _box(d,x+w*(.011+.065*i),p.y+h*.63,w*.055,h*.19,dark)
            _box(d,x+w*.68,p.y+h*.39,w*.098,h*.27,INK)
            _word(d,"16",x+w*.68,p.y+h*.59,int(h*.19),GOLD,w*.098,1)
            d.draw_line(p+Vector2(0,h*.11),p+Vector2(w,h*.11),INK,2.,true)
            d.draw_line(c-Vector2(.0,h*.12),c-Vector2(.09*w,h*.39),INK,3.,true)
    # A two-colour screen, as on a coarse offset print.
    for i in int(h/4.):
        _box(d,p.x,p.y+4.*i,w,1.,Color("3b180d25"))
