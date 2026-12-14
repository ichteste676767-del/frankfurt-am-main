global uniform sampler3D ffm_sky : filter_linear,repeat_disable;
global uniform sampler2D ffm_ground : filter_linear_mipmap,repeat_disable;
global uniform sampler2D ffm_base : filter_linear,repeat_disable;
global uniform vec4 ffm_area;
global uniform sampler2D ffm_junction : filter_linear,repeat_disable;
global uniform sampler2D ffm_signs : filter_linear,repeat_disable;

vec4 ffm_neighbourhood(vec3 pos) {
    vec2 uv=(pos.xz+vec2(3264.,1216.))/vec2(4992.,6400.);
    vec4 probe=textureLod(ffm_junction,uv,0.);
    probe.a*=.54*(1.-smoothstep(.15,4.,pos.y));
    return mix(probe,vec4(1.,.5,.5,0.),smoothstep(2.,29.,pos.y));
}

// Non-uniform layers 10 cm to 37 m above street grade. Sample just in
// front of the surface so the ray doesn't start inside its own building.
vec4 ffm_field(vec3 pos) {
    vec2 st=(pos.xz-ffm_area.xy)/max(vec2(1.),ffm_area.zw);
    if(ffm_area.z==0.)return vec4(1.,.5,.5,0.);
    vec2 margin=min(st,vec2(1.)-st)*ffm_area.zw;
    float seam=min(margin.x,margin.y);
    if(seam<=.0)return ffm_neighbourhood(pos);
    float y=(sqrt(.2916+2.72*max(.0,pos.y-.10))-.54)/1.36;
    vec4 raw=textureLod(ffm_sky,vec3(st,(y+.5)*.125),.0);
    if(seam<10.)raw=mix(ffm_neighbourhood(pos),raw,smoothstep(.0,10.,seam));
    return mix(raw,vec4(1.,.5,.5,0.),smoothstep(27.,56.,pos.y));
}
float ffm_light(vec4 sky,vec3 normal_world) {
    // AO also attenuates specular and some direct light. Restrict its main
    // contribution to nearby obstacles. The sky integral below owns diffuse.
    float opening=clamp(sky.r+.32*dot(normal_world.xz,sky.gb*2.-1.),.0,1.);
    return (.73+.27*sqrt(opening))*(1.-.64*sky.a)*(.945+.055*normal_world.y);
}
float ffm_contact(vec2 p){
    vec2 st=(p-ffm_area.xy)/max(vec2(1.),ffm_area.zw);
    vec2 dx=dFdx(st),dy=dFdy(st);
    if(ffm_area.z<=0.)return .0;
    vec2 inside=min(st,vec2(1.)-st)*ffm_area.zw;
    float seam=min(inside.x,inside.y);
    float result=.0;
    if(seam<6.){
        vec2 atlas=(p+(p.y>=1224.?vec2(3216.,1200.):vec2(1504.,1184.)))/vec2(3200.,6336.);
        float blocked=textureLod(ffm_base,atlas,0.).r;
        // The large outer field is linear R8. Suppress sub-pixel
        // occluders at grazing angles rather than aliasing at speed.
        blocked*=1.-smoothstep(.85,3.8,max(length(dx*ffm_area.zw),length(dy*ffm_area.zw)));
        result=max(blocked,.32*ffm_neighbourhood(vec3(p.x,.2,p.y)).a);
    }
    if(seam<=.0)return result;
    return mix(result,textureGrad(ffm_ground,st,dx,dy).r,smoothstep(.0,6.,seam));
}

global uniform sampler3D ffm_bounce_a : filter_linear,repeat_disable;
global uniform sampler3D ffm_bounce_b : filter_linear,repeat_disable;
global uniform vec4 ffm_diffuse;
global uniform vec4 ffm_direct;
// x,z origin of the extra block, central and western fraction per slice.
global uniform vec4 ffm_west;

// Each volume stores sqrt(2 * mean radiance) and a *normalised* angular
// moment. Evaluate the irradiance on this particular surface before blending
// times. Mixing directions separately from energy lights the wrong side of
// a moving subject when one of the two probes is in shade.
vec3 ffm_lobe(vec3 energy,vec3 axis,vec3 n) {
    float angular=clamp(1.+2.*dot(n,axis*2.-1.),.064,2.86);
    return .5*energy*energy*angular;
}

