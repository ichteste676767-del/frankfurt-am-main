extends RefCounted
## Only a touched Wagen allocates this. Coordinates are in the *unbent*
## panel's frame so scars travel with hinges and survive a mesh swap.
const LIMIT:=4
const MARK:=[&"bruise_a",&"bruise_b",&"bruise_c",&"bruise_d"]
const CUT:=[&"cut_a",&"cut_b",&"cut_c",&"cut_d"]
var marks:=PackedVector4Array()
var cuts:=PackedVector4Array()
var lamps:=Vector4.ZERO # head +X/-X, tail +X/-X
var revision:=0

static func tint(rgb: Color) -> float:
    # sRGB 5/6/5 in an exact float. Negative denotes concrete/stone.
    return float((roundi(rgb.r*31.)<<11)|(roundi(rgb.g*63.)<<5)|roundi(rgb.b*31.))

static func severity(speed: float) -> float:
    return clampf(.036+.052*speed,.045,1.)

func _lamp(data: Array,offset: int,mark: Vector4,cut: Vector4) -> void:
    var axis:=Vector2(cut.x,cut.y)
    for i in 2:
        var d:=Vector2(float(data[0])*(1. if i==0 else -1.)-mark.x,float(data[2])-mark.z)
        var span:=maxf(.0,absf(d.cross(axis))-absf(cut.z))
        var gap:=Vector2(span,d.dot(axis)*.74).length()
        var hit:=smoothstep(.20,.64,mark.w)*(1.-smoothstep(.29,.64,gap))
        lamps[offset+i]=maxf(lamps[offset+i],hit)

func press(meta: Dictionary,point: Vector3,out: Vector2,depth: float,span: float,scrape: bool,colour: float,
        fresh:=true,bridge:=.0) -> void:
    var side:=Vector2(-out.y,out.x)
    var centre:=Vector2(point.x,point.z)
    var at:=centre.dot(side)
    var start:=at-span
    var end:=at+span
    var match_slot:=-1
    var weakest:=0
    var closest:=INF
    # Merge a continuing gouge in tangent space. Never add depth every
    # tick while the bumper is held against a wall.
    for i in marks.size():
        var m:=marks[i]
        var c:=cuts[i]
        if m.w<marks[weakest].w:
            weakest=i
        if Vector2(c.x,c.y).dot(out)<.95:
            continue
        var mid:=Vector2(m.x,m.z).dot(side)
        var gap:=absf(mid-at)-span-absf(c.z)
        # A leading corner draws one continuous stroke on the passing
        # door. Bridge only the travel since the previous sample and
        # only for this paint, never between two independent contacts.
        var link:=bridge if scrape and not fresh and c.w==colour and c.z<.0 else .0
        if gap<maxf(.46 if scrape else .19,link) and gap<closest:
            closest=gap
            match_slot=i
    if match_slot>=0:
        var old:=marks[match_slot]
        var cut:=cuts[match_slot]
        var mid:=Vector2(old.x,old.z).dot(side)
        start=minf(start,mid-absf(cut.z))
        end=maxf(end,mid+absf(cut.z))
        span=(end-start)*.5
        centre+=side*((start+end)*.5-at)
        var shallow:=minf(old.w,depth)
        if old.w>=depth:
            point.y=old.y
            colour=cut.w
            depth=old.w
        if fresh and not scrape and shallow>.19 and closest<.04:
            depth=minf(1.,sqrt(depth*depth+.58*shallow*shallow))
        scrape=scrape or cut.z<.0
    var mark:=Vector4(centre.x,point.y,centre.y,depth)
    var line:=Vector4(out.x,out.y,(-1. if scrape else 1.)*maxf(span,.025),colour)
    if match_slot<0:
        if marks.size()<LIMIT:
            marks.append(mark)
            cuts.append(line)
        else:
            marks[weakest]=mark
            cuts[weakest]=line
    else:
        if marks[match_slot].is_equal_approx(mark) and cuts[match_slot].is_equal_approx(line):
            return
        marks[match_slot]=mark
        cuts[match_slot]=line
    _lamp(meta.head,0,mark,line)
    _lamp(meta.tail,2,mark,line)
    revision+=1

func upload(body: MeshInstance3D) -> void:
    for i in marks.size():
        body.set_instance_shader_parameter(MARK[i],marks[i])
        body.set_instance_shader_parameter(CUT[i],cuts[i])
    body.set_instance_shader_parameter(&"broken_lamps",lamps)
