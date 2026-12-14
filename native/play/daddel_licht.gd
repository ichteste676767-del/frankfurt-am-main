extends "res://play/daddel_runde.gd"
## Lichtstau. Grow a connected grid from a power terminal. Rotations keep
## its degree sequence. Accept any fully powered layout, even an alternative
## to the generated tree. The assistance key resets only one misaligned tile.
const DIRECTIONS:=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const COLORS:=[BLUE,RED,YELLOW]
const NAMES:=["Hauptwache","Konstablerwache","Bockenheimer Warte"]
var level:=0
var cols:=4
var rows:=3
var cell:=0
var changed:=0
var lit:=0
var tips:=0
var delay:=.0
var layout: Array[int]=[]
var solved: Array[int]=[]
var powered: Array[bool]=[]
var pulse: Array[float]=[]
var turns:=0
var par:=0
var station:=0
var spin:=.0
var spin_dir:=1
var highlight:=.0

func _init(seed_value:=610) -> void:
    rng.seed=seed_value
    _layout()

func _turn(bits: int) -> int:
    return ((bits<<1)&15)|(bits>>3)

func _adj(i: int,k: int) -> int:
    var step_: Vector2i=DIRECTIONS[k]
    var x:=i%cols+step_.x
    var y:=i/cols+step_.y
    return -1 if x<0 or y<0 or x>=cols or y>=rows else x+y*cols

func _layout() -> void:
    cols=4+level
    rows=3+mini(1,level)
    var n:=cols*rows
    station=cols*(rows/2)
    cell=station
    layout.resize(n)
    layout.fill(0)
    pulse.resize(n)
    pulse.fill(.0)
    powered.resize(n)
    var connected: Array[int]=[station]
    while connected.size()<n:
        var i:=connected[rng.randi_range(0,connected.size()-1)]
        var dir:=rng.randi_range(0,3)
        var j:=_adj(i,dir)
        if j<0 or connected.has(j): continue
        layout[i]|=1<<dir
        layout[j]|=1<<((dir+2)%4)
        connected.append(j)
    solved.assign(layout)
    turns=0
    par=0
    for i in n:
        var rotate:=rng.randi_range(0,3) if level>0 else int(rng.randf()<.45)
        for k in rotate: layout[i]=_turn(layout[i])
        if layout[i]!=solved[i]: par+=1 if rotate!=2 else 2
    if par==0:
        var tip:=connected.back() as int
        layout[tip]=_turn(layout[tip])
        par=1
    _light()

func _light() -> void:
    powered.fill(false)
    powered[station]=true
    var queue: Array[int]=[station]
    var at:=0
    while at<queue.size():
        var i:=queue[at]
        at+=1
        for k in 4:
            if layout[i]&(1<<k)==0: continue
            var j:=_adj(i,k)
            if j<0 or powered[j]: continue
            if layout[j]&(1<<((k+2)%4)):
                powered[j]=true
                pulse[j]=maxf(pulse[j],.48)
                queue.append(j)
    lit=queue.size()

func key(k: Key) -> void:
    if delay>.0: return
    match k:
        KEY_A,KEY_LEFT: cell=cell-cell%cols+posmod(cell%cols-1,cols)
        KEY_D,KEY_RIGHT: cell=cell-cell%cols+(cell+1)%cols
        KEY_W,KEY_UP: cell=posmod(cell-cols,layout.size())
        KEY_S,KEY_DOWN: cell=(cell+cols)%layout.size()
        KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_Q,KEY_H,KEY_F:
            var prior:=lit
            if k in [KEY_H,KEY_F]:
                # Prefer a loose connection on the powered frontier.
                for i in layout.size():
                    if layout[i]!=solved[i]:
                        cell=i
                        if powered[i]: break
                layout[cell]=solved[cell]
                tips+=1
                turns+=4
                highlight=.76
                spin=.0
            else:
                spin=.13
                spin_dir=-1 if k==KEY_Q else 1
                for i in (3 if spin_dir<0 else 1): layout[cell]=_turn(layout[cell])
                turns+=1
            changed=cell
            _light()
            if lit==layout.size():
                var bonus:=maxi(2500,10000+level*5000-maxi(0,turns-par)*160)
                score+=bonus
                pop("Netz steht!   +%s"%Ink.number(bonus),BLUE,"go",1.+level*.15)
                delay=1.1
            else: note.emit("pop" if lit>prior else "click",.8+float(lit)/layout.size())
            return
        _: return
    note.emit("click",1.3)

