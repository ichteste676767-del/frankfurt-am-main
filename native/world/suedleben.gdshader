shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://fx/lichtraum.gdshaderinc"

uniform sampler2D druck : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform float lamps = 0.;
uniform float wetness = 0.;
uniform float daylight = 1.;
uniform vec4 clock_rect;
uniform vec4 poster_rect;
uniform float poster_step;
uniform vec4 digits = vec4(1.,6.,0.,0.);

varying vec3 world_p;
varying vec3 world_n;
varying vec3 pigment;
varying flat vec4 material_data;

void vertex(){
    material_data=CUSTOM0;
    pigment=pow(COLOR.rgb,vec3(2.2));
    vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    if(CUSTOM0.w==8.){
        // Only the hanging knit moves. The top batten remains still.
        float pin=COLOR.a;
        VERTEX+=NORMAL*(.016*pin*sin(TIME*2.7+.51*wp.x+.42*wp.z-4.9*wp.y));
    }
    int digit=int(CUSTOM0.w+.5)-20;
    if(digit>=0 && digit<4){
        UV.x=clock_rect.x+.1*(UV.x-clock_rect.x+digits[digit]*clock_rect.z);
    }
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment(){
    vec3 n=normalize(world_n)*(FRONT_FACING?1.:-1.);
    vec3 right=abs(n.y)<.8?normalize(vec3(n.z,0.,-n.x)):vec3(1.,0.,0.);
    vec3 up=cross(n,right);
    // Rotate the sampling plane only between the three dominant axes.
    // Using a smooth cylinder normal as a world UV basis would turn a
    // metre of column into several kilometres of texture coordinates.
    vec2 p=abs(n.y)>.8?world_p.xz:vec2(abs(n.z)>abs(n.x)?world_p.x:world_p.z,world_p.y);
    float px=max(max(length(dFdx(p)),length(dFdy(p))),.00001);
    float fine=1.-smoothstep(.012,.077,px);
    vec4 dust=texture(patina,p*.83);
    vec4 deposit=texture(patina,p*vec2(.48,.33));
    float low=1.-smoothstep(.02,.49,world_p.y);
    float grit=dust.b-.5;
    float run=smoothstep(.5,.91,deposit.a+.195*low+.167*grit);
    float wet=wetness*mix(.63,1.,abs(n.y));
    float rough=material_data.x;
    float metal=material_data.y;
    float gain=material_data.z*(.081+1.12*lamps);
    int id=int(material_data.w+.5);
    float depth=.079;
    float coat=.0;
    float ao=1.-.195*low;
    vec3 colour=pigment;
    vec3 sheen=vec3(0.);
    if((id>=4&&id<=8)||id>=20){
        colour=texture(druck,UV).rgb;
        if(id==7||id>=20){
            gain=material_data.z*(.94+.37*lamps);
            colour*=1.-.202*fine*(1.-smoothstep(.001,.009,px))*sin(p.y*584.);
        }else if(id==8){
            float thread=sin(p.x*727.)*sin(p.y*865.);
            colour*=.931+.124*grit+.146*thread*(1.-smoothstep(.001,.007,px));
            BACKLIGHT=colour*.22;
            depth=.124;
        }else{
            colour*=.984-.122*run+.082*grit;
            if(id==6)gain=material_data.z*(.147+1.12*lamps);
            depth=.027;
        }
    }else if(id==12){
        // A slow mechanical reel behind glass. Filter in the original
        // atlas coordinates, including when a seam crosses the window.
        float slot=floor((UV.x-poster_rect.x)/poster_step+.002);
        vec2 st=(UV-poster_rect.xy-vec2(slot*poster_step,0.))/poster_rect.zw;
        float cycle=TIME/18.+fract(dot(MODEL_MATRIX[3].xz,vec2(.17,.43)));
        float roll=st.y+smoothstep(.93,1.,fract(cycle));
        float next=mod(floor(cycle)+slot+floor(roll),5.);
        vec2 address=poster_rect.xy+vec2(next*poster_step,0.)+vec2(st.x,fract(roll))*poster_rect.zw;
        colour=textureGrad(druck,address,dFdx(UV),dFdy(UV)).rgb;
        colour*=.993-.048*run+.026*grit;
        float glancing=1.-abs(dot(n,normalize(CAMERA_POSITION_WORLD-world_p)));
        sheen=vec3(.076,.124,.152)*daylight*glancing*glancing;
        depth=.013;
        coat=.38;
        gain=material_data.z*(.14+1.26*lamps);
    }else if(id==13){
        float ink=texture(druck,UV).r*(1.-smoothstep(.72,.96,dust.a+.131*low));
        colour=mix(colour*(.98-.19*run),vec3(.029,.026,.034),ink*.89);
        rough+=.166*ink+.071*grit;
        coat=.21-.17*ink;
    }else if(id==1||id==9){
        vec2 rim=min(UV,vec2(1.)-UV);
        float edge=(1.-smoothstep(.002,.075,min(rim.x,rim.y)))*fine;
        float chip=smoothstep(.637,.933,dust.a+.175*low+.24*grit)*edge;
        float oxide=.37*chip+.168*run;
        colour*=.97+.16*grit-.18*run;
        colour=mix(colour,vec3(.195,.072,.036),oxide);
        rough+=.19*chip+.077*run+.065*grit;
        if(id==1){
            metal=mix(metal,.6,chip);
            coat=.185+.311*wet;
        }else colour*=.856+.237*deposit.b;
        depth=.057;
    }else if(id==2){
        colour*=.936+.319*grit-.239*run;
        depth=.28;
        rough+=.114*grit;
        // Thin offset beds in the long masonry plinth.
        float row=floor(p.y/.216);
        vec2 uv=vec2(dot(world_p.xz,vec2(.61,-.79))/.587+row*.51,p.y/.216);
        vec2 mortar=abs(fract(uv+.5)-.5)*vec2(.587,.216);
        float joint=(1.-smoothstep(.001,.007+.25*px,min(mortar.x,mortar.y)))*fine;
        joint*=1.-abs(n.y);
        colour*=1.-.31*joint;
        ao*=1.-.27*joint;
    }else if(id==3){
        float fibre=sin(p.x*158.+dust.a*13.)*(1.-smoothstep(.004,.023,px));
        colour*=.73+.37*deposit.b+.149*grit+.08*fibre-.125*run;
        depth=.16;
    }else colour*=1.+.129*grit;
    if(id==5||id==11){
        // Reflective sheet responds strongest along the viewing axis.
        // Broad response at dusk, no point lights or per-sign shadows.
        float facing=max(.0,dot(n,normalize(CAMERA_POSITION_WORLD-world_p)));
        gain+=lamps*(.094+.52*pow(facing,6.));
        rough=.41;
        coat=.19;
    }
    n=normalize(n+(right*(dust.r-.5)+up*(dust.g-.5))*depth*fine*(1.-.57*wet));
    vec3 probe=world_p+.235*n;
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ALBEDO=max(colour,vec3(.0))*(1.-wet*(.21-.148*metal));
    METALLIC=metal;
    ROUGHNESS=clamp(rough*(1.-wet*.41)+.049*grit,.11,.953);
    SPECULAR=.43;
    CLEARCOAT=coat;
    CLEARCOAT_ROUGHNESS=.29-.153*wet;
    EMISSION=colour*gain+sheen;
    AO=ao*ffm_light(ffm_field(probe),n);
    AO_LIGHT_AFFECT=.38;
    IRRADIANCE=ffm_irradiance(probe,n);
}
