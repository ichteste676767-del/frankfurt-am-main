extends Node3D
## Pop-up five-a-side goal, worn court marks and a stitched truncated
## icosahedron. Geometry is shared for the lifetime of a visit.
const Ball=preload("res://bolz/ball.gd")
const NET=preload("res://bolz/netz.gdshader")
const RED:=Color("e32c1b")
const WHITE:=Color("f7f3e5")
const INK:=Color("202532")
const GOLD:=Color("ffb71f")
const CHALK:=Color("f4e5be")
const BAG:=Vector3(3.84,.0,5.32)
var led: StandardMaterial3D
var light: SpotLight3D
var _brightness:=-1.
var football: MeshInstance3D
var shade: MeshInstance3D
var net: ShaderMaterial
var net_time:=3.
var effect: MeshInstance3D
var age:=1.
var splash:=.0
var frame: StaticBody3D

class Metal:
    var s:=SurfaceTool.new()
    func _init() -> void:
        s.begin(Mesh.PRIMITIVE_TRIANGLES)
    func point(at: Vector3,n: Vector3,c: Color) -> void:
        s.set_normal(n)
        s.set_color(c)
        s.add_vertex(at)
    func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,m: Vector3,ink: Color) -> void:
        point(a,n,ink)
        point(b,m,ink)
        point(c,m,ink)
        point(a,n,ink)
        point(c,m,ink)
        point(d,n,ink)
    func tube(a: Vector3,b: Vector3,r: float,c: Color,ends:=10,tail:=-1.) -> void:
        var axis:=(b-a).normalized()
        var x:=axis.cross(Vector3.UP if absf(axis.y)<.8 else Vector3.RIGHT).normalized()
        var y:=x.cross(axis)
        var r2:=tail if tail>=.0 else r
        for i in ends:
            var u:=i*TAU/ends
            var v:=(i+1)*TAU/ends
            var n:=x*cos(u)+y*sin(u)
            var m:=x*cos(v)+y*sin(v)
            quad(a+n*r,a+m*r,b+m*r2,b+n*r2,n,m,c)
    func finish(parent: Node3D,soft:=false) -> MeshInstance3D:
        var mesh:=MeshInstance3D.new()
        mesh.mesh=s.commit()
        var mat:=StandardMaterial3D.new()
        mat.vertex_color_use_as_albedo=true
        mat.vertex_color_is_srgb=true
        mat.roughness=.69
        if soft:
            mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
            mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
            mat.cull_mode=BaseMaterial3D.CULL_DISABLED
            mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mesh.material_override=mat
        parent.add_child(mesh)
        return mesh

func setup() -> void:
    _goal()
    _markings()
    _net()
    _leather()
    _shadow()
    _spray()

func _post(g: Metal,a: Vector3,b: Vector3,n: int) -> void:
    for i in n:
        var p:=a.lerp(b,float(i)/n)
        var q:=a.lerp(b,float(i+1)/n)
        g.tube(p,q,Ball.POST,RED if i%2==0 else WHITE,12)
        if i>0:
            g.tube(p,p+(q-p)*.023,Ball.POST+.00075,Color("bead8f"),12)

func _goal() -> void:
    var g:=Metal.new()
    var c:=Vector3(.0,.0,Ball.LINE)
    var h:=Vector3.UP*Ball.H
    var w:=Vector3.RIGHT*Ball.W
    var d:=Vector3.BACK*Ball.DEPTH
    _post(g,c+h-w-Vector3.RIGHT*.04,c+h+w+Vector3.RIGHT*.04,11)
    g.tube(c+h-w+d*.545,c+h+w+d*.545,.018,INK)
    g.tube(c-w+d+Vector3.UP*.019,c+w+d+Vector3.UP*.019,.017,INK)
    for side in [-1.,1.]:
        var a: Vector3=c+w*side
        _post(g,a,a+h,5)
        g.tube(a-Vector3(0.,-.021,.122),a+d+Vector3.UP*.021,.021,INK)
        g.tube(a+h,a+h+d*.545,.021,INK)
        g.tube(a+d,a+h+d*.545,.021,WHITE)
        g.tube(a+h*.68,a+h+d*.37,.016,INK)
        g.tube(a+h-Vector3.UP*.017,a+h+Vector3.UP*.038,.042,INK)
        g.tube(a,a+Vector3.UP*.123,.048,INK)
        for z in [.0,.78]:
            var f: Vector3=a+Vector3.BACK*z
            g.tube(f,f+Vector3.UP*.044,.102,INK,10,.068)
        for j in 9:
            var ring:=a+Vector3.UP*(.15+j*.127)
            g.tube(ring,ring+Vector3.UP*.014,.041,Color("dac9ad"),10)
    g.finish(self)
    # The ball uses its round posts and elastic net separately. This thin
    # footprint is for walkers, including the native step and camera probes.
    frame=StaticBody3D.new()
    frame.collision_layer=1
    frame.collision_mask=0
    add_child(frame)
    var collider:=CollisionShape3D.new()
    var box:=BoxShape3D.new()
    box.size=Vector3(Ball.W*2.+.075,Ball.H+.03,.79)
    collider.shape=box
    collider.position=c+Vector3(.0,Ball.H*.5,.37)
    frame.add_child(collider)

