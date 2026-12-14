shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D view_nw : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D view_no : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D view_sw : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D view_so : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform float daylight = 1.;
uniform float wet = 0.;
varying vec3 world_p;
varying vec3 world_n;
varying flat vec4 finish;
void vertex(){
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_n=MODEL_NORMAL_MATRIX*NORMAL;
    finish=CUSTOM0;
}
// The four level captures use a vertical field of view of 86 degrees and
// 16:10 framing. Reproject a reflected ray against the opposite facade
// and street pavement in metres, then interpolate between adjacent cameras.
vec4 street(vec3 ray,vec2 warp){
    vec2 delta=world_p.xz-vec2(356.15625,-635.703125);
    vec2 u=vec2(.94252252,-.33414262),d=vec2(.33414262,.94252252);
    float along=dot(delta,u),depth=dot(delta,d);
    bool mall=depth<14.;
    float side=mall?1.:-1.;
    float incidence=dot(ray.xz,d)*side;
    float plane=mall?32.46:0.;
    float camera_d=mall?1.27:30.02;
    float hit=min((plane-depth)*side/max(.074,incidence),world_p.y/max(-ray.y,.001));
    float pixel_x=along+dot(ray.xz,u)*hit;
    float pixel_y=max(.0,world_p.y+ray.y*hit);
    float distance_z=max(1.,side*(depth-camera_d)+hit*incidence);
    vec2 lens=vec2(-side*.33512,-.53618)/distance_z;
    vec2 west=vec2(.5)+vec2(pixel_x-21.,pixel_y-1.8)*lens+warp;
    vec2 east=vec2(.5)+vec2(pixel_x-65.,pixel_y-1.8)*lens+warp;
    float fw=1.-smoothstep(.405,.498,max(abs(west.x-.5),abs(west.y-.5)));
    float fe=1.-smoothstep(.405,.498,max(abs(east.x-.5),abs(east.y-.5)));
    float weight=smoothstep(36.,50.,along+dot(ray.xz,u)*hit*.56);
    float exposure=max(fw,fe)*smoothstep(.054,.226,incidence);
    weight=clamp(weight+fe-fw,0.,1.);
    vec3 a,b;
    if(mall){
        a=texture(view_nw,west).rgb;
        b=texture(view_no,east).rgb;
    }else{
        a=texture(view_sw,west).rgb;
        b=texture(view_so,east).rgb;
    }
    return vec4(mix(a,b,weight),exposure);
}
void fragment(){
    vec3 normal_world=normalize(world_n);
    vec3 v=normalize(world_p-CAMERA_POSITION_WORLD);
    float angle=pow(1.-clamp(-dot(v,normal_world),.0,1.),3.);
    vec3 refl=reflect(v,normal_world);
    float atrium=step(10.,finish.a);
    float sky=smoothstep(.04,.44,refl.y);
    vec2 st=vec2(dot(world_p.xz,vec2(normal_world.z,-normal_world.x)),world_p.y);
    vec3 film=texture(patina,st*.624).rgb;
    float lower=1.-smoothstep(.12,.619,world_p.y);
    float grime=(film.r-.49)*(.82+.48*lower);
    vec2 offset=vec2(sin(st.x*3.26+st.y*.193),sin(st.y*1.686+st.x*.315))*.004;
    offset+=(film.gb-.5)*(.006+.014*wet);
    float runoff=wet*smoothstep(.57,.913,texture(patina,vec2(st.x*2.159,st.y*.428+TIME*.042)).r);
    offset.x+=runoff*.025;
    vec4 mirror=street(refl,offset*.324);
    float edge=1.-smoothstep(.0,.049,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
    float horizon=mix(.53,1.,smoothstep(-.165,.046,refl.y));
    float low=1.-.39*(1.-smoothstep(.0,.148,abs(refl.y+.089)));
    float reflection=mirror.a*daylight*(1.-.57*atrium)*horizon*low;
    vec3 dye=pow(COLOR.rgb,vec3(2.2));
    NORMAL=normalize(NORMAL+vec3(offset,0.));
    ALBEDO=dye*(.21+.139*sky+.082*grime);
    EMISSION=daylight*dye*(.118+.206*sky+.049*grime);
    EMISSION+=mirror.rgb*reflection*vec3(1.194,1.319,1.417)*(.774+.653*angle);
    METALLIC=.446+.231*atrium;
    SPECULAR=.747;
    ROUGHNESS=clamp(finish.r+.071*grime-.02*wet,.055,.22);
    ALPHA=clamp(finish.b*(.647+.353*daylight)+.153*reflection+.317*angle+.071*sky+
        .067*grime+lower*.047+runoff*.081+edge*.056,.104,.91);
}
