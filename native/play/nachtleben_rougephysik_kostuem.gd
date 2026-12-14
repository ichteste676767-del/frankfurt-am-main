extends RefCounted
## Eine eigene Variante des Revue-Materials. Atlas, Deckkraft und Hautfarben
## stammen vollständig aus der vorhandenen, angezogenen Bühnenfigur.
const Satin=preload("res://club/revue.gdshader")
const RISE:=[.054,.063,.0,.057]
static var fabric: Shader

# Nur die äußeren Beinbögen anheben. Die geschlossene Mitte und Rückseite
# bleiben stehen, selbst an der höchsten Stelle bleiben 54 mm Stoff.
const CUT:="""
    float side_arc=smoothstep(.081,.168,x)*smoothstep(-.067,.009,z);
    lower-=min(hem_rise*side_arc,max(.0,lower-upper-.054));
    if(cut==3){
        float stocking_top=y-.752-.017*cos(33.*x);
        float leg=smoothstep(-.003,.003,stocking_top)*(1.-smoothstep(.895,.91,y));
        color=mix(color,photo*vec3(.94,.89,.86),leg);
    }
    """

# Alle Linien folgen den Schnittkoordinaten, auch bei einer tiefen Beuge.
const TRIM:="""
    float ribbon=.0,clasp=.0;
    if(cut==0 && rest.x>.0){
        float band=y-.748-.046*smoothstep(.033,.198,x)-.005*cos(z*32.);
        ribbon=piping(band,.009);
        clasp=max(piping(abs(band)-.008,.0014),
            piping(abs(band)+.74*abs(x-.109)-.013,.002)*step(.0,z));
    }else if(cut==1){
        float strap=lower+.023*side_arc;
        ribbon=piping(strap,.0045)*side_arc;
        clasp=piping(abs(strap)+abs(x-.155)-.009,.0018)*step(.0,z);
    }else if(cut==2){
        float waist=y-1.033-.061*smoothstep(.026,.166,x);
        ribbon=max(piping(waist,.005),piping(waist-.017,.003));
        clasp=max(piping(waist+.006,.0015),
            piping(abs(waist-.008)+x-.018,.002)*step(.0,z));
    }else if(cut==3){
        float suspender=x-.121-.177*(y-.746);
        ribbon=piping(suspender,.007)*smoothstep(.735,.755,y)*
            smoothstep(.01,.055,z)*(1.-step(.0,lower));
        clasp=piping(abs(y-.795)+.9*abs(suspender)-.011,.0017)*step(.04,z);
    }
    vec3 band_silk=cut==3?vec3(.013,.006,.014):silk.rgb*(.43+.21*edge);
    color=mix(color,band_silk,ribbon);
    thread=max(thread,clasp);
    gloss=max(gloss,ribbon*.82);
    """

static func _variant() -> Shader:
    # Beleuchtung und Nähte kommen weiterhin aus dem Bühnenmaterial. Bei
    # geänderter Vorlage lieber den vollständigen Originalschnitt behalten.
    var code:=Satin.code
    for token: String in ["uniform int cut;","float shorts=","float luma="]:
        if code.count(token)!=1:
            push_warning("Rouge · geänderter Schnitt, Bühnenkostüm bleibt erhalten.")
            return Satin
    var shader:=Shader.new()
    shader.code=code.replace("uniform int cut;","uniform int cut;\nuniform float hem_rise;") \
        .replace("float shorts=",CUT+"float shorts=").replace("float luma=",TRIM+"float luma=")
    for uniform in shader.get_shader_uniform_list():
        if uniform.name=="hem_rise":
            return shader
    push_warning("Rouge · Material nicht verfügbar, Bühnenkostüm bleibt erhalten.")
    return Satin

static func dress(dancer,solo: bool) -> void:
    var item: MeshInstance3D=dancer.elements[0]
    var base: ShaderMaterial=item.get_active_material(0)
    var index: int=base.get_shader_parameter("cut")
    if fabric==null:
        fabric=_variant()
    if base.shader==Satin and fabric!=Satin:
        var cloth:=ShaderMaterial.new()
        cloth.shader=fabric
        for key: String in ["atlas","silk","cut"]:
            cloth.set_shader_parameter(key,base.get_shader_parameter(key))
        cloth.set_shader_parameter("hem_rise",RISE[index]*(1. if solo else .73))
        item.material_override=cloth