func step(dt: float,move: Vector2) -> void:
    super.step(dt,move)
    spin=maxf(.0,spin-dt)
    highlight=maxf(.0,highlight-dt)
    for i in pulse.size(): pulse[i]=maxf(.0,pulse[i]-dt)
    if delay<=.0: return
    delay=maxf(.0,delay-dt)
    if delay<=.0:
        if level==2:
            finish("Alle drei Netze   •   "+("1 Hilfe" if tips==1 else "%d Hilfen"%tips),3 if tips==0 and score>=39000 else (2 if tips<=3 else 1))
        else:
            level+=1
            _layout()

func paint(b: Ink) -> void:
    b.box(0,0,960,720,Color("170f29"))
    var c: Color=COLORS[level]
    for j in 24:
        b.line(0,118+j*22,960,118+j*22,Color(c,.058))
    var size:=minf(795./cols,506./rows)
    var origin:=Vector2(480.-size*cols*.5,363.-size*rows*.5)
    for i in layout.size():
        var x:=origin.x+size*(i%cols+.5)
        var y:=origin.y+size*(i/cols+.5)
        var r:=size*.5
        var on:=powered[i]
        var cursor:=i==cell and playing
        var wire:=c if on else Color("af91cc")
        var bg:=Color("32204c") if not on else DARK.lerp(c,.13+.14*pulse[i])
        b.box(x-r+4,y-r+4,size-8,size-8,bg)
        var edge:=wire if cursor else Color(wire,.19)
        b.d.draw_rect(Rect2(x-r+5,y-r+5,size-10,size-10),WHITE if cursor else edge,false,5. if cursor else 2.)
        var angle:=(-spin_dir*PI*.5*pow(spin/.13,2.)) if i==changed else .0
        b.shift(x,y,1.,angle)
        for k in 4:
            if layout[i]&(1<<k)==0: continue
            var p:=Vector2(DIRECTIONS[k])*r
            var j:=_adj(i,k)
            var joined:=j>=0 and layout[j]&(1<<((k+2)%4))!=0
            var end:=p if joined else p*.78
            b.line(0,0,end.x,end.y,Color(wire,.28),21.)
            b.line(0,0,end.x,end.y,wire,10.)
            if on:
                var light:=end*fposmod(time*1.4,1.)
                b.dot(light.x,light.y,3,WHITE)
            if not joined: b.dot(end.x,end.y,6,RED if level!=1 else YELLOW)
        b.dot(0,0,17,wire)
        b.dot(0,0,10,DARK)
        b.dot(0,0,6,WHITE if on else wire)
        if i==station:
            b.dot(0,0,25,c)
            b.poly([Vector2(2,-19),Vector2(-12,3),Vector2(-1,3),Vector2(-5,18),Vector2(13,-3),Vector2(4,-3),Vector2(9,-19)],DARK)
        if cursor:
            b.ring(0,0,32.+sin(time*6.)*3.,YELLOW if highlight>.0 else WHITE,3.)
        b.shift()
    b.box(0,0,960,90,DARK)
    b.text("0%d / 03"%(level+1),32,56,29,c,180,1,b.mono)
    b.text(NAMES[level].to_upper(),480,57,38,WHITE,444,0,b.display)
    b.text("%06d"%score,928,56,29,YELLOW,194,-1,b.mono)
    b.box(0,81,960.*lit/layout.size(),6,c)
    b.box(0,635,960,85,DARK)
    b.text("%d / %d AN"%[lit,layout.size()],32,687,27,c,200,1,b.mono)
    b.text(banner if delay>.0 else "Alle Leitungen verbinden",480,687,27,WHITE,431)
    b.text("1 ZUG" if turns==1 else "%d ZÜGE"%turns,927,687,27,YELLOW,194,-1,b.mono)
