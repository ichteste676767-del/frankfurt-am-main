// Approximate the off-screen part of the reflection with the survey walls.
// When a plane is missing, the regular sky, probes and SSR remain in charge.
uniform sampler2D wall_distance : filter_nearest,repeat_disable;
uniform sampler2D wall_planes : filter_nearest,repeat_disable;
uniform vec4 wall_bounds=vec4(0.);
uniform vec4 street_sun=vec4(0.);
uniform vec3 street_light=vec3(0.); // daylight, shop lights, quality
vec4 street_reflection(vec3 origin,vec3 ray,float distance_m,float blur) {
    float wall_fade=1.-smoothstep(22.,44.,distance_m);
    if(wall_bounds.z<1.||street_light.z<.5||wall_fade<.001||ray.y<-.72)return vec4(0.);
    float span=length(ray.xz);
    if(span<.19)return vec4(0.);
    vec2 dir=ray.xz/span;
    float slope=ray.y/span;
    float t=.68;
    for(int i=0;i<11;i++){
        vec2 st=(origin.xz+t*dir-wall_bounds.xy)/wall_bounds.zw;
        if(t>86.||origin.y+slope*t<.0||any(lessThan(st,vec2(0.)))||any(greaterThan(st,vec2(1.))))break;
        vec4 field=round(textureLod(wall_distance,st,0.)*255.);
        float nearest=field.r*.25;
        if(nearest<1.36){
            int id=int(dot(field.gba,vec3(1.,256.,65536.)));
            ivec2 at=ivec2((id%256)*4,id/256);
            vec4 plane=texelFetch(wall_planes,at,0);
            vec2 normal=vec2(-plane.w,plane.z);
            float incidence=dot(normal,dir);
            if(abs(incidence)>.025){
                float hit=dot(plane.xy-origin.xz,normal)/incidence;
                vec4 wall=texelFetch(wall_planes,at+ivec2(1,0),0);
                float y=origin.y+hit*slope;
                float u=dot(origin.xz+hit*dir-plane.xy,plane.zw);
                if(hit>.54&&hit<t+4.&&hit>t-1.6&&u>=-.05&&u<=wall.x+.05&&y>0.){
                    if(y>wall.y)break;
                    vec4 tex=texelFetch(wall_planes,at+ivec2(2,0),0);
                    vec4 shop=texelFetch(wall_planes,at+ivec2(3,0),0);
                    vec2 uv=tex.xy+vec2(u,y)*tex.zw;
                    float front=shop.x+u*shop.y;
                    bool local_shop=shop.w>=0.&&y<4.2&&front>=0.&&front<=1.;
                    float lod=clamp(1.38+log2(1.+hit*.108)+blur*6.,1.95,7.2);
                    vec3 sample_rgb;
                    if(local_shop){
                        sample_rgb=textureLod(shops,vec3(front,(1.-y/4.2)*shop.z,shop.w),lod).rgb;
                    }else{
                        sample_rgb=textureLod(facades,vec3(uv,wall.z),lod).rgb;
                    }
                    float facing=max(.0,dot(normal,street_sun.xz));
                    vec3 ambient=mix(vec3(.087,.113,.182),vec3(.324,.445,.612),street_light.x);
                    vec3 incident=ambient+vec3(1.,.79,.58)*facing*street_sun.w*.79;
                    vec3 light=sample_rgb*incident;
                    float lit=local_shop?1.:step(.76,fract(sin(floor(u*.28)+floor(y*.31)*57.+wall.w*33.)*169.3))*.22;
                    light+=sample_rgb*street_light.y*lit*vec3(2.19,1.44,.86);
                    float confidence=wall_fade*(1.-smoothstep(47.,84.,hit))*smoothstep(.0,.48,wall.y-y);
                    return vec4(light,confidence);
                }
            }
        }
        t+=max(.67,nearest-.50);
    }
    return vec4(0.);
}
