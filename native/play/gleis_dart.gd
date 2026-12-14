extends Node3D
## Hausrunde. One visit to the line per side, three marks per visit.
## Coordinates below are pixels on the same print that hangs on the wall.
const Human=preload("res://humans/human.gd")
const Cast=preload("res://play/gleis_leute.gd")
const Venue=preload("res://kneipe/kneipe.gd")
const Music=preload("res://play/gleis_musik.gd")
const ORDER:=[20,1,18,4,13,6,10,15,2,17,3,19,7,16,8,11,14,9,12,5]
const PRINT:=Rect2(1539,323,506,506)
const SCALE:=.227/253.
const LIFT:=.48
const LAND:=.693
const FINISH:=1.16
enum {IDLE,ACROSS,DOWN,THROW,WAIT,OTHER,DONE}
var phase:=IDLE
var me:=0
var them:=0
var rival:=""
var thrower:=""
var hits: Array[Vector2]=[]
var scores: Array[int]=[]
var cursor:=Vector2.ZERO
var exhibition:=false
var clock:=.0
var _origin:=Vector3.ZERO
var _goal:=Vector3.ZERO
var _other:=false
var _flight: MeshInstance3D
var _arm:=preload("res://play/gleis_griff.gd").new()
var _fx: Music
var _venue: Venue
var _cast: Cast
var _rng:=RandomNumberGenerator.new()
var _sprites: Array[MeshInstance3D]=[]
var atlas: Texture2D
var centre:=Vector3.ZERO

static func points(at: Vector2) -> int:
    var r:=at.length()
    if r>195.: return 0
    if r<=8.: return 50
    if r<=19.: return 25
    var i:=posmod(roundi(atan2(at.x,-at.y)*20./TAU),20)
    var factor:=2 if r>=184. else (3 if r>=114. and r<=125. else 1)
    return ORDER[i]*factor

func setup(room: Venue,cast: Cast,music: Music,manual: bool) -> void:
    _venue=room
    _cast=cast
    _fx=music
    global_transform=room.global_transform
    centre=room.to_global(Venue.DART_CENTER)
    if manual:
        _rng.seed=1969
    else:
        _rng.randomize()

func _build() -> void:
    if not _sprites.is_empty():
        return
    atlas=_venue._room.get_shader_parameter("ink")
    for color: Color in [Color("65effa"),Color("ffb846")]:
        var st:=SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var metal:=Color("d9c4a0").srgb_to_linear()
        var shaft:=CylinderMesh.new()
        shaft.height=.128
        shaft.radial_segments=9
        shaft.top_radius=.003
        shaft.bottom_radius=.005
        var arrays:=shaft.get_mesh_arrays()
        var turn:=Basis(Vector3.RIGHT,PI*.5)
        for i in arrays[Mesh.ARRAY_INDEX]:
            st.set_normal(turn*arrays[Mesh.ARRAY_NORMAL][i])
            st.set_color(metal)
            st.add_vertex(turn*arrays[Mesh.ARRAY_VERTEX][i]+Vector3.BACK*.064)
        for j in 4:
            var basis_at:=Basis(Vector3.BACK,PI*.5*j+.42)
            for v: Vector3 in [Vector3(0,0,.089),Vector3(.017,0,.122),Vector3(0,0,.145)]:
                st.set_normal(basis_at.y)
                st.set_color(color.srgb_to_linear())
                st.add_vertex(basis_at*v)
        var mat:=StandardMaterial3D.new()
        mat.vertex_color_use_as_albedo=true
        mat.cull_mode=BaseMaterial3D.CULL_DISABLED
        mat.roughness=.32
        mat.metallic=.26
        st.set_material(mat)
        var mesh:=st.commit()
        for i in 3:
            var part:=MeshInstance3D.new()
            part.mesh=mesh
            part.layers=1<<15
            part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            add_child(part)
            part.hide()
            _sprites.append(part)

func reset() -> void:
    phase=IDLE
    rival=""
    thrower=""
    for piece in _sprites:
        piece.hide()
    hits.clear()
    scores.clear()
    clock=.0
    _other=false
    exhibition=false

func begin(who: String,watch:=false) -> void:
    _build()
    reset()
    rival=who
    me=0
    them=0
    exhibition=watch
    if watch:
        phase=WAIT
    else:
        _aim()

func _aim() -> void:
    phase=ACROSS
    clock=.0
    cursor=Vector2(-203.,.0)

func lock_axis() -> void:
    if phase==ACROSS:
        phase=DOWN
        cursor.y=-203.
        clock=.0
    elif phase==DOWN:
        _launch(false)

