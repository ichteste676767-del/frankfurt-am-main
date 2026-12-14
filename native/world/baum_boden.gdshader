shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
// BAUM_WIND
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool iron = false;
uniform bool stone = false;
uniform bool meadow = false;
uniform vec3 walker;
varying vec3 soft_normal;
varying float tint;

void vertex(){
    vec2 origin=MODEL_MATRIX[3].xz;
    tint=tree_seed(origin);
    vec3 n=NORMAL;
    if(!iron && !stone){
        float distance_to_eye=distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz,VERTEX);
        float wind=crown_wave(VERTEX.xz);
        float wave=sin(dot(VERTEX.xz,vec2(4.4,2.33))+TIME*3.15);
        float sway=(wind+.38*wave)*COLOR.a*.181;
        // Ein flacher Grat trennt die beiden Seiten eines Halms. Zwischen
        // den Horsten stehen neben frischem Grün auch einzelne trockene
        // Spitzen. Die Blüten tragen bereits ihre eigene Farbe.
        float blade=1.-smoothstep(.26,.55,COLOR.r);
        float patch=sin(dot(VERTEX.xz,vec2(3.43,5.71))+tint*2.);
        vec3 fresh=mix(vec3(.54,.677,.583),vec3(.813,.845,.706),COLOR.a);
        fresh*=mix(vec3(.778,.959,1.08),vec3(1.09,1.018,.886),.5+.5*patch);
        COLOR.rgb*=mix(vec3(1.),fresh,blade);
        n.xz+=vec2(n.z,-n.x)*(UV.x-.5)*.81*blade;
        n.xz+=wind_dir*sway;
        if(distance_to_eye<14.){
            vec2 away=VERTEX.xz-walker.xz;
            float contact=(1.-smoothstep(.013,.324,dot(away,away)))*COLOR.a*
                          (1.-smoothstep(.13,.74,abs(walker.y)));
            VERTEX.y*=1.-.67*contact;
            VERTEX.xz+=away*(.17*contact);
            n.xz+=away*contact;
        }
        VERTEX.xz+=wind_dir*sway*VERTEX.y;
        float fade=1.-smoothstep(meadow?41.:15.,meadow?75.:29.,distance_to_eye);
        VERTEX.y=mix(-.012,VERTEX.y,fade);
    }
    soft_normal=mat3(VIEW_MATRIX)*n;
}
void fragment(){
    vec3 color=COLOR.rgb;
    if(stone){
        vec3 chips=texture(gravel,UV).rgb;
        color*=mix(vec3(dot(chips,vec3(.31,.52,.17))),chips,.34)*(1.-rain*.31);
        ROUGHNESS=.927-.178*rain;
        SPECULAR=.145;
    }else if(iron){
        // Gusseisen mit radialen Schlitzen, unterbrochen von zwei Fugen.
        // Die schmalen Öffnungen werden unterhalb eines Pixels gemittelt.
        vec2 st=UV/.66;
        float rad=length(st);
        float a=atan(st.y,st.x);
        float slot=abs(fract(a*10.185916+.5)-.5);
        float fw=clamp(.65*fwidth(slot),.004,.225);
        float bar=smoothstep(.206-fw,.227+fw,slot);
        float width=clamp(fwidth(rad),.001,.028);
        float mask=1.-smoothstep(.078-width,.087+width,abs(rad-.756));
        float pin=abs(fract(a*1.2732395+.5)-.5);
        float rib=1.-smoothstep(.004,.008+width,abs(rad-.758));
        float solid=max(bar,max(rib,1.-smoothstep(.026,.039+width,pin)));
        float pit=mask*(1.-solid);
        vec3 speckle=texture(gravel,st).rgb;
        color*=vec3(.245,.264,.284)*(.66+speckle)*(1.-.91*pit);
        color*=.72+.28*smoothstep(.002,.006+width,min(abs(st.x),abs(st.y)));
        METALLIC=.46*(1.-pit);
        SPECULAR=.264+.22*rain;
        ROUGHNESS=.693-rain*.221;
    }else{
        color*=mix(vec3(.81,.923,.88),vec3(1.06,1.018,.941),tint)*(1.-rain*.172);
        BACKLIGHT=color*vec3(.431,.595,.266)*(.58+.42*COLOR.a);
        SPECULAR=.084+.129*rain;
        ROUGHNESS=.838-.152*rain;
    }
    ALBEDO=color;
    NORMAL=normalize(soft_normal);
}
