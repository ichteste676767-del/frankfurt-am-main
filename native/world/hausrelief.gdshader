shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"
uniform sampler2D weathering : filter_linear_mipmap,repeat_enable;
uniform float daylight=1.;
uniform float wetness=0.;
// Metres from the individual sill, well inside the 145 m block range.
uniform vec2 stone_setback=vec2(61.,87.);
varying flat vec3 paint;
varying flat vec3 face_n;
varying flat float variation;
varying vec3 world_p;
varying vec3 local_p;

void vertex() {
    vec3 anchor=MODEL_MATRIX[3].xyz;
    variation=INSTANCE_CUSTOM.a;
    vec3 dye=COLOR.rgb*mix(vec3(1.),INSTANCE_CUSTOM.rgb,COLOR.a);
    paint=pow(dye,vec3(2.2));
    local_p=VERTEX;
    // Keep silhouettes rigid up to the other side of a wide street.
    // Hide the smallest leaves and stems together inside the box.
    float dist=length(anchor-CAMERA_POSITION_WORLD);
    bool leaf=UV.x>1.5&&UV.x<3.5;
    vec3 surface_normal=NORMAL;
    if(UV.x>4.5) {
        // New stone ornaments belong to the same plane as the original
        // window. Settle them into that plane before their tile expires.
        // The zinc drip and the stone move together on the same anchor.
        float retreat=smoothstep(stone_setback.x,stone_setback.y,dist);
        VERTEX.z=mix(VERTEX.z,-.047,retreat);
        paint*=UV.x<5.5?mix(1.11,UV.y,.54):UV.y;
        if(UV.x>7.5&&UV.x<8.5)paint*=1.-retreat;
    }
    if(leaf) {
        // Reflect entire shoots in alternate boxes. Vary vigour over
        // their length without separating a leaf from its own stem.
        float wind=.012*sin(TIME*1.72+anchor.x*.31+anchor.z*.594+VERTEX.y*6.);
        VERTEX.x+=(.28+abs(VERTEX.y-.134))*wind;
        VERTEX.x*=(variation<.5?-1.:1.)*(.836+.174*fract(variation*3.1));
        if(variation<.5)surface_normal.yz*=-1.;
        float fall=1.-smoothstep(-.34,.145,VERTEX.y);
        float side=sin(variation*43.+VERTEX.x*7.9);
        VERTEX.y+=max(.0,VERTEX.y-.153)*(.19*side+.41*(variation-.5));
        VERTEX.y+=fall*(.158*side+.16*(variation-.37));
        VERTEX=mix(VERTEX,vec3(0.,.098,.213),smoothstep(34.,52.,dist));
    }
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    face_n=normalize(MODEL_NORMAL_MATRIX*surface_normal);
}
void fragment() {
    vec3 n=face_n*(FRONT_FACING?1.:-1.);
    vec3 col=paint;
    float rough=.743;
    float metal=.0;
    vec3 glow=vec3(0.);
    float contact=.66+.34*smoothstep(.0,.215,local_p.z);
    vec2 p=vec2(dot(world_p.xz,vec2(n.z,-n.x)),world_p.y);
    vec2 du=dFdx(p),dv=dFdy(p);
    vec2 aa=fwidth(local_p.xy);
    int kind=int(UV.x+.5);
    if(kind==2||kind==3) {
        // Soft transmission through the backs of the leaves.
        n=normalize(n+vec3(.0,.58,.0));
        col*=UV.y*(.786+.43*variation);
        if(kind==2)col*=mix(vec3(.84,.924,1.19),vec3(1.31,1.,.772),variation);
        contact=.56+.44*smoothstep(.113,.405,local_p.z);
        rough=.826;
    }else{
        vec2 st=vec2(.65,-.66);
        vec2 marks=textureGrad(weathering,p*st+variation,du*st,dv*st).rg;
        float dirt=marks.r*.27+marks.g*.31;
        rough+=.096*marks.g;
        if(kind==8) {
            // Pressed opal glass. Lower rims stay in shade, warm luminous
            // centres follow the same daylight cycle as the door fanlights.
            float on=1.-smoothstep(.165,.789,daylight);
            float bulb=smoothstep(-.514,-.24,local_p.y);
            vec3 tint=mix(vec3(1.,.452,.174),vec3(1.,.683,.381),variation);
            glow=tint*min(1.,paint.r)*(.079+on*(1.72+.83*bulb));
            rough=.364;
        }else if(kind==10) {
            // Wired glass above the entrance. The ribbing runs downslope.
            float rib=cos(local_p.x*124.)*(1.-smoothstep(.006,.026,aa.x));
            float stain=smoothstep(.72,1.04,local_p.z);
            col*=.92+.094*rib-.19*stain;
            rough=.186+.096*stain+.061*marks.g;
            metal=.147;
        }else if(kind==9||kind==7) {
            metal=kind==9?.81:.448;
            rough=(kind==9?.27:.437)+.16*marks.g;
        }else if(kind==1||kind==6) {
            rough=.343+dirt*.34;
            metal=.51;
        }else if(kind==5) {
            // Streaking from the cap stone, darkened undersides and pale
            // worn edges on the arrises that catch the most rain.
            float down=max(.0,-n.y);
            float edge=smoothstep(.07,.17,local_p.z);
            col*=mix(vec3(1.,.945,.862),vec3(.945,.997,1.05),variation)
                *(1.+.26*edge-.131*down);
            dirt*=.8+.65*down;
            rough+=.082*(marks.g-.28);
        }else if(kind==4) {
            // Condenser, hub, guard rings and a narrow front access panel.
            rough=.417;
            if(local_p.z>.414) {
                vec2 d=local_p.xy-vec2(-.112,-.466);
                float soft=max(.002,max(aa.x,aa.y)*.53);
                float r=length(d);
                float cover=1.-smoothstep(.20-soft,.204+soft,r);
                float fade=1.-smoothstep(.004,.016,soft);
                float rings=cos(r*309.)*fade;
                float spoke=min(abs(d.x),abs(d.y));
                float grille=1.-smoothstep(.003-soft,.006+soft,spoke);
                float hub=1.-smoothstep(.029-soft,.034+soft,r);
                float seam=1.-smoothstep(.002-soft,.004+soft,abs(d.x-.367));
                float vent=1.-smoothstep(.0,.01+soft,max(abs(d.x-.435)-.051,abs(d.y+.097)-.089));
                col*=mix(1.,.165+.097*rings+.13*grille+.21*hub,cover);
                col*=1.-.44*seam-vent*(.47+.235*cos(d.y*288.)*fade);
                metal=.31*cover;
            }
        }
        if(kind==7||kind==9||kind==10) {
            // Bounce from the pendant onto the brass collar, the bracket
            // and the underside of the glazed canopy. No dynamic lights.
            vec3 delta=local_p-vec3(.0,-.337,.646);
            float falloff=1./(1.+dot(delta*delta,vec3(42.,22.,24.)));
            float lamp=(1.-smoothstep(.165,.789,daylight))*falloff;
            glow+=vec3(1.,.581,.272)*(lamp*(.19+.44*max(.0,-n.y)));
        }
        col*=1.-dirt*(.83-.45*metal);
    }
    ALBEDO=col*contact*(1.-.149*wetness);
    EMISSION=glow;
    AO=contact*ffm_light(ffm_field(world_p+n*.68),n);
    AO_LIGHT_AFFECT=.25;
    IRRADIANCE=ffm_irradiance(world_p+n*.72,n);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ROUGHNESS=clamp(rough*(1.-.328*wetness),.113,.97);
    METALLIC=metal;
}
