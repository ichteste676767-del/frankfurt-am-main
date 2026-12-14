extends MeshInstance3D
## Physical case in metres. The origin lies midway between the glass
## and the back. +Z is the screen normal, +X the reader's right.
const Finish=preload("res://telefon/griff_glas.gdshader")
const GLASS:=.005
const HALF_WIDTH:=.039
const HALF_HEIGHT:=.078
var finish:=ShaderMaterial.new()
var _brush:=SurfaceTool.new()
var _display:SubViewport
var _panel:PanelArt
var _age:=.0
var _page:=-1
var _selected:=-1
var _offset:=-1
var _timer:=false
var _lit:OmniLight3D

# Paint a private copy. Sharing the live rect list would move the mouse
# hotspots to the 3D display. The outer HUD keeps its own viewport and DPI.
class PanelArt extends Control:
    var art
    var hud
    func width(t:String,px:int,strong:=false) -> float:
        return hud.width(t,px,strong)
    func words(t:String,p:Vector2,px:int,ink:Color,strong:=false) -> void:
        draw_string(hud.bold if strong else hud.font,p.round(),t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
    func _time_string() -> String:
        return hud._time_string()
    func _draw() -> void:
        if not art.device.active: return
        art.paint(self)
        position=-art.corner

func setup(handy) -> void:
    name="Mainfunk 069"
    # Same visibility as the skinned hands, including the first-person mask.
    layers=handy.game.player.BODY_LAYER
    finish.shader=Finish
    _brush.begin(Mesh.PRIMITIVE_TRIANGLES)
    _brush.set_material(finish)
    _slab(Vector3.ZERO,Vector2(.078,.156),.0094,.0108,.00145,"bba89c",.27,.84)
    _slab(Vector3(0.,0.,-.00453),Vector2(.0744,.1524),.00094,.0091,.00038,"2c3b4e",.36,.42)
    _slab(Vector3(0.,0.,.00456),Vector2(.0752,.1532),.00084,.0097,.00029,"12151f",.19,.25)
    _slab(Vector3(0.,0.,GLASS),Vector2(.0735,.1500),.00011,.0082,.0,"090b12",.22,-1.)
    # Anodised volume rocker and the shorter power key.
    for p:Vector3 in [Vector3(-.0391,.031,.0),Vector3(-.0391,.011,.0),Vector3(.0391,.015,.0)]:
        _slab(p,Vector2(.0016,.024 if p.x>.0 else .015),.0035,.00079,.00031,"867872",.225,.82)
    # Raised camera island, polished bezels, recessed optics, flash.
    _slab(Vector3(.0217,.0537,-.0056),Vector2(.026,.039),.0025,.007,.0008,"17202d",.28,.6)
    for y in [.062,.0455]:
        _slab(Vector3(.024,y,-.007),Vector2(.015,.015),.00235,.00749,.00055,"867b78",.2,.88)
        _slab(Vector3(.024,y,-.0082),Vector2(.0134,.0134),.00056,.00669,.0002,"080d1a",.135,.24)
        _slab(Vector3(.024,y,-.0085),Vector2(.006,.006),.00025,.00299,.00009,"29475c",.14,.65)
    _slab(Vector3(.013,.054,-.00683),Vector2(.005,.005),.00055,.00249,.00018,"ebdbc4",.38,.22)
    _slab(Vector3(.0,.0761,.00497),Vector2(.014,.0008),.00023,.00039,.00007,"111621",.57,.14)
    mesh=_brush.commit()
    _brush=null
    if DisplayServer.get_name()=="headless": return
    _display=SubViewport.new()
    _display.size=Vector2i(310,590)
    _display.disable_3d=true
    _display.gui_disable_input=true
    _display.render_target_update_mode=SubViewport.UPDATE_DISABLED
    add_child(_display)
    _panel=PanelArt.new()
    _panel.size=Vector2(900.,650.)
    _panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _panel.hud=handy.game.hud
    _panel.art=handy.panel.get_script().new()
    _panel.art.device=handy
    _display.add_child(_panel)
    finish.set_shader_parameter("artwork",_display.get_texture())
    _lit=OmniLight3D.new()
    _lit.light_color=Color("acd7ff")
    _lit.light_cull_mask=handy.game.player.BODY_LAYER|handy.game.player.PLAYER_LAYER
    _lit.omni_range=.64
    _lit.omni_attenuation=1.28
    _lit.position=Vector3(.0,.021,.054)
    _lit.light_specular=.0
    add_child(_lit)

func illuminate(handy,dt:float,reveal:float,wake:float) -> void:
    if not _display: return
    finish.set_shader_parameter("open",reveal)
    finish.set_shader_parameter("wake",wake*1.65)
    _lit.light_energy=.026*wake
    # Redraw on interaction and sample the slower background updates.
    _age-=dt
    if not handy.active:
        _age=.0
        return
    if _age<=.0 or handy.page!=_page or handy.selected!=_selected or handy.offset!=_offset or _timer!=(handy.timer>.0):
        _page=handy.page
        _selected=handy.selected
        _offset=handy.offset
        _timer=handy.timer>.0
        _age=.25
        _panel.queue_redraw()
        _display.render_target_update_mode=SubViewport.UPDATE_ONCE

func _vertex(p:Vector3,n:Vector3) -> void:
    _brush.set_normal(n)
    _brush.set_uv(Vector2(.5+p.x/.078,.5-p.y/.156))
    _brush.add_vertex(p)

func _slab(center:Vector3,span:Vector2,depth:float,radius:float,bevel:float,ink:String,rough:float,metal:float) -> void:
    _brush.set_color(Color(ink).srgb_to_linear())
    _brush.set_uv2(Vector2(rough,metal))
    var rim:=Vector3(.5*span.x-radius,.5*span.y-radius,.0)
    var z:=.5*depth
    const N:=6
    var points:=PackedVector3Array()
    var normals:=PackedVector3Array()
    for i in 4:
        var quadrant:=Vector3(1. if i==0 or i==3 else -1.,1. if i<2 else -1.,.0)
        for k in N:
            var a:=(i+float(k)/(N-1))*PI*.5
            var normal:=Vector3(cos(a),sin(a),.0)
            normals.append(normal)
            points.append(center+quadrant*rim+normal*radius)
    for i in points.size():
        var j:=(i+1)%points.size()
        var a:=points[i]
        var b:=points[j]
        var na:=normals[i]
        var nb:=normals[j]
        var lip:=Vector3.BACK*(z-bevel)
        _vertex(a-lip,na)
        _vertex(b+lip,nb)
        _vertex(b-lip,nb)
        _vertex(a-lip,na)
        _vertex(a+lip,na)
        _vertex(b+lip,nb)
        for side in [1.,-1.]:
            var n:=Vector3.BACK*float(side)
            var k:=i if side>0. else j
            var l:=j if side>0. else i
            var u:=points[k]+n*z-normals[k]*bevel
            var v:=points[l]+n*z-normals[l]*bevel
            _vertex(center+n*z,n)
            _vertex(v,n)
            _vertex(u,n)
            if bevel<=.0: continue
            var p:=points[k]+n*(z-bevel)
            var q:=points[l]+n*(z-bevel)
            var nu:=(n+normals[k]).normalized()
            var nv:=(n+normals[l]).normalized()
            _vertex(p,nu)
            _vertex(u,nu)
            _vertex(q,nv)
            _vertex(u,nu)
            _vertex(v,nv)
            _vertex(q,nv)