func _stripe(g: Metal,a: Vector3,b: Vector3,width: float,c: Color) -> void:
    var side:=(b-a).cross(Vector3.UP).normalized()*width*.5
    g.quad(a+side,a-side,b-side,b+side,Vector3.UP,Vector3.UP,c)

func _kit(g: Metal) -> void:
    # Padded navy holdall, piping, two webbing handles and a drinking flask.
    var p:=BAG+Vector3.UP*.181
    var axis:=Vector3(.845,.0,.535)
    var front:=axis.cross(Vector3.UP)
    var dark:=Color("111820")
    var cloth:=Color("353d51")
    var tape:=Color("cf4529")
    g.tube(p-axis*.31,p+axis*.31,.179,cloth,18)
    var base:=p-Vector3.UP*.145
    g.tube(base-axis*.317,base+axis*.317,.037,dark,8)
    for sign_: float in [-1.,1.]:
        var out:=axis*sign_
        var tip:=p+out*.304
        g.tube(tip,tip+out*.067,.18,cloth,18,.151)
        g.tube(tip+out*.067,tip+out*.082,.151,dark,18,.003)
        g.tube(tip,tip+out*.013,.183,WHITE,18)
        g.tube(p+out*.14,p+out*.181,.185,tape,18)
        var prev:=p+Vector3.UP*.162-axis*.154+front*sign_*.063
        for i in 12:
            var u: float=(i+1)*PI/12.
            var end:=p+Vector3.UP*(.162+sin(u)*.097)-axis*(cos(u)*.154)+front*sign_*.063
            g.tube(prev,end,.011,tape,6)
            prev=end
    g.tube(p+Vector3.UP*.179-axis*.25,p+Vector3.UP*.179+axis*.25,.014,dark,6)
    g.tube(p-front*.171+Vector3.UP*.041-axis*.125,p-front*.171+Vector3.UP*.041+axis*.125,.009,WHITE,6)
    var v:=BAG-axis*.489-front*.106
    g.tube(v,v+Vector3.UP*.212,.049,Color("378f92"),14)
    g.tube(v+Vector3.UP*.17,v+Vector3.UP*.186,.05,WHITE,14)
    g.tube(v+Vector3.UP*.212,v+Vector3.UP*.244,.049,Color("a7b3b0"),14,.027)
    g.tube(v+Vector3.UP*.24,v+Vector3.UP*.265,.029,INK,12)
    g.tube(v+Vector3.UP*.265,v+Vector3.UP*.268,.029,INK,12,.0)

func _floodlight(g: Metal) -> void:
    # One low battery lamp by the bags keeps the giver, keeper and ball
    # readable against the skyline. No shadow map or full-time night light.
    var p:=BAG+Vector3(.06,.0,-.8)
    var head:=p+Vector3.UP*.94
    var beam:=Vector3(-.769,-.086,.633).normalized()
    var right:=beam.cross(Vector3.UP).normalized()
    var up:=right.cross(beam).normalized()
    for i in 3:
        var foot:=p+right.rotated(Vector3.UP,i*TAU/3.)*.271
        g.tube(foot,p+Vector3.UP*.369,.015,INK,7)
        g.tube(foot,foot+Vector3.UP*.027,.031,GOLD,8)
    g.tube(p+Vector3.UP*.244,head,.017,INK,8)
    g.tube(p+Vector3.UP*.413,p+Vector3.UP*.481,.022,GOLD,8)
    for sign_: float in [-1.,1.]:
        var corner:=head+sign_*right*.134
        g.tube(corner-up*.094,corner+up*.094,.017,GOLD,6)
        var v:=head+sign_*up*.094
        g.tube(v-right*.145,v+right*.145,.014,GOLD,6)
    var plane:=BoxMesh.new()
    plane.size=Vector3(.247,.168,.049)
    var lamp:=MeshInstance3D.new()
    add_child(lamp)
    lamp.mesh=plane
    lamp.transform=Transform3D(Basis.looking_at(beam,Vector3.UP),head)
    led=StandardMaterial3D.new()
    led.albedo_color=Color("676b70")
    led.emission_enabled=true
    led.emission=Color("fff1d3")
    led.emission_energy_multiplier=.0
    lamp.material_override=led
    light=SpotLight3D.new()
    light.light_bake_mode=Light3D.BAKE_DISABLED
    light.light_color=Color("ffe7c0")
    light.spot_angle=59.
    light.spot_range=12.4
    light.spot_attenuation=1.42
    light.spot_angle_attenuation=1.4
    light.light_specular=.48
    light.light_volumetric_fog_energy=.1
    light.distance_fade_enabled=true
    light.distance_fade_begin=27.
    light.distance_fade_length=8.
    add_child(light)
    light.transform=Transform3D(lamp.basis,head+beam*.087)
    light.hide()