func _launch(is_rival: bool) -> void:
    phase=OTHER if is_rival else THROW
    clock=.0
    _other=is_rival
    if is_rival:
        # A reconciled pair shares the same three attempts. Hold the
        # identity through follow-through, even after the point is added.
        thrower=rival
        if rival==Cast.DOUBLE:
            thrower=Cast.LEFT if hits.size()==4 else Cast.RIGHT
        var champion:=thrower==Cast.RIGHT
        var sigma:=21. if champion else 47.
        var aim:=Vector2(0.,-119.) if champion else Vector2(0.,-82.)
        if champion and me-them in [24,49]:
            aim=Vector2.ZERO
        cursor=aim+Vector2(_rng.randfn(.0,sigma),_rng.randfn(.0,sigma))
        cursor=cursor.limit_length(224.)
    _flight=_sprites[hits.size()+(3 if exhibition else 0)]
    _goal=board_point(cursor)
    _flight.rotation=Vector3(-.115,.032,0.)

## Resolve just the forearm and wrist after the player's normal locomotion
## pass. Keep the unmodified animation samples and restore them immediately.
func _hand(h: Human) -> Vector3:
    var head: Vector3=h.matrices[h.slots.Head].origin
    var shoulder: Vector3=h.matrices[h.slots.RightArm].origin
    var look:=h.to_local(centre)-shoulder
    var reach:=shoulder+look.normalized()*(h.height*.357)
    var held:=Vector3(shoulder.x*.91,head.y+.04,head.z+.238)
    held.y+=.037*sin(clock*PI*3.1)
    var swing:=smoothstep(.342,.54,clock)
    var weight:=smoothstep(.0,.32,clock)*(1.-smoothstep(.6,1.08,clock))
    var grip:=_arm.reach(h,held.lerp(reach,swing),weight,false,Vector3(-1.,-.74,-.26))
    return to_local(h.to_global(grip))

func _land() -> void:
    var n:=points(cursor)
    hits.append(cursor)
    scores.append(n)
    if _other:
        them+=n
    else:
        me+=n
    _fx.sound("kork",centre,.93+.045*hits.size())
    if rival==Cast.DOUBLE:
        var partner:=_cast.guest(Cast.RIGHT if thrower==Cast.LEFT else Cast.LEFT)
        if partner.walking<.1:
            partner.react(("cheer" if _other else "shrug") if n>=20 else ("shrug" if _other else "nod"),1.08)
    elif not _other and rival!="":
        var regular:=_cast.guest(rival)
        if regular.walking<.1:
            regular.react("nod" if n>=20 else "shrug",1.24)
    if n>=40:
        _cast.guest(Cast.HOST).react("clap",1.85)

func _flight_tick(dt: float,hero: Human) -> void:
    var h: Human=_cast.guest(thrower) if _other else hero
    var grip:=_hand(h)
    _flight.visible=clock>.13
    if clock<=LIFT or clock-dt<LIFT:
        _origin=grip-Vector3.BACK*.062
    var t:=clampf((clock-LIFT)/(LAND-LIFT),.0,1.)
    _flight.position=_origin.lerp(_goal,t)+Vector3.UP*(.217*t*(1.-t))
    if clock>=LAND and clock-dt<LAND:
        _land()
    if clock<FINISH:
        return
    if not _other and hits.size()<3:
        _aim()
    elif _other and hits.size()<(3 if exhibition else 6):
        _launch(true)
    elif not _other and rival!="":
        clock=.0
        phase=WAIT
    else:
        phase=DONE

func tick(dt: float,hero: Human) -> bool:
    clock+=dt
    match phase:
        ACROSS,DOWN:
            # Constant-speed sweeps, including at the bull. The final score
            # is determined by the two sampled axes, without a hidden roll.
            var sweep:=203.-406.*absf(fposmod(clock*.69,2.)-1.)
            if phase==ACROSS: cursor.x=sweep
            else: cursor.y=sweep
        THROW,OTHER:
            _flight_tick(dt,hero)
        WAIT:
            var pair:=rival==Cast.DOUBLE
            var opponent:=_cast.guest(Cast.RIGHT if pair else rival)
            var ready:=opponent.walking<.12 and opponent.spot().distance_to(Cast.LANE)<.24
            if pair:
                var kalle:=_cast.guest(Cast.LEFT)
                ready=ready and kalle.walking<.12 and kalle.spot().distance_to(Cast.SECOND)<.24
            if clock>.35 and ready:
                _launch(true)
            elif clock>6. and opponent.linger>1. and not exhibition:
                # The player can physically block the line. Let the regular
                # throw from there once they have stopped.
                _launch(true)
    return phase==DONE

