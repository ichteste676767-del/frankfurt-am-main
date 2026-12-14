extends "res://play/schmaus_form.gd"
## Rosi's fruit. The sale unit and the sample are separate. A piece of
## pineapple is shown cut, with additional portions stacked on the dish.
const SKIN:={"elstar":"cf2219","birne":"acbe36","granny":"83bf28","mango":"e36517","pflaume":"67264e","avocado":"38571f","granatapfel":"b51718","tomate":"ed2412","aubergine":"572348","moehre":"f26713","zucchini":"3d862c","ananas":"ca8e17","melone":"50983a","saftorange":"f5880e","grapefruit":"f8b937","zitrone":"ffdc27"}
const FLESH:={"elstar":"fff0bf","birne":"fff5cc","granny":"eeffb2","mango":"ffb90a","pflaume":"f6af28","avocado":"b8d64c","granatapfel":"b9092b","tomate":"ff3d1c","aubergine":"da9f52","moehre":"ffa316","zucchini":"e0ed96","ananas":"ffdf59","melone":"f92c32","saftorange":"ffad13","grapefruit":"fa605f","zitrone":"ffea69"}

func _citrus(id: String) -> void:
    disk(SKIN[id],Vector3.ZERO,41.,15.,32)
    disk("fff4d1",Vector3.UP*15.,39.,1.,30)
    disk(FLESH[id],Vector3.UP*16.,36.,1.4,32)
    for k in 10:
        var a:=TAU*k/10.
        var p:=Vector3(sin(a)*37,17.1,cos(a)*37)
        tube("fff5d5",[Vector3(0,17.4,0),p],.97,5,.65)
        for j in 3:
            var u:=a+.178*(j+1)
            var r:=rng.randf_range(14.,25.)
            blob("ffc994" if id=="grapefruit" else "fff69a",Vector3(sin(u)*r,17.58,cos(u)*r),Vector3(1,.63,rng.randf_range(3.,9.)),u,.02,6)
    disk("fff8e4",Vector3.UP*17,4.,1.,10)

func _watermelon() -> void:
    var footprint:=PackedVector2Array([Vector2(-54,23),Vector2(-30,34),Vector2(0,37),Vector2(30,34),Vector2(54,23),Vector2(0,-54)])
    slice_("216a2d",footprint,0.,18.)
    for j in 2:
        for i in 5: footprint[i].y-=5.
        slice_("eaffad" if not j else "fc4745",footprint,.0,18.3+j*.31)
    for i in 9:
        var u:=i-4
        blob("41161c" if i%4 else "fce3a2",Vector3(u*8,18.7,14.-u*u*.82-i%2*13),Vector3(1.7,.74,3.8),u*.23,.0,7)

func _stone(id: String) -> void:
    var avocado:=id=="avocado"
    var d:=1.32 if avocado else 1.
    turn(SKIN[id],Vector3.ZERO,[1,0,20,5,31,16,34,26,34,30,1,30],21,d,.068)
    disk(FLESH[id],Vector3.UP*29,32.,1.4,25,d)
    if avocado:
        blob("e6ec86",Vector3(0,31,3),Vector3(26,2,31))
        blob("9a4c24",Vector3(0,31,8),Vector3(15,13,16),.0,.03,14)
    elif id=="granatapfel":
        for i in 66:
            var a:=i*2.39
            var r:=sqrt(i/66.)*29.
            blob("e72b45" if i%2 else "bd0c2e",Vector3(sin(a)*r,32.+sin(i),cos(a)*r),Vector3(3.8,4,4.7),a,.074,7)
    else:
        blob("c55923",Vector3(0,30,0),Vector3(10,1.4,18))

func _field(id: String) -> void:
    if id=="moehre" or id=="zucchini":
        for j in 5:
            slab(SKIN[id],Vector3(j*11-22,4,0),11.,9.,104,.04*j,2.)
            slab(FLESH[id],Vector3(j*11-22,10,0),8.,6.,104,.04*j,2.)
    elif id=="aubergine":
        disk(SKIN[id],Vector3.ZERO,35.,11.,17,1.37)
        disk(FLESH[id],Vector3.UP*10.,32.,2.,17,1.37)
        for i in 5:
            blob("753619",Vector3(-21+i*10,12,0),Vector3(1.92,.8,31),.25,.126,7)
    elif id=="ananas":
        disk("da9c27",Vector3.ZERO,52.,14.,21,1.,.04)
        disk(FLESH[id],Vector3.UP*13,48.,2.,30)
        ring("ffe88d",Vector3.UP*15.,11.,1.)
        for k in 20:
            var u:=k*PI*.1
            blob("a37015",Vector3(46*cos(u),15.,46*sin(u)),Vector3(2,1.4,2),u,.11,6)
    elif id=="mango":
        blob(SKIN[id],Vector3(0,12,0),Vector3(37,13,47),.0,.03,14)
        for j in 5:
            for i in 4:
                var p:=Vector3((i-1.5)*16,22-absf(i-1.5)*4-absf(j-2)*3,(j-2)*16)
                slab(FLESH[id],p,15,19.,15,.08*i,1.9)

func fruit(id: String,opt: int) -> void:
    var cut:=id in ["saftorange","zitrone","grapefruit","ananas","melone","aubergine","moehre","zucchini"]
    var lower:=id in ["pflaume","avocado","mango","granatapfel"]
    var total:=opt+1 if cut or lower else opt+2
    for i in total:
        var a:=i*TAU/total
        var offset:=Vector3.ZERO
        if total>1:
            if cut:
                offset=Vector3(sin(a)*24.,i*17.6,cos(a)*22.)
            elif lower:
                offset=Vector3(sin(a)*38.,i*3.,cos(a)*38.)
            else:
                offset=Vector3(sin(a)*39.,.0,cos(a)*38.)
        paint=Transform3D(Basis(Vector3.UP,a+.44)*Basis(Vector3.RIGHT,0.12 if cut or lower else .0),offset)
        match id:
            "saftorange","zitrone","grapefruit": _citrus(id)
            "melone": _watermelon()
            "avocado","pflaume","granatapfel": _stone(id)
            "ananas","mango","aubergine","moehre","zucchini": _field(id)
            _:
                var pear:=id=="birne"
                var h:=72. if pear else 53.
                var profile:=[1,4,9,0,23,5,29,17,28,30,20,45,13,65,6,71,1,70] if pear else [1,6,11,0,23,6,31,24,32,36,26,48,17,54,10,53,1,48]
                turn(SKIN[id],Vector3.ZERO,profile,19,1.,.05)
                tube("6f4417",[Vector3(0,h-6,0),Vector3(2,h+6,0),Vector3(9,h+14,0)],1.9,6,.79)
                blob("4d8526",Vector3(-9,h+7,0),Vector3(15,1.93,6),.54,.08)
                if id=="tomate":
                    for k in 5:
                        var u:=k*TAU/5.
                        blob("528e2f",Vector3(8*sin(u),52,8*cos(u)),Vector3(4,2,13),u)
