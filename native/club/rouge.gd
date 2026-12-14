extends CanvasLayer
## Local archive reel. The world, music and HUD continue in the same viewport.
const CAST:=["Samira","Jade","Roxy"]
var clip:=VideoStreamPlayer.new()
var matte:=ColorRect.new()
var index:=-1
var active: bool:
    get: return index>=0

func _ready() -> void:
    layer=6
    hide()
    add_child(matte)
    matte.color=Color("090408")
    matte.mouse_filter=Control.MOUSE_FILTER_IGNORE
    matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    matte.add_child(clip)
    clip.expand=true
    clip.mouse_filter=Control.MOUSE_FILTER_IGNORE
    clip.finished.connect(next)
    matte.resized.connect(_fit)
    _fit()

func _fit() -> void:
    var area:=matte.size
    var native:=Vector2(1600.,904.)
    clip.size=(native*minf(area.x/native.x,area.y/native.y)).round()
    clip.position=((area-clip.size)*.5).round()

func next() -> void:
    if index+1>=CAST.size():
        close()
        return
    index+=1
    var movie:=VideoStreamTheora.new()
    movie.file="res://content/club/rouge_"+CAST[index].to_lower()+".ogv"
    if not FileAccess.file_exists(movie.file):
        close()
        return
    clip.stream=movie
    clip.paused=false
    clip.play()
    if not clip.is_playing():
        close()
        return
    show()

func close() -> void:
    index=-1
    clip.stop()
    clip.stream=null
    hide()

func draw(d) -> void:
    var name_: String=CAST[index]+"    /    Cabaret Rouge"
    var right:="F   Weiter      E   Zur Logenkarte" if index<2 else "E   Zur Logenkarte"
    var y: float=d.size.y-22.
    d.draw_rect(Rect2(0.,y-28.,d.size.x,52.),Color("110810ea"))
    d.words(name_,Vector2(25.,y),17,Color("ffcc98"),true)
    d.words(right,Vector2(d.size.x-d.width(right,15,true)-25.,y),15,Color("fff0e9"),true)
