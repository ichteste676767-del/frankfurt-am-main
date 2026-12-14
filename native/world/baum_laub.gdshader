shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert, specular_schlick_ggx;
// BAUM_WIND
#include "res://fx/lichtraum.gdshaderinc"
// Zweigfächer überlagern sich in vielen Richtungen. Eine trilineare Probe
// erhält die weichen Mip-Übergänge auch an den fast kantenparallelen Spitzen.
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform bool fallen = false;
uniform float coverage = .376;
uniform float gain = 1.;
uniform vec4 leaf_sun=vec4(0.);
uniform vec2 morph_unit=vec2(0.);
#ifdef BAUM_WECHSEL
uniform bool outer=false;
uniform vec3 standpoint;
#endif
varying vec3 soft_normal;
varying vec4 canopy;
varying vec4 street_light;

void vertex(){
    vec2 origin=MODEL_MATRIX[3].xz;
    vec3 eye=MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
    float seed=tree_seed(origin);
    vec3 n=NORMAL;
    float flex=COLOR.a;
    float sheltered=1.-smoothstep(.31,.82,COLOR.g);
    COLOR.rgb*=mix(vec3(.848,.918,1.161),vec3(1.103,1.047,.941),seed)*gain;
    COLOR.a=1.;
#ifdef BAUM_WECHSEL
    // Jede Vierergruppe bildet genau einen Fächer. Die feste Folge
    // verteilt den Austausch über den ganzen Baum, unabhängig von Blick,
    // Schattenkaskade und Fahrtrichtung. Keine Muster im Bildschirmraum.
    float width=clamp(.5*(length(MODEL_MATRIX[0].xyz)+length(MODEL_MATRIX[1].xyz)),.75,1.25);
    float phase=clamp((distance(standpoint,MODEL_MATRIX[3].xyz)/width-32.5)/7.75,0.,1.);
    float begin=.83*fract(float(VERTEX_ID>>2)*.618034+seed);
    float change=smoothstep(begin,begin+.17,phase);
    COLOR.a=outer?change:1.-change;
    if(COLOR.a<.42){
        VERTEX=MODEL_MATRIX[3].xyz;
        flex=0.;
    }
#endif
    if(morph_unit.x>0.){
        // Der CPU-Wechsel bei 13 * Größe prüft nur alle 1,1 Meter.
        // Bis zur inneren Grenze bereits den Folgezustand erreichen.
        float size=clamp(.5*(length(MODEL_MATRIX[0].xyz)+length(MODEL_MATRIX[1].xyz)),.75,1.25);
        float phase=smoothstep(8.15*size,13.*size-1.18,distance(eye,MODEL_MATRIX[3].xyz));
        float shift=mix(phase*morph_unit.x,phase*phase*morph_unit.y,CUSTOM0.w);
        VERTEX+=mat3(MODEL_MATRIX)*((CUSTOM0.xyz*255.-128.)*shift);
        flex*=1.-CUSTOM0.w*phase;
        COLOR.a-=CUSTOM0.w*smoothstep(.79,.995,phase);
    }
    float dist=distance(eye,VERTEX);
    float level=smoothstep(16.,116.,dist);
    float range=smoothstep(8.,26.,dist);
    float transmitted=0.;
    street_light=vec4(0.);
    if(!fallen){
        float gust;
        VERTEX=bend_with_gust(VERTEX,origin,gust);
        transmitted=tree_transmission(VERTEX-eye,leaf_sun);
        // Die Triebe folgen dem Windfeld am Ast. An der Blattspitze
        // verdreht sich die Fläche, bevor sie wieder zurückfedert. Das
        // feine Zittern läuft vor dem Übergang zum Fernlaub weich aus.
        if(dist<36.){
            float phase=dot(VERTEX-MODEL_MATRIX[3].xyz,vec3(2.79,1.82,1.15))+seed*6.28;
            float ripple=sin(phase+TIME*(2.97+.54*rain));
            float tip=sin(phase*1.93+TIME*(5.32+.92*rain));
            float response=flex*smoothstep(.08,1.3,VERTEX.y)*(1.-smoothstep(10.,36.,dist));
            // Bei Windstille nur die äußersten Spitzen bewegen. Das
            // kräftige Flattern wandert mit der Böe von Krone zu Krone.
            response*=(1.-.34*sheltered)*(.48+.58*clamp(gust,0.,1.24));
            float twist=response*(ripple+(.49-.36*range)*tip);
            float flick=(.008+.015*rain)*twist;
            VERTEX.xz+=wind_dir*flick+n.xz*(response*tip*(.004+.005*rain));
            VERTEX.y+=(.71*response*tip-.34*twist)*(.012+.014*rain);
            n.xz+=wind_dir*((.097+.081*rain)*twist);
        }
        // Am Gehweg trifft das Licht von Schaufenstern und hellen Fassaden
        // die Unterseite der Krone. Die grobe Raumprobe pro Zweig genügt.
        if(dist<30.){
            vec3 wn=normalize(n);
            street_light=ffm_irradiance(VERTEX+wn*.31,wn);
            street_light.a*=(.73+.24*(1.-daylight))*(1.-smoothstep(15.,30.,dist));
        }
    }
    canopy=vec4(level,sheltered,transmitted,range);
    // Blattgruppen behalten ihre Volumennormale auf beiden Seiten.
    soft_normal=mat3(VIEW_MATRIX)*n;
}

