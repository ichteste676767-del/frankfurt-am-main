shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://world/baum_wind.gdshaderinc"
#include "res://fx/lichtraum.gdshaderinc"

uniform sampler2D pigment : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 distance_band;
uniform bool wood = false;
uniform bool litter = false;
uniform bool collar = false;
uniform vec3 walker;
uniform vec4 leaf_sun=vec4(0.);
varying vec3 soft_normal;
varying vec3 tint;
varying float distance_lod;
varying float transmitted;
varying vec4 bounce;

void vertex(){
    vec3 root=MODEL_MATRIX[3].xyz;
    float seed=tree_seed(root.xz);
    // Auch beim Rendern der Schatten entscheidet der Standort des Auges.
    float dist=distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz,root);
    float fade=smoothstep(distance_band.x*(.88+.12*seed),distance_band.y,dist);
    distance_lod=smoothstep(4.,39.,dist);
    vec3 n=NORMAL;
    tint=mix(vec3(.76,.91,1.08),vec3(1.13,1.03,.82),seed);
    transmitted=0.;
    if(!litter&&fade<1.){
        transmitted=tree_transmission(VERTEX-MAIN_CAM_INV_VIEW_MATRIX[3].xyz,leaf_sun);
        // Auflaufende Böen bewegen ganze Bestände. Halme federn in ihrer
        // eigenen Phase nach. Verholzte Ruten sind unten praktisch starr.
        float y=max(.0,VERTEX.y);
        float flex=COLOR.a*smoothstep(.017,.26,y);
        float gust=crown_wave(VERTEX.xz);
        float beat=sin(dot(VERTEX.xz,vec2(4.4,2.33))+TIME*3.15+seed*3.);
        float travel=wood?.029:(collar?.035:.078);
        float swing=travel*(gust+.37*beat)*min(1.36,y)*flex;
        // Die vorberechneten freien Radien gelten auch im Sturm und
        // mit Schuhkontakt. Im Rost selbst ist der Spielraum kleiner.
        if(!wood)swing/=1.+abs(swing)*(collar?15.:10.);
        VERTEX.xz+=wind_dir*swing;
        VERTEX.y-=abs(swing)*.17;
        n.xz+=wind_dir*swing*.91;
        if(!wood&&!collar&&dist<14.){
            vec2 away=VERTEX.xz-walker.xz;
            float contact=(1.-smoothstep(.01,.39,dot(away,away)))*flex*
                          (1.-smoothstep(.13,.74,abs(walker.y)));
            VERTEX.y*=1.-.57*contact;
            VERTEX.xz+=away*(.10*contact);
        }
    }
    // Der Schatten und die Silhouette laufen weich aus, bevor der Puffer
    // wechselt. Erst am Ende fallen die Eckpunkte im Boden zusammen.
    VERTEX.xz=mix(VERTEX.xz,root.xz,fade*fade);
    VERTEX.y=mix(VERTEX.y,-.038,fade);
    soft_normal=mat3(VIEW_MATRIX)*n;
    // Die Triebe sind kleiner als die Lichtzellen. Eine interpolierte
    // Probe genügt und spart die Abfrage an überlagerten Blattpixeln.
    bounce=vec4(.0);
    if(dist<36.&&fade<1.){
        vec3 normal_world=normalize(n);
        bounce=ffm_irradiance(VERTEX+normal_world*.31,normal_world);
        bounce.a*=1.-smoothstep(22.,36.,dist);
    }
}

void fragment(){
    vec4 leaf=texture(pigment,UV,-.28-.36*distance_lod);
    bool stem=UV.x<.0;
    vec3 base=COLOR.rgb*(stem?vec3(1.):leaf.rgb*tint);
    NORMAL=normalize(soft_normal+vec3(.00001));
    IRRADIANCE=bounce;
    if(litter||stem){
        ALBEDO=base*(.92-.26*rain);
        ROUGHNESS=.89-.24*rain;
        SPECULAR=.132+.08*rain;
    }else{
        vec3 c=base*(wood?1.32:1.13)*(1.-rain*.174);
        float thin=smoothstep(.046,.27,leaf.g)*(.23+.77*COLOR.a);
        // Helle Blattränder und Rispen lassen mehr Licht zum Auge als
        // sich überlagernde Blätter. Godot wendet die Lichtschatten an.
        vec3 scatter=mix(vec3(.42,.52,.28),vec3(1.18,1.33,.68),thin);
        BACKLIGHT=c*(scatter+vec3(.71,.55,.18)*transmitted*thin)*(.52+.48*daylight);
        SPECULAR=.119+.088*rain;
        ROUGHNESS=.825-.172*rain;
        ALBEDO=c;
        AO=.76+.24*COLOR.a;
    }
    ALPHA=stem?1.:leaf.a;
    ALPHA_SCISSOR_THRESHOLD=wood?.445:mix(.412,.286,distance_lod);
}
