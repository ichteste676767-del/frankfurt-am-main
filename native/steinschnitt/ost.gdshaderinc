// The hand-cut centre of each block is rough. Its shoulder is a smooth
// margin with the same quartz inclusions. The socle uses darker granite.
uniform sampler2D bossage : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://hbf/tor_reflex.gdshaderinc"

void point_stone(vec2 p, vec2 dx, vec2 dy, vec2 baked, vec3 right, vec3 up,
        float tool, float y, inout vec3 n, inout vec3 base, inout float ao) {
    vec2 shift=vec2(.835,.376)*baked.y;
    vec4 chip=textureGrad(bossage,p+shift,dx,dy);
    float granite=step(tool,-.05);
    float body=max(.075,tool);
    float grain=chip.a-.5;
    float high=chip.b-.5;
    float den=.417*high*body+grain*(.62+granite*.65);
    base*=1.+den+body*high*.44;
    n+=(right*(chip.r-.5)+up*(chip.g-.5))*(1.297*body+.035*granite);
    float joint=1.-smoothstep(.085,.516,y);
    ao=baked.x*(1.-joint*.31)*(.913+.087*min(1.,y+.19));
}

// The entrance already owns a parallax probe of this very forecourt. Use
// the same radius across the stationary panes above the automatic doors
// and the great fanlight. Its origin is the centre *door*, not the survey.
vec3 arcade_reflection(vec3 ray, vec3 local, float distance_m, float night) {
    vec3 origin=local+vec3(0.,0.,8.51);
    // The survey spans the horizon, not the zenith. A high pane sees the
    // shaded soffit as the ray rises. Fade before the top of the probe.
    float slope=ray.y/max(.17,length(ray.xz));
    float elevation=slope+max(.0,origin.y-1.66)/56.;
    float opening=1.-smoothstep(.324,.677,elevation);
    float blur=clamp(.24+log2(1.+distance_m*.026),.0,3.8);
    return reflected_gate_view(ray,origin,true,night,blur)*opening;
}

// The recessed linear lights of the east entrance wash the actual carved
// profiles. These terms are local to the front stone, use the same dusk
// fade as the station clock and require no extra lights or shadow maps.
vec3 east_lighting(vec3 pos, vec3 base, vec3 normal_world) {
    float z=abs(pos.z+8.51);
    float y=pos.y;
    float rake=clamp(.923-normal_world.y*.983,.15,1.63);
    vec3 ivory=vec3(1.,.693,.383);
    if(y<14.35) {
        float pier=min(abs(z-4.535),abs(z-16.76)*.61);
        float beam=1.-smoothstep(.59,1.46,pier/(.71+.216*y));
        float low=1.-smoothstep(.08,1.91,y);
        float source=smoothstep(.04,.51,y)*(.46*low+.97);
        float light=(.027+source*beam*(.17+.14/(1.+.66*y)))*rake;
        // The narrow strips under the three small archivolts.
        if(y>6.27&&z<13.13) {
            float u=abs(mod(z+4.535,9.07)-4.535);
            float arch=length(vec2(u,y-6.31))-3.345;
            light+=.207*(1.-smoothstep(.114,.94,abs(arch-.277)))*(.33+.67*rake);
        }
        // Underside of the long cornice, pediments and clock plinth.
        float frieze=1.-smoothstep(.17,.62,abs(y-12.31));
        float caps=1.-smoothstep(.076,.77,abs(y-13.28));
        float plinth=1.-smoothstep(1.07,2.59,z);
        light+=frieze*.21*rake+caps*.166+.28*plinth*smoothstep(13.13,13.93,y);
        return base*ivory*light;
    }
    float h=y-14.32;
    float tower=abs(z-16.76);
    float post=abs(z-4.416);
    float radius=length(vec2(z/13.22,h/10.63));
    float t=h/max(.08,radius*10.63);
    float shelf=(radius-1.)*mix(13.22,10.63,t*t);
    float edge=1.-smoothstep(.111,.642,abs(shelf-.19));
    float dentil=1.-smoothstep(.12,.537,abs(shelf-2.61));
    float bead=1.-smoothstep(.042,.274,abs(shelf-1.397));
    float face=1.-smoothstep(.04,.926,max(.0,shelf-2.84));
    float rim=(.542*edge+.41*dentil+.077*face)*(.51+.49*rake);
    // Warm clock pedestal and reflected light on the two straight piers.
    float dial=(1.-smoothstep(1.43,3.54,z))*(1.-smoothstep(.59,3.96,h));
    float bar=(1.-smoothstep(.16,.947,post))*(1.-smoothstep(8.7,9.66,h));
    float niche=1.-smoothstep(1.049,2.923,tower);
    float turret=niche*(.105+.212*(1.-smoothstep(.19,.674,min(abs(y-20.264),abs(y-24.198)))));
    float light=rim+.24*dial+.113*bar+turret*rake;
    return base*(ivory*light+vec3(.132,.319,.46)*bead);
}
