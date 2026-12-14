extends Node3D
## Local fit for this estate's roof box and dashboard. Free/occupied
## state lives on the car, independent of the map and HUD visibility.
const Wagen=preload("res://verkehr/wagen.gd")
const GOLD:=Color("ffbf30")
const DARK:=Color("1a180f")
var cabin:=false
var glance:=.0
var _sign: StandardMaterial3D
var _letters: Array[Label3D]=[]
var _digits: Label3D
var _dome: OmniLight3D
var _panel: Node3D
var _speed: Label3D
var _gear: Label3D
var _road: Label3D
var _needle: Node3D
var _meter: Node3D
var _font: Font
var _active:=false
var _look:=.0
var _lamp:=false
var _orbit:=.0
var _ready_view:=false
var _goodbye:=.0

func _box(parent: Node3D,pos: Vector3,size: Vector3,paint: StandardMaterial3D) -> void:
    var mesh:=BoxMesh.new()
    mesh.size=size
    mesh.material=paint
    var piece:=MeshInstance3D.new()
    piece.mesh=mesh
    piece.position=pos
    piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(piece)

func _ink(color: Color) -> StandardMaterial3D:
    var paint:=StandardMaterial3D.new()
    paint.albedo_color=color
    paint.roughness=.49
    return paint

func _type(parent: Node3D,pos: Vector3,yaw: float,copy: String,tint: Color,pixel: float) -> Label3D:
    var strip:=Label3D.new()
    strip.font=_font
    strip.font_size=64
    strip.pixel_size=pixel
    strip.modulate=tint
    strip.outline_size=0
    strip.text=copy
    strip.double_sided=false
    strip.position=pos
    strip.rotation.y=yaw
    strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(strip)
    return strip

func _build() -> void:
    _sign=_ink(GOLD)
    _sign.emission_enabled=true
    _sign.emission=GOLD
    _sign.emission_energy_multiplier=1.28
    _lamp=true
    _box(self,Vector3(.0,1.591,-.19),Vector3(.435,.128,.203),_sign)
    for side: float in [-1.,1.]:
        var a:=.0 if side>.0 else PI
        _letters.append(_type(self,Vector3(.0,1.591,-.19+side*.104),a,"TAXI",DARK,.00213))
    # The rear passenger doors are fixed on this mesh. Keep the seal
    # off the front hinges so it never floats across an open doorway.
    var navy:=_ink(Color("163236"))
    var ochre:=_ink(Color("e6a739"))
    for side: float in [-1.,1.]:
        _box(self,Vector3(side*.941,.653,-.558),Vector3(.007,.122,.595),navy)
        _box(self,Vector3(side*.945,.579,-.558),Vector3(.006,.019,.595),ochre)
        _type(self,Vector3(side*.949,.654,-.558),PI*.5*side,"FUNK  069",Color("fff0ba"),.00162)
    _meter=Node3D.new()
    add_child(_meter)
    _meter.position=Vector3(-.036,1.038,.896)
    _meter.rotation=Vector3(.129,-.36,.0)
    var black:=_ink(Color("161819"))
    var rim:=_ink(Color("443f35"))
    _box(_meter,Vector3.ZERO,Vector3(.244,.081,.069),black)
    _box(_meter,Vector3(.0,.0,-.035),Vector3(.238,.077,.003),rim)
    _box(_meter,Vector3(.0,.0,-.037),Vector3(.232,.07,.003),black)
    var amber:=_ink(GOLD)
    amber.emission_enabled=true
    amber.emission=GOLD
    _box(_meter,Vector3(-.092,.0,-.041),Vector3(.019,.017,.007),amber)
    _digits=_type(_meter,Vector3(.015,.001,-.041),PI,"FREI",Color("ffb14e"),.00072)
    _cluster(black,rim,amber)
    _dome=OmniLight3D.new()
    _dome.position=Vector3(.0,1.274,.523)
    _dome.light_color=Color("ffdaaa")
    _dome.light_energy=.0
    _dome.omni_range=1.53
    _dome.omni_attenuation=1.35
    _dome.light_specular=.18
    _dome.light_cull_mask=(1<<15)|(1<<10)|(1<<11)
    add_child(_dome)
    _ready_view=true

