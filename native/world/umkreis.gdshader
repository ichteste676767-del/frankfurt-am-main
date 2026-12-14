shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The street and far block share the resident city atlases. Their seeds and
// window grid stay attached to the buildings in both representations.
uniform sampler2DArray facades : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D layout_map : filter_nearest, repeat_disable;
uniform sampler2D weathering : filter_linear_mipmap, repeat_enable;
uniform vec2 wet_day=vec2(0.,1.);
varying vec3 world_p;
varying flat vec3 wall;
varying flat vec3 house;
float fortune(vec2 p) {
    vec3 n=fract(p.xyx*vec3(.1131,.1462,.1225));
    n+=dot(n,n.yzx+33.33);
    return fract((n.x+n.y)*n.z);
}
void vertex() {
    world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wall=MODEL_NORMAL_MATRIX*NORMAL;
    house=vec3(round(COLOR.rg*255.),COLOR.b);
}
void fragment() {
    int id=int(house.x);
    float seed=house.y;
    float dist=length(CAMERA_POSITION_WORLD-world_p);
    vec2 dx=dFdx(UV),dy=dFdy(UV);
    float aa=clamp(.54*max(length(dx),length(dy)),.001,.17);
    vec3 base=vec3(.25,.234,.21);
    vec3 light=vec3(0.);
    float glass=0.;
    float rough=.82;
    float metal=.0;
    float lit=1.-smoothstep(.055,.77,wet_day.y);
    float night=lit*lit;
    float grain=house.z;
    if(id<=14){
        vec3 sample_rgb=textureGrad(facades,vec3(UV,house.x),dx,dy).rgb;
        base=sample_rgb*mix(vec3(.8,.826,.83),vec3(1.11,1.04,.98),grain);
        vec2 st=fract(UV);
        ivec2 pixel=ivec2(st*512.);
        vec4 u=texelFetch(layout_map,ivec2(pixel.x,id*2),0);
        vec4 v=texelFetch(layout_map,ivec2(pixel.y,id*2+1),0);
        vec2 edge=min(st-vec2(u.x,v.x),vec2(u.y,v.y)-st);
        float mask=smoothstep(-aa,aa,min(edge.x,edge.y));
        float highrise=float(id==6||id==7);
        float span=1.-smoothstep(.03,.12,aa);
        glass=mix(.22+.39*highrise,mask,span);
        float luma=dot(sample_rgb,vec3(.28,.56,.16));
        float frame=max(.0,1.-smoothstep(.24,.56,luma));
        glass*=mix(frame,1.,highrise);
        float reveal=mask*(1.-smoothstep(.0,.017+aa,edge.y))*span;
        base*=1.-.33*reveal;
        base=mix(base,base*.71+vec3(.012,.018,.024),glass*.84);
        rough=mix(.85,.21+.18*(1.-span),glass);
        metal=glass*(.17+.24*highrise);
        if(night>.001&&glass>.005) {
            vec2 address=floor(UV)*19.+floor(vec2(u.z,v.z)*255.+.5)+vec2(seed,seed*.27);
            float occupant=fortune(address);
            vec3 tint=mix(vec3(1.05,.545,.235),vec3(.6,.81,1.),smoothstep(.64,.96,fortune(floor(address*.39))));
            float on=smoothstep(.72,.79,occupant);
            float curtain=smoothstep(.0,.12,edge.y+.015);
            float energy=mix(.096,on*(.18+.34*curtain),span);
            light=tint*(energy*night*glass);
        }
    }else if(id!=20){
        base=(id==16)?vec3(.185,.174,.159):((id==17)?vec3(.256,.08,.047):vec3(.058,.071,.089));
        base*=.69+.45*grain;
        vec3 patina=textureGrad(weathering,UV*.63,dx*.63,dy*.63).rgb;
        base*=.84+.49*patina.r+.14*patina.g;
        rough=.8-.23*wet_day.x;
    }else{
        base*=.74+.44*grain;
    }
    float soil=1.-smoothstep(.13,.74,world_p.y);
    float fade=smoothstep(520.,1390.,dist);
    float shade=COLOR.a*(1.-.36*soil);
    float wet=wet_day.x*(1.-glass);
    ALBEDO=max(vec3(.003),base*shade*(1.-.17*wet));
    AO=.39+.61*shade;
    AO_LIGHT_AFFECT=.18;
    METALLIC=metal;
    ROUGHNESS=clamp(rough*(1.-.21*wet)+.15*fade,.14,.95);
    SPECULAR=.36;
    EMISSION=light;
}
