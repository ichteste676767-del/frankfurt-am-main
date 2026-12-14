shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
uniform float lamps;
uniform float wetness;
uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
varying vec2 world;
varying flat vec2 patch;
void vertex(){
    patch=CUSTOM0.xz;
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
    vec2 q=UV*2.-1.;
    vec2 p=abs(q);
    float d=mix(length(p),max(p.x,p.y),min(patch.y,1.));
    float soil=texture(wash,world*.42).a-.5;
    float falloff=1.-smoothstep(49.,94.,length(VERTEX));
    float shade=exp(-4.84*d*d)*.52+.48*(1.-smoothstep(.18,.95,d));
    vec3 c=vec3(.009,.007,.006);
    if(patch.y>1.5&&patch.y<2.5){
        c=vec3(.64,.42,.217);
        shade=lamps*(.74+.11*soil)*exp(-4.87*dot(p,p));
    }else if(patch.y>=4.5){
        // Two narrow curved scuffs where travellers turn rolling suitcases.
        float bend=q.y*q.y*.161+q.y*.107;
        float track=abs(abs(q.x+bend)-.44);
        float px=max(fwidth(track),.001);
        float rubber=1.-smoothstep(.017,.036+.62*px,track);
        shade=rubber*(1.-smoothstep(.035,.22,px))*smoothstep(.01,.29,1.-p.y);
        shade*=smoothstep(.18,.7,.54+soil)*(.81+.24*wetness);
        c=vec3(.02,.015,.013);
    }else if(patch.y>=3.5){
        // Only a partial impression survives the walk out of the rain.
        float toe=length((q-vec2(.042,-.375))*vec2(1.34,1.96));
        float heel=length((q-vec2(-.04,.559))*vec2(1.64,3.126));
        float footprint=1.-smoothstep(.714,1.,min(toe,heel));
        float phase=(q.y+p.x*.18)*36.;
        float tread=1.-.44*smoothstep(-.4,.15,sin(phase))*(1.-smoothstep(.63,2.4,fwidth(phase)));
        float damage=texture(wash,world*3.48).b;
        shade=footprint*tread*smoothstep(.22,.74,damage+.43*soil)*(.22+.80*wetness);
        c=vec3(.021,.017,.013);
    }else if(patch.y>=2.5){
        shade=pow(max(.0,1.-dot(p,p)),1.57)*smoothstep(.415,.762,.55+soil)*(.7+.4*wetness);
        c=vec3(.046,.026,.018);
    }else{
        shade*=1.+.155*soil;
    }
    ALBEDO=c;
    ALPHA=patch.x*shade*falloff;
}
