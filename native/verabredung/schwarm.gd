extends MultiMeshInstance3D
## Rehearsal above the Main. All the patterns occupy the same volume.
## One instance per point, also at the seams between figures.
const COUNT:=248
const LENGTH:=20.
const ENCORE:=26.4
const LAST_CALL:=17.65
const LIGHT:="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;
varying vec4 light;
void vertex() {
    light=COLOR;
    MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment() {
    float r=length(UV*2.-1.);
    float core=1.-smoothstep(.07,.22,r);
    float glow=.53*exp(-5.3*r)*(1.-smoothstep(.68,1.,r));
    ALBEDO=light.rgb*(1.5+light.a*2.7)+vec3(.28)*core;
    ALPHA=(core+glow)*light.a;
}
"""
const AMBER:=Color(1.,.51,.111)
const BLUE:=Color(.1,.78,1.)
const RED:=Color(1.,.078,.12)
const CREAM:=Color(1.,.82,.49)
var _shapes: Array[PackedVector3Array]=[]
var _dots:=PackedVector3Array()
var _juice:=false
var _romance:=false
var encore:=false
var _beat:=[.0,.0,.0]
var _tone:=0
var _throb:=.0

func setup(word: int,flirt: bool) -> void:
    _juice=word==1
    _romance=flirt
    var shader:=Shader.new()
    shader.code=LIGHT
    var bulb:=ShaderMaterial.new()
    bulb.shader=shader
    var sprite:=QuadMesh.new()
    sprite.size=Vector2(2.94,2.94)
    sprite.material=bulb
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_colors=true
    multimesh.mesh=sprite
    multimesh.instance_count=COUNT
    cast_shadow=SHADOW_CASTING_SETTING_OFF
    custom_aabb=AABB(Vector3(-52,-45,-27),Vector3(104,98,54))
    layers=1<<15
    # Row-major allocation limits the distance between corresponding lights.
    for i in COUNT:
        var k:=float(i)/COUNT
        _dots.append(Vector3(52.*(k-.5),-20.+2.*sin(k*PI*10.),cos(i*3.1)*12.))
    _finish()
    _bridge()
    _finish()
    if _juice: _pitcher()
    else: _origami()
    _finish()
    if _romance: _heart()
    else: _dial()
    _finish()
    _tram()
    _finish()
    advance(.0,.0)

func _finish() -> void:
    assert(_dots.size()==COUNT)
    _shapes.append(_dots)
    _dots=PackedVector3Array()

func _stroke(outline: Array,n: int,z:=.0) -> void:
    var cursor:=Vector2(outline[0],outline[1])
    var points:=PackedVector2Array([cursor])
    var lengths:=PackedFloat32Array([.0])
    for i in range(2,outline.size(),2):
        var p:=Vector2(outline[i],outline[i+1])
        lengths.append(lengths[-1]+cursor.distance_to(p))
        points.append(p)
        cursor=p
    var j:=1
    for i in n:
        var u:=i*lengths[-1]/n
        while j<lengths.size()-1 and lengths[j]<u: j+=1
        var p:=points[j-1].lerp(points[j],inverse_lerp(lengths[j-1],lengths[j],u))
        _dots.append(Vector3(p.x,p.y,z))

func _bridge() -> void:
    _stroke([-27,-8,27,-8],57)
    for s: int in [-1,1]:
        _stroke([s*26,-7,s*22,-4,s*17,4,s*9,-3,s*4,-5,0,-5.5],33)
        _stroke([s*17,-12,s*17,6],16)
        for j in 3:
            _stroke([s*(8+3*j),-7,s*(8+3*j),-3+2*j],5)
    _stroke([-9,-6,-9,6,-5,6,-5,11,-1,11,-1,15,-1,8,2,8,2,2,6,2,6,6,9,6,9,-6],53,-2.)
    _stroke([-4,-11,5,-11],10,2.)

func _origami() -> void:
    # Two opposed folded wings, the bill, tail and a creased belly.
    _stroke([-4,-3,-18,14,-5,11,4,0,-4,-3],53,-3.)
    _stroke([-5,-2,7,12,17,14,5,-3,-5,-2],58,2.)
    _stroke([-5,-2,-26,4,-10,-6,2,-10,17,5,24,4,16,9,7,0,-5,-2],94)
    _stroke([-25,4,-1,-5,15,7],43,.2)

func _pitcher() -> void:
    _stroke([-10,12,4,12,10,14,8,9,5,6,5,4,9,-2,10,-7,7,-13,4,-14,-8,-14,-12,-12,-14,-7,-13,-2,-9,4,-9,9,-10,12],95)
    _stroke([-9,7,-15,8,-18,4,-18,0,-14,-5],28,-1.)
    _stroke([-10,9,5,9,-10,8,4,8],37)
    for x in [-8,-2,4]:
        _stroke([x,-9,x-3,-5,x,-1,x+3,-5,x,-9],19,1.)
    _stroke([9,13,14,13,18,8,20,1,20,-7,20,-11],31)

func _heart() -> void:
    for j in 2:
        for i in 124:
            var u:=TAU*i/124.
            var x:=16.*pow(sin(u),3.)
            var y:=13.*cos(u)-5.*cos(u*2.)-2.*cos(u*3.)-cos(u*4.)
            _dots.append(Vector3(x*.76+(-7. if j==0 else 7.),y*.76+1.6,(j*2-1)*3.))

func _dial() -> void:
    for j in 3:
        for i in 64:
            var a:=TAU*i/64.
            var p:=Vector3(-19+19*j+7.*cos(a),(11. if j==0 else 7.)*sin(a),.0)
            if j==1: p.y-=4.
            if j==2: p.y+=4.
            _dots.append(p)
    _stroke([-7,-4,-7,1,-6,6,-3,10,2,11,6,10],28)
    _stroke([26,4,26,-1,25,-6,22,-10,17,-11,13,-10],28)

func _tram() -> void:
    # Hidden last run of line 12. The two wheels get their own axis.
    _stroke([-20,-7,-21,-5,-21,6,-19,8,19,8,21,6,21,-4,19,-7,-20,-7],92)
    _stroke([-7,8,-2,13,6,8],16)
    for x in [-12,12]:
        for i in 15:
            var a:=TAU*i/15.
            _dots.append(Vector3(x+2.6*cos(a),-8.5+2.6*sin(a),.3))
    for x in [-15,-7,1]:
        _stroke([x-2.8,0,x-2.8,5,x+2.8,5,x+2.8,0,x-2.8,0],16)
    _stroke([7,3,10,5,10,-2],13,.3)
    _stroke([13,4,14,5,17,5,18,4,18,3,13,-2,19,-2],19,.3)
    _stroke([-20,-4,20,-4],30,.1)

func duration() -> float:
    return ENCORE if encore else LENGTH

func press(index: int) -> void:
    _tone=index
    _beat[index]=1.
    _throb=1.

func _locate(stage: int,i: int,t: float) -> Vector3:
    var p:=_shapes[stage][i]
    match stage:
        1:
            if i>=238: p.x+=sin(t*1.52)*16.
        2:
            if _juice:
                if i>=217:
                    p.y-=fposmod(t*11.,1.)
                else:
                    p=p.rotated(Vector3.BACK,-.13-.1*cos(t*1.95))
            else:
                if i<111:
                    var wing:=sin(t*2.25)
                    p.z+=p.y*wing*.57
                    p.y-=p.y*.45*maxf(.0,wing)
                p.y+=1.36*sin(t*2.25)
                p.x+=3.1*sin(t*1.57)
        3:
            if _romance: p*=1.+.037*sin(4.5*t)+.06*_throb
        4:
            p.x+=clampf(t-22.,-1.6,1.6)*2.5
            p.y+=.16*sin(t*9.)
            if i>=108 and i<138: p.z+=.24*sin(t*7.+i*.42)
    return p

func advance(dt: float,t: float) -> void:
    _throb=move_toward(_throb,.0,dt*1.72)
    for j in 3: _beat[j]=move_toward(_beat[j],.0,dt*1.05)
    var stage:=0 if t<5.7 else 1 if t<11.85 else 2
    if encore and t>=LAST_CALL: stage=3
    var begin: float=[.15,5.7,11.85,LAST_CALL][stage]
    var fade: float=1.-smoothstep(duration()-2.35,duration(),t)
    var flight:=smoothstep(duration()-2.6,duration(),t)
    for i in COUNT:
        var delay: float=.47*fposmod(i*.618034,1.)
        var u:=smoothstep(begin+delay,begin+2.99+delay,t)
        var bend:=sin(u*PI)
        var p:=_locate(stage,i,t).lerp(_locate(stage+1,i,t),u)
        p.y+=bend*(6.6+cos(i*1.69)*5.5)+flight*(8.+sin(i*1.781)*8.)
        p.z+=bend*sin(i*1.347)*12.
        p.x+=flight*p.x*.52
        var gain: float=smoothstep(.04+delay,.81+delay,t)*fade
        gain*=.71+.085*sin(t*3.7+i)+.18*_throb+.2*_beat[i%3]
        var tint: Color=AMBER if i<185 else BLUE
        if stage==1:
            tint=tint.lerp((BLUE if i<111 else CREAM) if not _juice else (BLUE if i<217 else AMBER),u)
        if stage>=2:
            var end: Color=(RED if i<124 else AMBER) if _romance else [AMBER,BLUE,RED][mini(i/64,2)]
            if stage==2:
                var edge:=217 if _juice else 111
                tint=(BLUE if i<edge else (AMBER if _juice else CREAM)).lerp(end,u)
            else:
                var car:=BLUE if i<92 else CREAM
                if i>=186: car=RED if i<218 else AMBER
                tint=end.lerp(car,u)
        tint=tint.lerp([BLUE,CREAM,RED][_tone],.39*_throb)
        tint.a=clampf(gain,.0,1.)
        multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
        multimesh.set_instance_color(i,tint)