func illuminate(daylight: float) -> void:
    var amount:=1.-smoothstep(.085,.51,daylight)
    if absf(amount-_brightness)<.006: return
    _brightness=amount
    light.visible=amount>.006
    led.emission_energy_multiplier=amount*2.7
    light.light_energy=amount*4.85

func _markings() -> void:
    var g:=Metal.new()
    var rng:=RandomNumberGenerator.new()
    rng.seed=69007
    _kit(g)
    _floodlight(g)
    var spot:=Vector3(.0,.016,Ball.SPOT)
    _stripe(g,spot-Vector3.RIGHT*.136,spot+Vector3.RIGHT*.136,.067,CHALK)
    # Chalk rubbed off where shoes cut across the stone joints.
    for i in 90:
        var t:=(i-45.)*.025
        var q:=Vector3(.0,.016,Ball.LINE)
        if rng.randf()<.16: continue
        _stripe(g,q+Vector3(sin(t),0.,-cos(t))*3.,q+Vector3(sin(t+.025),0.,-cos(t+.025))*3.,rng.randf_range(.032,.064),CHALK.lerp(Color("b4a58c"),rng.randf()*.65))
    var centre:=Vector3(.0,.014,Ball.LINE)
    _stripe(g,centre+Vector3.LEFT*Ball.W,centre+Vector3.RIGHT*Ball.W,.054,CHALK)
    for sx in [-1.,1.]:
        var pad: Vector3=centre+Vector3.RIGHT*sx*(Ball.W+.42)
        for k in 2:
            var a:=pad-Vector3.BACK*.14*k
            _stripe(g,a,a+Vector3.RIGHT*sx*.26,.044,CHALK)
        # Stackable practice discs; a hollow middle and the dark rubber rim.
        for marker in [Vector3(sx*3.04,.0,Ball.SPOT-.87),Vector3(sx*2.35,.0,Ball.LINE-.12)]:
            var p: Vector3=marker
            g.tube(p,p+Vector3.UP*.01,.14,INK,18)
            g.tube(p+Vector3.UP*.01,p+Vector3.UP*.065,.139,Color("fd511a"),18,.052)
            g.tube(p+Vector3.UP*.065,p+Vector3.UP*.067,.052,WHITE,18,.039)
            g.tube(p+Vector3.UP*.067,p+Vector3.UP*.029,.039,INK,18,.04)
    g.finish(self)

func _lacing(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: int,m: int,axis: Vector3) -> void:
    for j in m:
        for i in n:
            for index in [0,1,2,0,2,3]:
                var x: float=(i+(1 if index==1 or index==2 else 0))/float(n)
                var y: float=(j+(1 if index>=2 else 0))/float(m)
                var p:=a.lerp(b,x).lerp(d.lerp(c,x),y)
                s.set_normal(axis)
                s.set_uv(Vector2(x*n,y*m))
                s.set_uv2(Vector2(Ball.W-absf(p.x),minf(p.y,Ball.H-p.y)))
                s.add_vertex(p)

func _net() -> void:
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    var foot:=Vector3(.0,.0,Ball.LINE)
    var w:=Vector3.RIGHT*Ball.W
    var back:=foot+Vector3.BACK*Ball.DEPTH
    var high:=foot+Vector3.UP*Ball.H
    var top:=high+Vector3.BACK*(Ball.DEPTH-.42)
    _lacing(s,back-w,back+w,top+w,top-w,28,12,Vector3.FORWARD)
    _lacing(s,high-w,high+w,top+w,top-w,28,5,Vector3.UP)
    for x in [-w,w]:
        _lacing(s,foot+x,back+x,top+x,high+x,7,12,x.normalized())
    var item:=MeshInstance3D.new()
    item.mesh=s.commit()
    item.extra_cull_margin=.45
    net=ShaderMaterial.new()
    net.shader=NET
    item.material_override=net
    item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(item)