# Keep the estate's steering wheel and moving hands. Complete the blank
# rear of the dashboard, visible only from the actual driving position.
func _cluster(black: StandardMaterial3D,rim: StandardMaterial3D,amber: StandardMaterial3D) -> void:
    _panel=Node3D.new()
    add_child(_panel)
    _panel.position=Vector3(.0,.957,.876)
    _panel.rotation.x=.114
    _box(_panel,Vector3(.0,-.077,.098),Vector3(1.69,.195,.208),black)
    _box(_panel,Vector3(.0,.008,.033),Vector3(1.58,.018,.036),rim)
    _box(_panel,Vector3(.405,.02,-.042),Vector3(.386,.117,.086),black)
    _box(_panel,Vector3(.405,.04,-.086),Vector3(.366,.081,.009),rim)
    var panel:=_ink(Color("121c21"))
    panel.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    _box(_panel,Vector3(.405,.04,-.091),Vector3(.359,.075,.007),panel)
    _speed=_type(_panel,Vector3(.39,.042,-.097),PI,"0",Color("a3e6dc"),.00084)
    _type(_panel,Vector3(.303,.042,-.097),PI,"km/h",Color("a3b9c9"),.00032)
    _gear=_type(_panel,Vector3(.517,.042,-.097),PI,"D",GOLD,.00053)
    _needle=Node3D.new()
    _panel.add_child(_needle)
    _needle.position=Vector3(.574,.014,-.097)
    _box(_needle,Vector3(-.146,.0,.0),Vector3(.292,.004,.002),amber)
    # Radio fascia, service number and a short in-car route repeater.
    _box(_panel,Vector3(.0,-.127,-.093),Vector3(.261,.156,.064),black)
    _box(_panel,Vector3(.0,-.113,-.128),Vector3(.247,.085,.008),panel)
    _road=_type(_panel,Vector3(.0,-.111,-.133),PI,"WAGEN 69",Color("91dccc"),.00033)
    _type(_panel,Vector3(-.462,-.039,-.013),PI,"FRANKFURT    069",Color("cfb995"),.00039)

func _flag(free: bool) -> void:
    if free==_lamp: return
    _lamp=free
    _sign.albedo_color=GOLD if free else DARK
    _sign.emission_energy_multiplier=1.28 if free else .0
    for letter in _letters: letter.modulate=DARK if free else GOLD

func leave(game) -> void:
    if _active:
        game.camera.set_cull_mask_value(11,true)
    _active=false
    cabin=false
    glance=.0
    _look=.0
    _orbit=.0
    _goodbye=.0

