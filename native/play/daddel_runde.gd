extends RefCounted
## One play, reset independently of credits and of the rest of the city.
const Ink=preload("res://play/daddel_bild.gd")
const DARK:=Ink.INK
const NIGHT:=Ink.NIGHT
const WHITE:=Ink.PAPER
const RED:=Ink.PINK
const YELLOW:=Ink.GOLD
const BLUE:=Ink.ICE
const PURPLE:=Ink.LILAC
const GREY:=Ink.DIM
signal note(id: String,pitch: float)
var rng:=RandomNumberGenerator.new()
var time:=.0
var score:=0
var over:=false
var playing:=false
var report:=""
var stars:=0
var burst:=.0
var banner:=""
var color:=WHITE
var sparks: Array[Vector4]=[]
var spark_color:=YELLOW
var flash:=.0

func start() -> void:
    playing=true
    time=.0

func key(_k: Key) -> void:
    pass

func step(dt: float,_move: Vector2) -> void:
    time+=dt
    burst=maxf(.0,burst-dt)
    flash=maxf(.0,flash-dt)
    for i in range(sparks.size()-1,-1,-1):
        var v:=sparks[i]
        v.x+=v.z*dt
        v.y+=v.w*dt
        v.w+=dt*670.
        sparks[i]=v
        if v.y>734. or flash<=.0:
            sparks.remove_at(i)

func finish(summary: String,grade: int) -> void:
    over=true
    report=summary
    stars=grade

func pop(message: String,c: Color,sound: String,pitch:=1.) -> void:
    banner=message
    color=c
    burst=.94
    note.emit(sound,pitch)

func spray(p: Vector2,c: Color,n:=16) -> void:
    flash=.64
    spark_color=c
    sparks.clear()
    for i in n:
        var v:=Vector2.from_angle(float(i)*TAU/n)*(160.+float((i*73)%211))
        sparks.append(Vector4(p.x,p.y,v.x,v.y-90.))

func particles(b: Ink) -> void:
    for v in sparks:
        b.line(v.x,v.y,v.x-v.z*.026,v.y-v.w*.026,Color(spark_color,minf(1.,flash*4.)),3.6)

func paint(_b: Ink) -> void:
    pass