func hint() -> String:
    match phase:
        ACROSS: return "1   Breite festlegen"
        DOWN: return "1   Höhe festlegen & werfen"
        WAIT: return "Beide an die Linie" if rival==Cast.DOUBLE else rival+" kommt an die Linie"
        OTHER: return thrower+" wirft"
    return "Dein Wurf"

func board_point(q: Vector2) -> Vector3:
    return Venue.DART_CENTER+Vector3(q.x,-q.y,.0)*SCALE

func _screen(q: Vector2,camera: Camera3D,rescale: Vector2) -> Vector2:
    return camera.unproject_position(to_global(board_point(q)))*rescale

## In the normal over-shoulder view the chalk lines live on the *actual*
## cork circle. A pan, wide lens or an awkward angle gets a little inset
## from the room's existing print atlas, with no second texture upload.
func draw(d,pad: bool) -> void:
    var camera: Camera3D=d.game.camera
    var rescale: Vector2=d.size/camera.get_viewport().get_visible_rect().size
    var r:=clampf(d.size.y*.151,73.,149.)
    var c:=Vector2(d.size.x*.959-r,d.size.y*.43)
    var px:=r/253.
    var local:=not camera.is_position_behind(centre)
    var live:=phase in [ACROSS,DOWN]
    if local:
        var projected:=_screen(Vector2.ZERO,camera,rescale)
        var span:=_screen(Vector2(253.,.0),camera,rescale).distance_to(projected)
        var inset:=Rect2(Vector2(8.,8.),d.size-Vector2(16.,16.)).grow(-span)
        local=span>maxf(74.,d.size.y*.12) and inset.has_point(projected)
    if not local and live and atlas:
        var top:=c-Vector2(r,r)
        var print_area:=Rect2(top,Vector2.ONE*2.*r)
        d.draw_rect(print_area.grow(4.),Color("0b1c20ee"))
        d.draw_texture_rect_region(atlas,print_area,PRINT)
        d.draw_arc(c,r-3.,.0,TAU,72,Color("eac988"),1.8,true)
    if live:
        for j in hits.size():
            var p:=_screen(hits[j],camera,rescale) if local else c+hits[j]*px
            d.draw_circle(p,5.,Color("0d171c"))
            d.draw_circle(p,3.55,d.AQUA)
        for axis: Vector2 in [Vector2.DOWN,Vector2.RIGHT]:
            if axis==Vector2.RIGHT and phase!=DOWN: continue
            var point:=cursor.slide(axis)
            var half:=sqrt(maxf(.0,205.*205.-point.length_squared()))
            var u:=point-axis*half
            var v:=point+axis*half
            var a:=_screen(u,camera,rescale) if local else c+u*px
            var b:=_screen(v,camera,rescale) if local else c+v*px
            d.draw_line(a,b,Color("071113"),4.,true)
            d.draw_line(a,b,d.AQUA if axis==Vector2.RIGHT or phase==ACROSS else d.AMBER,1.85,true)
        if phase==DOWN:
            var pos:=_screen(cursor,camera,rescale) if local else c+cursor*px
            d.draw_arc(pos,6.,.0,TAU,22,Color("0d171c"),4.,true)
            d.draw_arc(pos,6.,.0,TAU,22,d.AQUA,2.,true)
    var info:="DU   %d"%me
    if rival!="": info+="      %s   %d"%[rival.to_upper(),them]
    var y:=c.y+r+16.
    var dots: PackedStringArray=[]
    var from:=3 if phase in [WAIT,OTHER] else 0
    for j in range(from,from+3):
        dots.append(str(scores[j]) if scores.size()>j else "–")
    var scoreline: String="     ".join(dots)+"      ·      "+("X" if pad else "E")+"  Ende"
    var instruction:=hint()
    if pad and live: instruction="A"+instruction.substr(1)
    var lines:=[info,instruction,scoreline]
    var w:=229.
    for line in lines: w=maxf(w,d.width(line,16,true)+30.)
    var x:=minf(c.x-w*.5,d.size.x*.98-w)
    d.draw_rect(Rect2(x,y,w,91.),Color("0b1c20ee"))
    d.draw_rect(Rect2(x,y,w,2.),d.AMBER)
    for j in 3:
        var color: Color=[d.AMBER,d.AQUA,d.LIGHT][j]
        d.words(lines[j],Vector2(x+14.,y+25.+25.*j),16,color,true)
