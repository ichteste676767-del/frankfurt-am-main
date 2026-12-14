shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D main_view : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D fabric : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.);
uniform float finish=.55;
uniform float metal=0.;
uniform int kind;
varying vec3 salon;

void vertex(){
    salon=VERTEX;
}

void fragment(){
    vec3 n=normalize(NORMAL);
    float edge=pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),3.);
    vec3 base=texture(fabric,UV).rgb*tint.rgb;
    vec3 glow=vec3(0.);
    float rough=finish;
    if(kind==1){
        // A city backing behind the separate window frame, mullions and silk.
        vec3 skyline=texture(main_view,UV).rgb;
        base=vec3(0.);
        glow=skyline*(1.12+.54*skyline.r);
    }else if(kind==2){
        base=vec3(.09,.043,.012);
        glow=vec3(2.17,1.04,.43)*(.65+.4*abs(dot(n,VIEW)));
    }else{
        if(kind==3){
            base+=edge*(base*.61+vec3(.018,.009,.021));
            base*=.88+.23*texture(fabric,UV*4.7).r;
        }
        // Box projection onto the actual rear opening. The window remains
        // visible in the inlays even when it leaves the camera frustum.
        if(metal>.0 || kind==4){
            vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
            float distance_to_wall=max(0.,salon.z+2.56)/max(.001,-ray.z);
            vec2 hit=salon.xy+ray.xy*distance_to_wall;
            float aperture=(1.-smoothstep(2.08,2.38,abs(hit.x)))*(1.-smoothstep(1.19,1.47,abs(hit.y-1.77)));
            vec2 city=vec2(.5,.5)+(hit-vec2(0.,1.89))/vec2(5.58,-3.49);
            vec3 reflected=textureLod(main_view,city,rough*10.).rgb*aperture*step(ray.z,-.001);
            glow+=reflected*mix(.047,.63,metal)*(.31+edge);
            if(kind==4){
                float occlusion=smoothstep(.22,.62,length(vec2(abs(salon.x)-2.045,salon.z+1.19)));
                base*=.47+.53*occlusion;
                rough+=.093-.22*base.r;
            }
        }
        glow+=base*.027;
    }
    ALBEDO=base;
    METALLIC=metal;
    ROUGHNESS=rough;
    SPECULAR=kind==1?.0:.35;
    EMISSION=glow;
}