// Diffuse luminance from two hemispheres. The 24-ray horizon records the
// direction of openings between houses. The lower hemisphere is lit by
// diffuse sky returned from paving and masonry. Direct solar bounce is
// directional, coloured and sampled from a separate 3D field.
vec4 ffm_irradiance(vec3 p,vec3 n) {
    if(ffm_diffuse.a<.001||ffm_area.z<=0.)return vec4(0.);
    vec2 extent=ffm_area.zw;
    vec2 st=(p.xz-ffm_area.xy)/extent;
    bool west=st.x<0. && ffm_west.w>0.;
    if(west) {
        extent=vec2(1024.,512.);
        st=(p.xz-ffm_west.xy)/extent;
    }
    vec2 inside=min(st,vec2(1.)-st)*extent;
    float blend=smoothstep(.0,18.,min(inside.x,inside.y))*(1.-smoothstep(24.,46.,p.y));
    if(p.y>46.||p.y< -1.1)return vec4(0.);
    vec3 spill=vec3(0.);
    if(ffm_direct.a<0. && p.y<13. && p.z<512. && p.x<960.){
        vec2 uv=(p.xz+vec2(1152.,960.))/vec2(2112.,1472.);
        float weight=1.-smoothstep(.8,9.,abs(p.y-4.));
        spill=textureLod(ffm_signs,uv,0.).rgb*(-ffm_direct.a)*weight*(.27+.11*n.y);
    }
    // Beyond the high resolution volume the wide field still carries the
    // opening to the sky, contact shade and the colour of the nearest signs.
    vec4 horizon=ffm_field(p);
    float up=.5+.5*clamp(n.y,-1.,1.);
    float facing=dot(n.xz,horizon.gb*2.-1.);
    float floorMask=smoothstep(-1.1,.07,p.y);
    float weight=ffm_diffuse.a*floorMask*(1.-smoothstep(24.,46.,p.y));
    float openLight=clamp((.14+.86*up)*(.17+.83*horizon.r)+.53*facing,.07,1.08);
    vec3 indirect=ffm_diffuse.rgb*(openLight+vec3(.29,.241,.19)*(.84-.51*up)*(.63+.37*horizon.r));
    indirect+=ffm_direct.rgb*(1.-horizon.r)*(.043+.035*up)*vec3(1.,.79,.61);
    indirect*=1.-.49*horizon.a;
    if(blend<.0001)return vec4(indirect+spill,weight);
    // Clamp to the outermost texel centre before scaling to the atlas.
    // No trilinear tap may bleed across the boundary between the two areas.
    st.y=clamp(st.y,1./extent.y,1.-1./extent.y);
    st.y=west?ffm_west.z+st.y*ffm_west.w:st.y*ffm_west.z;
    float k=(sqrt(.36+2.64*max(0.,p.y-.38))-.60)/1.32;
    vec3 address=vec3(st,(clamp(k,.0,6.)+.5)/14.);
    vec3 offset=vec3(0.,0.,.5);
    vec4 a=textureLod(ffm_bounce_a,address,0.);
    vec4 b=textureLod(ffm_bounce_a,address+offset,0.);
    vec3 bounced=ffm_lobe(a.rgb,b.rgb,n)*ffm_direct.rgb;
    if(abs(ffm_direct.a)>.001){
        vec3 energy=textureLod(ffm_bounce_b,address,0.).rgb;
        vec3 axis=textureLod(ffm_bounce_b,address+offset,0.).rgb;
        vec3 second=ffm_lobe(energy,axis,n);
        if(ffm_direct.a<.0){
            // Lamp probes already contain the emitted colour and intensity.
            bounced+=second*(-ffm_direct.a);
        }else{
            bounced=mix(bounced,second*ffm_direct.rgb,ffm_direct.a);
        }
    }
    float aperture=.72*horizon.r+.28*a.a;
    float sky=clamp((.095+.905*up)*(.10+.90*aperture)+.54*facing,.021,1.08);
    float rebound=(.52+.48*aperture)*(.36+.66*(1.-up));
    vec3 diffuse=ffm_diffuse.rgb*(sky+vec3(.365,.288,.226)*rebound);
    float cavity=1.-.45*b.a;
    return vec4(mix(indirect,(diffuse+bounced)*cavity,blend)+spill,weight);
}
