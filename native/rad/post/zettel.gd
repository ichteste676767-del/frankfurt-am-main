extends MeshInstance3D
## A small cream postcard travels with the second parcel. Blue pencil
## strokes appear under the hand, then the loose corner catches the wind.
var _tool:=SurfaceTool.new()
var _start:Transform3D
var _passed:=.0
const PAPER:=Color("fff1cd")
const BLUE:=Color("213a62")
const RED:=Color("c64424")
const FACE:="""
shader_type spatial;
render_mode cull_disabled;
#include "res://fx/innenlicht.gdshaderinc"
uniform float progress;
varying vec4 light_field;
void vertex() {
    light_field=ffm_people((MODEL_MATRIX*vec4(VERTEX,1.)).xyz,MODEL_NORMAL_MATRIX*vec3(.0,1.,.0));
}
void fragment() {
    ALBEDO=mix(COLOR.rgb,vec3(1.,.88,.62),step(progress+.001,UV.x));
    ROUGHNESS=.84;
    IRRADIANCE=light_field;
    EMISSION=ALBEDO*.12;
}
"""

func _quad(p:Vector2,q:Vector2,r:Vector2,s:Vector2,c:Color,at:=.0) -> void:
    _tool.set_color(c.srgb_to_linear())
    _tool.set_uv(Vector2(at,.0))
    _tool.set_normal(Vector3.UP)
    for xy:Vector2 in [p,q,r,p,r,s]:
        var y:=.00063 if c!=PAPER else .0
        _tool.add_vertex(Vector3(xy.x,y+.006*smoothstep(.04,.085,xy.x-xy.y),xy.y))

func _line(a:Vector2,b:Vector2,c:Color,at:=.0) -> void:
    var n:=a.direction_to(b).orthogonal()*.00091
    _quad(a+n,b+n,b-n,a-n,c,at)

func _init() -> void:
    _tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    _quad(Vector2(-.069,-.047),Vector2(.069,-.047),Vector2(.069,.047),Vector2(-.069,.047),PAPER)
    _quad(Vector2(.039,-.04),Vector2(.061,-.04),Vector2(.061,-.016),Vector2(.039,-.016),RED)
    for j in 3:
        _line(Vector2(.02,.0+j*.011),Vector2(.058,.0+j*.011),BLUE)
        var a:=Vector2(-.06,j*.017-.028)
        for k in 21:
            var b:=Vector2(-.06+k*.0034,j*.017-.028+sin(.48*j+2.7*k)*(.004+.002*sin(k)))
            if k>0: _line(a,b,BLUE,(j*21+k)/63.)
            a=b
    var material:=ShaderMaterial.new()
    material.shader=Shader.new()
    material.shader.code=FACE
    _tool.set_material(material)
    mesh=_tool.commit()
    _tool=null
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func trace(guest,dt:float,t:float,bag,handed:bool) -> void:
    var target:=bag.global_transform as Transform3D
    target.origin+=target.basis.y*.135
    if not handed:
        var palm:Vector3=guest.mail+Vector3.UP*.132
        _start=guest.global_transform*Transform3D(Basis(Vector3.UP,-PI*.24),palm)
        global_transform=_start
        mesh.surface_get_material(0).set_shader_parameter("progress",t)
    elif _passed<.51:
        _passed+=dt
        mesh.surface_get_material(0).set_shader_parameter("progress",1.)
        var w:=smoothstep(.0,.51,_passed)
        var next:=_start.interpolate_with(target,w)
        next.origin.y+=sin(PI*w)*.34
        next.basis=next.basis*Basis(Vector3.RIGHT,sin(PI*w)*.61)
        global_transform=next
    else:
        global_transform=target