void fragment(){
    // Den Filter an den feinen Adern in der Nähe schmal halten. Bereits
    // in der nächsten Baumreihe teilen sich mehrere Blätter einen Pixel.
    // Dort einen breiteren Ausschnitt verwenden, bevor die Maske greift.
    float level=canopy.x;
    vec4 leaf=texture(leaves,UV,-.48+.79*canopy.w-.21*level);
    vec3 n=normalize(soft_normal+vec3(.00001));
    vec3 c=leaf.rgb*COLOR.rgb;
    float wet=rain*.91;
    if(fallen){
        c*=.81-.22*wet;
        ROUGHNESS=.836-.22*wet;
        SPECULAR=.125+.08*wet;
    }else{
        // Unter dem Kronendach kühler, in den durchscheinenden Blattadern
        // mehr Gelb. Die Lichtquelle und ihr realer Schatten bleiben wirksam.
        float side=.5+.5*dot(n,VIEW);
        float deep=canopy.y;
        c*=mix(vec3(.972,.995,1.06),vec3(.855,.967,1.171),side);
        c*=mix(vec3(.941,.96,.96),vec3(.889,1.052,1.167),deep);
        c*=1.-.128*wet;
        // In der Ferne ersetzt die am Zweig berechnete Überdeckung
        // den fehlenden Eigenschatten. Dünne Blattspitzen lassen mehr
        // Licht durch als die dunklen, übereinanderliegenden Blätter.
        c*=1.-level*(.142+.235*deep);
        float thin=smoothstep(.031,.248,leaf.g);
        vec3 diffuse=mix(vec3(.421,.614,.283),vec3(1.021,1.193,.493),thin);
        float direct=canopy.z*(.25+.75*thin)*(1.-.58*deep);
        BACKLIGHT=c*(diffuse+vec3(.96,.729,.174)*direct)*(.638+.362*daylight);
        // Die kleine Menge Licht aus benachbarten Blättern hat schon
        // einmal das Laub durchquert. Mit dem Himmel und dem tatsächlichen
        // Sonnenlicht skalieren, damit die Kronen nachts dunkel bleiben.
        float scatter=(.015+.029*thin)*(.54+.46*deep)*(1.-level);
        vec3 sky=mix(ffm_diffuse.rgb,street_light.rgb,street_light.a)*(1.09+.18*thin);
        IRRADIANCE=vec4(sky+ffm_direct.rgb*vec3(.88,1.,.32)*scatter,ffm_diffuse.a);
        ROUGHNESS=.727-.231*wet;
        SPECULAR=.108+.128*wet;
    }
    NORMAL=n;
    ALBEDO=c;
#ifndef BAUM_KONTUR
    ALPHA=leaf.a*COLOR.a;
    ALPHA_SCISSOR_THRESHOLD=mix(coverage,.456,level);
#endif
}