func _panel(g: Metal,poly: Array[Vector3],ink: Color) -> void:
    var c:=Vector3.ZERO
    for v in poly: c+=v
    c=c.normalized()
    if (poly[0]-c).cross(poly[1]-c).dot(c)>.0: poly.reverse()
    # Each edge rolls into a shallow dark seam. Keep smooth normals on the
    # panels so rotating highlights follow the sphere, not the triangles.
    for i in poly.size():
        var a:=poly[i]
        var b:=poly[(i+1)%poly.size()]
        for k in 3:
            var n:=a.lerp(b,k/3.).normalized()
            var m:=a.lerp(b,(k+1)/3.).normalized()
            var l:=c.lerp(n,.957).normalized()
            var r:=c.lerp(m,.957).normalized()
            var t:=c.lerp(n,.53).normalized()
            var u:=c.lerp(m,.53).normalized()
            g.point(c*Ball.R,c,ink)
            g.point(t*Ball.R,t,ink)
            g.point(u*Ball.R,u,ink)
            g.quad(l*Ball.R,r*Ball.R,u*Ball.R,t*Ball.R,l,r,ink)
            g.quad(n*(Ball.R-.0018),m*(Ball.R-.0018),r*Ball.R,l*Ball.R,n,m,Color("493b30"))

func _leather() -> void:
    var vertices: Array[Vector3]=[]
    var phi:=(1.+sqrt(5.))*.5
    for x in [-1.,1.]:
        for y in [-phi,phi]:
            vertices.append(Vector3(x,y,.0))
            vertices.append(Vector3(.0,x,y))
            vertices.append(Vector3(y,.0,x))
    var g:=Metal.new()
    for i in vertices.size():
        var v:=vertices[i]
        var neighbors: Array[Vector3]=[]
        for j in vertices.size():
            var a:=vertices[j]
            if not is_equal_approx(v.distance_squared_to(a),4.): continue
            neighbors.append(v.lerp(a,1./3.).normalized())
            if j<=i: continue
            for k in range(j+1,vertices.size()):
                var b:=vertices[k]
                if not is_equal_approx(a.distance_squared_to(b),4.) or not is_equal_approx(v.distance_squared_to(b),4.): continue
                var hex: Array[Vector3]=[]
                for pair in [[v,a],[a,b],[b,v]]:
                    for f in [1./3.,2./3.]:
                        hex.append(pair[0].lerp(pair[1],f).normalized())
                _panel(g,hex,WHITE if (j+k+i)%3!=1 else GOLD)
        var e:=v.normalized()
        var x:=e.cross(Vector3.UP)
        var y:=e.cross(x)
        neighbors.sort_custom(func(a: Vector3,b: Vector3): return atan2(a.dot(y),a.dot(x))<atan2(b.dot(y),b.dot(x)))
        _panel(g,neighbors,INK if i%3!=2 else RED)
    football=g.finish(self)

func _shadow() -> void:
    var g:=Metal.new()
    for i in 20:
        var a:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/20.)
        var b:=Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/20.)
        g.point(Vector3.ZERO,Vector3.UP,Color(.018,.012,.008,.78))
        g.point(a*.075,Vector3.UP,Color(.018,.012,.008,.56))
        g.point(b*.075,Vector3.UP,Color(.018,.012,.008,.56))
        for index in [0,1,2,0,2,3]:
            var inner: bool=index==0 or index==1
            g.point((a if index==0 or index==3 else b)*(.075 if inner else .218),Vector3.UP,Color(.018,.012,.008,.56 if inner else .0))
    shade=g.finish(self,true)

func _spray() -> void:
    var g:=Metal.new()
    for i in 14:
        var p:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*(.12+float(i%5)*.045)
        p.y=.036*(1+i%4)
        g.tube(p,p+p*.16,.009,Color(.83,.85,.82,.59),3,.001)
    effect=g.finish(self,true)
    effect.hide()

func update(ball: Ball,dt: float) -> void:
    football.transform=Transform3D(ball.orientation,ball.p)
    shade.position=Vector3(ball.p.x,.022,ball.p.z)
    var h:=maxf(.0,ball.p.y-Ball.R)
    shade.scale=Vector3.ONE*(1.+.67*h)
    shade.transparency=maxf(football.transparency,smoothstep(.0,.9,h)*.95)
    if ball.hits&Ball.NET:
        net.set_shader_parameter("strength",clampf(.096*ball.force,.18,.69))
        net.set_shader_parameter("strike",ball.net_hit)
        net_time=.0
    if net_time<1.6:
        net_time+=dt
        net.set_shader_parameter("age",net_time)
    if ball.hits&Ball.BOUNCE and ball.wet>.15 and ball.force>1.3:
        age=.0
        splash=clampf(ball.force*.32,.4,1.)*ball.wet
        effect.position=shade.position
    if age<.27:
        age+=dt
        var t:=minf(age/.27,1.)
        effect.scale=Vector3(.36+.83*t,.12+sin(PI*t),.36+.83*t)
        effect.transparency=1.-splash*(1.-t*t)
        effect.visible=t<1.
