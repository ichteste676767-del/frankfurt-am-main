extends Node3D
## Prices in cents, including both Schoppen and both beers on the chalkboard.
## One pending order. Only the final, explicitly priced option debits cash.
const Glass=preload("res://play/gleis_glas.gd")
const Hand=preload("res://play/gleis_griff.gd")
const Human=preload("res://humans/human.gd")
const Cast=preload("res://play/gleis_leute.gd")
const Evening=preload("res://play/gleis_abend.gd")
const Music=preload("res://play/gleis_musik.gd")
const Venue=preload("res://kneipe/kneipe.gd")
const MENU:={
    "apfel":["Ebbelwoi",300,"db8f23","Ein Geripptes. Das Muster ist für die fettigen Finger."],
    "sauer":["Sauergespritzt",300,"efb84c","Sauer macht lustig. Mein Ex macht das Gegenteil."],
    "pils":["Pils",450,"e29a37","Das Pils ist kalt. Die Antwort vom Vermieter auch."],
    "hell":["Helles",450,"f5c364","Ein Helles. Strom dafür ist im Preis schon drin."],
    "limo":["Limo",300,"f3c245","Die ist hausgemacht. Im Haus von meinem Bruder."],
    "kurz":["Kurzer",250,"d48b5e","Das Glas krieg ich wieder. Den Rest kannste behalten."],
    "kaese":["Handkäs mit Musik",600,"ffda84","Den Kuss besser vorher. Die Zwiebeln bleiben."]
}
const PAGES:={"beer":["apfel","sauer","pils","hell"],"food":["limo","kurz","kaese"],"round":["apfel","pils","limo"]}
const EXTRA:=600 # Kalle takes a Sauergespritzter. Rita chooses lemonade.
const MAT:=Vector3(.031,Venue.FLOOR+1.114,-8.566)
var game
var cast: Cast
var fx: Music
var glass: Glass
var board: Node3D
var serving: Node3D
var item:=""
var group:=false
var clock:=-1.
var deadline:=.0
var height:=.0
var customer:=""
var consumed:=false
var handover:=.0
var _mat:=MAT
var _offer:=Hand.new()
var _take:=Hand.new()
var _snack: MeshInstance3D
var _mesh: SurfaceTool
var _seat:=false

func setup(app,room: Venue,people: Cast,music: Music) -> void:
    game=app
    cast=people
    fx=music
    global_transform=room.global_transform

func offers(page: String,book: Evening) -> void:
    var list: Array=[]
    var round_: bool=page=="round"
    for code: String in PAGES[page]:
        var row: Array=MENU[code]
        var total: int=row[1]+(EXTRA if round_ else 0)
        list.append([row[0]+"   "+game.euro(total),("three_" if round_ else "one_")+code,total])
    if list.size()<4: list.append(["Zurück","bar"])
    var line: String="Kalle nimmt sauer, Rita Limo. Und du? Preis für alle drei." if round_ else "Was darf’s sein?   ·   "+game.euro(game.cash)+" dabei"
    var heading: String={"beer":"SCHOPPEN & BIER","food":"LIMO, KURZER & ESSEN","round":"RUNDE FÜR DREI"}[page]
    book._say(Cast.HOST,line,list,"talk",heading)

func _piece(mesh: PrimitiveMesh,tint: String,at: Vector3,scale_: Vector3,turn:=.0) -> void:
    var pose:=Basis(Vector3.UP,turn)*Basis.from_scale(scale_)
    var normal:=pose.inverse().transposed()
    var arrays:=mesh.get_mesh_arrays()
    var shade:=Color(tint).srgb_to_linear()
    for j in arrays[Mesh.ARRAY_INDEX]:
        _mesh.set_color(shade)
        _mesh.set_normal((normal*arrays[Mesh.ARRAY_NORMAL][j]).normalized())
        _mesh.add_vertex(at+pose*arrays[Mesh.ARRAY_VERTEX][j])

func _meal() -> void:
    if board: return
    var tray:=MeshInstance3D.new()
    board=tray
    add_child(board)
    _mesh=SurfaceTool.new()
    _mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    _piece(CylinderMesh.new(),"63301d",Vector3(.0,.009,.0),Vector3(.159,.009,.115))
    _piece(CylinderMesh.new(),"bd7644",Vector3(.0,.018,.0),Vector3(.151,.003,.106))
    for i in 2:
        _piece(SphereMesh.new(),"ffcf69",Vector3(-.059+.067*i,.039,.004),Vector3(.077,.042,.08))
        _piece(BoxMesh.new(),"af5c2c",Vector3(.094,.026+.013*i,-.005),Vector3(.068,.015,.119),.18+.31*i)
        _piece(BoxMesh.new(),"deac6e",Vector3(.094,.035+.013*i,-.005),Vector3(.062,.002,.107),.18+.31*i)
    for i in 10:
        var ring:=TorusMesh.new()
        ring.rings=14
        ring.ring_segments=5
        _piece(ring,"ffe5de" if i%2 else "ac4062",Vector3(-.062+.069*(i%2)+.018*cos(1.7*i),.062+.003*(i%4),.027*sin(i*1.6)),Vector3(.018,.007,.012),1.3*i)
    var wood:=StandardMaterial3D.new()
    wood.vertex_color_use_as_albedo=true
    wood.roughness=.57
    _mesh.set_material(wood)
    tray.mesh=_mesh.commit()
    tray.layers=1<<15
    _mesh=null
    _snack=MeshInstance3D.new()
    var bite:=SphereMesh.new()
    bite.radial_segments=12
    bite.rings=5
    bite.radius=.017
    bite.height=.023
    var rind:=StandardMaterial3D.new()
    rind.albedo_color=Color("f6bd63")
    bite.material=rind
    _snack.mesh=bite
    _snack.layers=1<<15
    add_child(_snack)
    _snack.hide()
    board.hide()

