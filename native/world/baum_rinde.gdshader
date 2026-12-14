shader_type spatial;
// Die Ringe des Stamms und der Äste besitzen eine Außenseite. Die
// Blattfächer und der separate Schatten bleiben dagegen beidseitig.
render_mode world_vertex_coords, cull_back, diffuse_burley, specular_schlick_ggx;
// BAUM_WIND
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mature : source_color, filter_linear_mipmap, repeat_enable;
uniform bool plane = false;
uniform float gain = 1.;
varying vec3 place;
varying flat float seed;
varying vec4 street_light;

void vertex(){
    seed=tree_seed(MODEL_MATRIX[3].xz);
    place=VERTEX;
    VERTEX=bend(VERTEX,MODEL_MATRIX[3].xz);
    // Das Raster der indirekten Beleuchtung ist deutlich gröber als
    // die Rinde. Nur die räumliche Belichtung am Stamm interpolieren.
    street_light=vec4(0.);
    float reach=1.-smoothstep(16.,32.,distance(place,MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
    if(reach>0.){
        vec3 n=normalize(NORMAL);
        street_light=ffm_irradiance(place+n*.37,n);
        street_light.a*=reach;
    }
}

void fragment(){
    vec2 uv=UV+vec2(seed,.712*seed);
    // Astlänge und Startwinkel stammen aus derselben Parametrisierung
    // in baum-wuchs.mjs. Am Ansatz wächst der Ast aus dem Halbschatten
    // des Kragens. Astnarben nutzen eine eigene positive V-Insel.
    float collar=1.-smoothstep(.067,.294,abs(UV.y+.12*(UV.x-.5)));
    collar*=smoothstep(1.05,2.44,place.y);
    vec3 c=texture(bark,uv).rgb;
    float foot=1.-smoothstep(.07,.49,place.y);
    float lower=1.-smoothstep(.24,4.7+seed,place.y);
    vec3 n=normalize(NORMAL);
    vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
    vec2 px=dFdx(uv),py=dFdy(uv);
    vec3 tx=cross(dy,n),ty=cross(n,dx);
    vec3 T=tx*px.x+ty*py.x,B=tx*px.y+ty*py.y;
    float strength=inversesqrt(max(1.e-24,max(dot(T,T),dot(B,B))));
    vec2 bump=texture(bark_normal,uv).rg*2.-1.;
    if(plane){
        // Am alten Stamm ist die Schuppenborke dunkler und furchiger als
        // an den jungen Ästen. Die Hell-Dunkel-Grenze folgt der Borke.
        // Der lokale Scan besitzt oben und unten unterschiedliche
        // Helligkeiten. Den Übergang mit einem versetzten Ausschnitt
        // der gleichen Borke überlagern und seitlich aufbrechen.
        float boundary=abs(fract(uv.y+.5)-.5);
        float seam=1.-smoothstep(.008,.127+.037*sin(uv.x*21.),boundary);
        c=mix(c,texture(bark,uv+vec2(.39,.55)).rgb,seam);
        vec3 old=texture(mature,uv*vec2(.5,.91)+vec2(.37,.2)).rgb;
        // An der Platane schält sich die graue Rinde in unregelmäßigen
        // Platten. Lichtes Holz tritt besonders an den jüngeren Ästen
        // hervor. Der zweite, gröbere Scan unterbricht die Wiederholung.
        float cut=.343+.215*lower+.086*(seed-.5);
        float shape=c.g+.84*old.g;
        float filter_width=min(.132,.73*fwidth(shape));
        float peeled=smoothstep(cut-.026-filter_width,cut+.048+filter_width,shape);
        vec3 exposed=mix(vec3(.526,.442,.34),c*vec3(1.06,.963,.934),.67);
        vec3 shell=old*vec3(1.25,1.21,1.155)+c*vec3(.23,.218,.173);
        c=mix(shell,exposed*(1.-.41*lower),.109+.867*peeled);
        // Die schmale Abbruchkante bleibt auch im flachen Blickwinkel
        // ruhig und läuft im nächsten Mip in die Borke zurück.
        c*=1.-.54*peeled*(1.-peeled)*(1.-filter_width*7.5);
    }
    vec3 face=normalize(n+strength*(T*bump.x-B*bump.y)*mix(.44,.881,lower));
    vec3 wn=(INV_VIEW_MATRIX*vec4(face,0.)).xyz;
    float shade=clamp(.57+.43*wn.z+.11*sin(place.x*9.+place.y*5.3),0.,1.);
    float moss=lower*smoothstep(.35,.91,shade)*(1.-smoothstep(.088,.326,c.r))*.32;
    float wet=rain*(.71+.29*lower);
    c*=mix(vec3(1.),vec3(.67,.902,.544),moss);
    c*=gain*(.83+.24*seed)*(1.-.42*foot-.135*lower)*(1.-.258*wet);
    c*=1.-collar*(.18+.26*(1.-smoothstep(.11,.23,c.g)));
    ALBEDO=c*COLOR.rgb;
    NORMAL=face;
    ROUGHNESS=clamp(.882-.273*wet+.08*bump.x,.46,.98);
    SPECULAR=.182+.111*wet;
    AO=.76+.24*smoothstep(.0,.72,place.y);
    IRRADIANCE=street_light;
}
