extends RefCounted
# Small Deco portal in the local frame of the Taunusstraße frontage. A single
# instance batch for each finish, including the individual marquee lamps.
const FINISH:=[
    ["20151c",.36,.41,.0],["be8350",.24,.74,.0],["540c23",.69,.06,.0],
    ["ff1537",.26,.08,3.8],["ffba75",.22,.25,3.1],["340d17",.17,.54,.0]
]
var pieces:=[[],[],[],[],[],[]]

func part(kind: int,x: float,y: float,z: float,w: float,h: float,d: float,slope:=.0) -> void:
    var basis:=Basis(Vector3.BACK,slope).scaled_local(Vector3(w,h,d))
    pieces[kind].append(Transform3D(basis,Vector3(x,y,z)))

func build(parent: Node3D) -> void:
    part(0,0.,1.4,.046,4.35,2.8,.086)
    part(2,0.,.011,1.31,1.94,.014,2.5)
    part(0,0.,2.97,.78,4.52,.7,1.45)
    part(1,0.,2.596,.79,4.61,.058,1.52)
    part(1,0.,3.343,.79,4.61,.061,1.52)
    for y in [2.651,3.289]:
        for side in [-1.,1.]:
            part(3,side*2.267,y,.78,.024,.021,1.47)
    for side: float in [-1.,1.]:
        part(1,side*.913,.021,1.32,.017,.007,2.45)
        part(1,side*.45,1.28,.098,.892,2.56,.045)
        part(5,side*.45,1.294,.129,.827,2.448,.028)
        part(2,side*.45,.268,.147,.708,.348,.016)
        part(1,side*.093,1.16,.192,.032,.68,.069)
        for y in [.846,1.476]:
            part(1,side*.093,y,.159,.058,.053,.085)
        for k in 5:
            part(1,side*(.18+.132*k),2.097-.058*k,.151,.018,.945-.116*k,.015,-.38*side)
        for x in [.951,2.115]:
            part(1,side*x,1.295,.118,.083,2.59,.094)
            part(3,side*x,1.39,.171,.025,2.23,.019)
        for y in [.37,2.353,2.421]:
            part(1,side*1.52,y,.116,1.01,.026,.067)
        for j in 4:
            part(1,side*(1.808+j*.118),2.97,1.529,.041,.49-j*.081,.048)
    for k in 23:
        part(4,(k-11)*.19,2.55,1.402,.055,.047,.055)
    for k in 5:
        for x in [-2.129,2.129]:
            part(4,x,2.55,.29+k*.212,.049,.05,.049)
    for i in pieces.size():
        var mat:=StandardMaterial3D.new()
        mat.albedo_color=Color(FINISH[i][0])
        mat.roughness=FINISH[i][1]
        mat.metallic=FINISH[i][2]
        if FINISH[i][3]>.0:
            mat.emission_enabled=true
            mat.emission=mat.albedo_color
            mat.emission_energy_multiplier=FINISH[i][3]
        var unit:=BoxMesh.new()
        unit.material=mat
        var batch:=MultiMesh.new()
        batch.mesh=unit
        batch.transform_format=MultiMesh.TRANSFORM_3D
        batch.instance_count=pieces[i].size()
        for j in pieces[i].size():
            batch.set_instance_transform(j,pieces[i][j])
        var item:=MultiMeshInstance3D.new()
        item.multimesh=batch
        item.visibility_range_end=132.
        parent.add_child(item)