func tick(dt: float,s) -> void:
    var car: Wagen=s.car
    var game=s.game
    if not _ready_view:
        _font=game.hud.bold
        _build()
    visible=true
    var tilt:=Basis(Vector3.RIGHT,car.dip)*Basis(Vector3.BACK,car.lean)
    var axle:=Vector3.UP*car.radius
    global_transform=car.pose*Transform3D(tilt,axle-tilt*axle)
    var occupied: bool=s.state in [s.BOARD,s.RIDE,s.EXIT,s.PICKUP]
    _flag(not occupied)
    var door: bool=s.state in [s.BOARD,s.EXIT] or car.doors.x>.0
    _dome.light_energy=lerpf(_dome.light_energy,.63 if door else (.165 if occupied else .0),1.-exp(-dt*7.))
    _meter.visible=car.controlled
    _panel.visible=false
    var text: String=game.euro(s.meter.fare) if s.meter else ("RUF" if occupied else "FREI")
    if _digits.text!=text: _digits.text=text
    if not s._seated() or not s._enabled(): return
    var camera: Camera3D=game.camera
    var focus: bool=game.camera.focus_weight>.05 or game.streit.selected!=game.streit.HANDS
    if focus:
        leave(game)
        return
    glance=maxf(.0,glance-dt)
    _look=lerpf(_look,1. if glance>.23 else .0,1.-exp(-dt*10.))
    var inside:=cabin or glance>.0
    _panel.visible=inside
    if inside:
        var km:=roundi(absf(car.speed)*3.6)
        var guide: String=game.nav.drive.hint() if s._owns() else game.funk.station_name()
        var line:=guide.left(19) if not guide.is_empty() else "WAGEN 69"
        var gear: String="R" if car.speed<-.02 else ("D" if car.speed>.02 else "P")
        if _gear.text!=gear: _gear.text=gear
        if _speed.text!=str(km): _speed.text=str(km)
        if _road.text!=line: _road.text=line
        _needle.scale.x=clampf(km/110.,.01,1.)
    if inside:
        if not _active: camera.reset_physics_interpolation()
        var manual: float=game.camera._turn_input
        var yaw: float=clampf(angle_difference(car.yaw,game.camera.yaw),-1.6,1.35) if manual>.0 else .0
        var pitch: float=clampf(game.camera.pitch,-.50,.38) if manual>.0 else -.139
        # The driver's head mesh is on layer 11. Leave the hands and
        # torso on layer 12, including the original wheel IK.
        camera.set_cull_mask_value(11,false)
        camera.set_cull_mask_value(12,true)
        var eye:=Vector3(.382,1.222,.311)
        eye.y+=.023 if game.player.subject=="kaan" else .0
        var speed:=smoothstep(3.,25.,absf(car.speed))
        eye+=Vector3(-.028*car.lean,.0,-.0045*car.acceleration)*game.camera.movement_amount
        var dir:=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
        if _look>.001 and s.guest.actor:
            var other: Vector3=global_transform.affine_inverse()*s.guest.actor.eyes_world()
            var see:=eye.direction_to(other-Vector3.UP*.076)
            dir=dir.slerp(see,_look).normalized()
        var origin:=global_transform*eye
        camera.look_at_from_position(origin,origin+global_basis*dir,global_basis.y)
        camera.fov=lerpf(72.5+speed*3.,59.,_look)
    elif _active:
        camera.set_cull_mask_value(11,true)
        camera.reset_physics_interpolation()
    _active=inside
    # Short, collision-limited move to the open side. Only when parked
    # and hands off the mouse. Pull off immediately when driving away.
    var frame:=.0
    if door and not inside and game.camera._turn_input<=.0:
        var at: float=s.guest.clock
        if s.state==s.BOARD:
            frame=smoothstep(.0,.58,s.clock)*(1.-smoothstep(.74,1.27,at) if s.guest._started else 1.)
        elif s.state==s.EXIT and not s.rendezvous.person:
            frame=.70*smoothstep(.0,.54,at)*(1.-smoothstep(.74,1.25,at))
    _orbit=frame*game.camera.movement_amount*(1.-smoothstep(.1,.8,absf(car.speed)))
    if _orbit>.001:
        var base:=car.position+Vector3.UP*1.48
        var focus_at:=base.lerp(car.position-car.left*.84+Vector3.UP*1.07,_orbit)
        var original:=camera.global_position-base
        var arc:=original.rotated(Vector3.UP,1.47*_orbit)
        var back:=arc.normalized()*lerpf(arc.length(),4.3,_orbit)
        var distance: float=game.camera._clearance(focus_at,focus_at+back)
        if distance<1.6: return
        var pos:=focus_at+back.normalized()*minf(distance-.06,back.length())
        camera.look_at_from_position(pos,focus_at)
    # Stay with the cab, but put the waiting friend over its shoulder
    # while the rider walks to them. Mouse input releases the shot.
    var watch: bool=s.state==s.PAID and s.rendezvous.person!=null and s.guest.actor!=null
    if watch and game.camera._turn_input<=.0 and absf(car.speed)<.13 and not inside:
        var friend: Vector3=s.rendezvous.point
        var local:=car.pose.affine_inverse()*friend
        if absf(local.x)>2. and local.z> -2. and local.length()<21.:
            _goodbye=smoothstep(.0,2.1,s.clock)*(1.-smoothstep(4.4,5.95,s.clock))*game.camera.movement_amount
            var start:=car.position+Vector3.UP*1.48
            var heading:=camera.global_position-start
            var swing:=heading.rotated(Vector3.UP,signf(local.x)*1.10*_goodbye)
            var room: float=game.camera._clearance(start,start+swing)
            if room>2.65:
                var origin:=start+swing.normalized()*minf(room-.07,swing.length())
                var mid:=start.lerp(friend+Vector3.UP*1.19,_goodbye*.23)
                camera.look_at_from_position(origin,mid)
