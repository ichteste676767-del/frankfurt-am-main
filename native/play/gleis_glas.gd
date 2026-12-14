extends "res://club/bar.gd"
## Geripptes, beer collar and shot. Share the existing drink performance
## with the cabaret, but keep the cast glass in the light of this room.
var foam: MeshInstance3D
var facets: MeshInstance3D
var size_factor:=1.

func _ready() -> void:
    super._ready()
    var vessel:=get_child(0) as MeshInstance3D
    var surface:=vessel.mesh.surface_get_material(0) as StandardMaterial3D
    surface.albedo_color=Color(.87,.96,1.,.165)
    var rim:=get_child(2) as MeshInstance3D
    var edge:=rim.mesh.surface_get_material(0) as StandardMaterial3D
    edge.albedo_color=Color("fcebd8")
    edge.metallic=.26
    edge.roughness=.12
    var collar:=CylinderMesh.new()
    collar.top_radius=.034
    collar.bottom_radius=.033
    collar.height=.016
    collar.radial_segments=24
    _piece(collar,Color("ffefcb"),.72,.035)
    foam=get_child(3)
    # Two families of diagonal glints, combined into a single draw.
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 12:
        for sign_: float in [-1.,1.]:
            for j in 6:
                var a0: float=TAU*i/12.+j*.18*sign_
                for k: int in [0,1,2,2,1,3]:
                    var alpha: float=a0+.18*sign_*floorf(k*.5)+.026*(k%2)
                    var normal:=Vector3(sin(alpha),.0,cos(alpha))
                    var f:=(j+floorf(k*.5))/6.
                    st.set_normal(normal)
                    st.add_vertex(normal*(.032+f*.0057)+Vector3.UP*(-.052+.103*f))
    var glint:=StandardMaterial3D.new()
    glint.albedo_color=Color("fef3cd89")
    glint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    glint.roughness=.17
    glint.cull_mode=BaseMaterial3D.CULL_DISABLED
    st.set_material(glint)
    facets=MeshInstance3D.new()
    facets.mesh=st.commit()
    facets.layers=1<<15
    facets.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(facets)
    for child in get_children():
        child.layers=1<<15
    kind("apfel")

func kind(which: String) -> void:
    foam.visible=which in ["pils","hell"]
    facets.visible=which in ["apfel","sauer"]
    size_factor=.57 if which=="kurz" else 1.
    basis=Basis.from_scale(Vector3.ONE*size_factor)

func advance(dt: float,a: Human) -> void:
    super.advance(dt,a)
    if sip>=.0 and size_factor!=1.:
        var offset:=global_basis.y*.057*(1.-size_factor)
        global_position+=offset
        scale=Vector3.ONE*size_factor
