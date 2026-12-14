extends RefCounted
const Seller=preload("res://play/strassenmarkt_person.gd")
const Prop=preload("res://play/strassenmarkt_ware.gd")
const Finish=preload("res://play/marktleute_licht.gd")
var sellers: Array[Seller]=[]
var signs: Array[Prop]=[]

func setup(booths: Array[Node3D]) -> void:
    var letter:=SystemFont.new()
    letter.font_names=PackedStringArray(["Georgia","Palatino","Noto Serif"])
    letter.font_weight=700
    letter.font_italic=true
    var light:=Finish.new()
    for i in booths.size():
        var h:=Seller.new()
        booths[i].add_child(h)
        h.open(i,light)
        sellers.append(h)
        var board:=Prop.new()
        booths[i].add_child(board)
        board.setup("deckel" if i==1 else "schild")
        board.material_override=light.finish(.68,.0,.0)
        board.lettering(letter,i==1)
        if i==1:
            # Front of the hinged “Gleich wieder da!” sign, 5 mm of clearance.
            board.rotation.y=-.172
            board.position=Vector3(.135,1.215,1.206)+board.basis.z*.04
        else:
            board.position=Vector3(-.39,.482,.996)
        signs.append(board)
    light.free()

func off() -> void:
    for h in sellers:
        h.off()
    for s in signs:
        s.visible=false