func order(code: String,book: Evening) -> bool:
    if clock>=.0 or game.player.social_lock>.0: return false
    var free:=code=="free"
    if free and (book.plate or not book.unlocked()): return false
    group=code.begins_with("three_")
    item="kaese" if free else code.get_slice("_",1)
    if not MENU.has(item): return false
    var row: Array=MENU[item]
    var price: int=0 if free else row[1]+(EXTRA if group else 0)
    if game.cash<price:
        book.line="Dir fehlen "+game.euro(price-game.cash)+". Willst du was anderes?"
        book.pose="shrug"
        return false
    if free:
        book.plate=true
        game.hud.notice("Handkäs aufs Haus  ·  Stammdeckel",2.5)
    else:
        game.earn(-price,"Runde für drei" if group else row[0])
    if group: book.rounds+=1
    book.served+=1
    customer=game.player.subject
    consumed=false
    clock=.0
    var staff:=cast.guest(Cast.HOST)
    _seat=game.player.state=="seat"
    _mat=Vector3(-2.692,MAT.y,MAT.z) if _seat else MAT
    handover=clampf(.73+absf(staff.position.x-_mat.x)*.91,.83,3.8)
    deadline=handover+2.35
    staff.react("talk",handover+.9,.76)
    if item=="kaese":
        _meal()
        serving=board
        height=.0
    else:
        if not glass:
            glass=Glass.new()
            add_child(glass)
        glass.reset()
        glass.liquid.albedo_color=Color(row[2])
        glass.kind(item)
        serving=glass
        height=.057*glass.scale.y
    serving.position=_mat+Vector3(.0,height,-.58)
    serving.hide()
    return true

func cancel() -> void:
    if glass: glass.reset()
    if board: board.hide()
    if _snack: _snack.hide()
    clock=-1.
    item=""

func _drink() -> void:
    consumed=true
    var host:=cast.guest(Cast.HOST)
    var line: String=MENU[item][3]
    if group:
        cast.toast()
        line="Einmal sauer, einmal Limo. Auf die, die noch kommen!"
    fx.sound("prost" if item!="kaese" else "taste",to_global(_mat))
    game.player.stamina=1.
    if item=="kaese":
        game.ordnung.health=mini(100,game.ordnung.health+18)
        game.player.play_event("eat",.093,.21)
    else:
        if game.player.state=="foot":
            game.player.play_event("drink",.093,.21)
            glass.serve(Color(MENU[item][2]))
    host.react("talk2",2.8,2.35)
    game.hud.caption(Cast.HOST,line,3.8)

func _deliver(staff: Human) -> void:
    var t:=clock-handover
    var push:=smoothstep(-.56,-.03,t)
    var weight:=smoothstep(-.78,-.42,t)*(1.-smoothstep(-.20,.27,t))
    # A short slide travels the last part of the counter beyond arm's reach.
    var start:=Vector3(staff.position.x-.142,_mat.y+height,-9.173)
    var place:=start.lerp(_mat+Vector3.UP*height,push)
    var touch:=place+Vector3(.0,.018,-.044)
    var arm:=staff.to_local(to_global(touch))
    if weight>.0:
        _offer.reach(staff,arm,weight)
    if not consumed:
        serving.position=place
        serving.visible=t>-.58

func _bite_or_sip(h: Human) -> void:
    var t:=clock-handover
    var food:=item=="kaese"
    var pick:=Vector3(-.04,.074,.025) if food else Vector3(.0,height,.0)
    var start:=h.to_local(to_global(_mat+pick))
    var mouth:=h.joint_local("Head").origin+Vector3(-.022,.032,.106)
    var ease:=smoothstep(.0,.42,t)*(1.-smoothstep(1.71,2.24,t))
    var rise:=smoothstep(.42,1.08,t)*(1.-smoothstep(1.39,1.83,t))
    var tilt:=(.7 if not food else .0)*smoothstep(.87,1.24,t)*(1.-smoothstep(1.38,1.7,t))
    var turn:=Basis(Vector3.RIGHT,-tilt)
    var target:=mouth if food else mouth-turn*Vector3(.0,height,-.032)
    var requested:=start.lerp(target,rise)+Vector3.BACK*(.057*sin(PI*rise))
    var grip:=_take.reach(h,requested,ease)
    if food:
        _snack.visible=t>.38 and t<1.17
        _snack.global_position=h.to_global(grip)
    else:
        var anchor:=start.lerp(grip,smoothstep(.33,.51,t)*(1.-smoothstep(1.65,1.85,t)))
        glass.global_transform=h.global_transform*Transform3D(turn.scaled(Vector3.ONE*glass.size_factor),anchor)

func tick(dt: float,inside: bool) -> void:
    if clock<.0: return
    clock+=dt
    var p=game.player
    if not inside or clock>deadline or p.subject!=customer or p.state not in ["foot","seat"] or _seat!=(p.state=="seat"):
        cancel()
        return
    if clock<handover+.31:
        _deliver(cast.guest(Cast.HOST))
    if not consumed and clock>=handover:
        _drink()
    if consumed:
        if p.state=="foot":
            if p.avatar.clip not in ["drink","eat"] or p._intent.length_squared()>.04:
                cancel()
                return
            p.social_lock=.077
        if item=="kaese" or _seat:
            _bite_or_sip(p.avatar)
        else:
            glass.advance(dt,p.avatar)
