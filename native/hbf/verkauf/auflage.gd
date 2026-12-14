extends "res://play/marktleute_licht.gd"
## Contact shadows on the stone worktop. All counters share one instanced
## plane. A lifted object widens its penumbra before losing contact.
const Clerk=preload("res://hbf/verkauf/dienst.gd")
const SILL:=Clerk.SILL
func prepare() -> void:
    setup()
    multimesh.instance_count=16
    multimesh.visible_instance_count=0

func _patch(actor: Clerk,p: Vector3,w: float,depth: float,oblong:=false,level:=SILL) -> void:
    var height:=absf(p.y-level)
    if height>.152 or p.z<.55: return
    var ease:=smoothstep(.0,.152,height)
    var scale_:=Vector3(w+height*.48,1.,depth+height*.48)
    var a:=.47 if oblong else .61
    p.y=level+.002
    # Crop the dark patch at the near lip, especially under the paper.
    if p.z-.5*scale_.z<.548: p.z=.548+.5*scale_.z
    multimesh.set_instance_transform(_index,actor.transform*Transform3D(Basis.from_scale(scale_),p))
    multimesh.set_instance_color(_index,Color(1.,1.,1.,a*(1.-ease)))
    _index+=1

func counter(actor: Clerk) -> void:
    if actor._last_quality>=2: return
    var props:=actor.kit
    match actor.shop:
        0:
            _patch(actor,props[0].position,.213,.194)
            _patch(actor,props[1].position,.148,.142)
        1: _patch(actor,props[0].position,.269,.183,true)
        2:
            _patch(actor,props[0].position,.354,.27,true)
            _patch(actor,props[1].position,.122,.103,true,SILL+.02 if actor._stamp<.73 else SILL)
        3:
            _patch(actor,props[0].position,.338,.333)
            _patch(actor,props[1].position,.172,.177,false,SILL+.011)
            if props[2].visible:
                for i in [2,3]:
                    _patch(actor,props[i].position,.058,.06,false,SILL+.011)
    if actor.serving and actor.serving.visible:
        var ext:=actor.serving.mesh.get_aabb().size
        _patch(actor,actor.serving.position,ext.x+.059,ext.z+.052,true)
