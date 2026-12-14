// Off-camera crowns use their actual district placements. Only march through
// a volume after a hit on one of the nearby, non-uniformly scaled envelopes.
uniform sampler3D crown_volume : filter_linear,repeat_disable;
uniform vec4 crown_sites[8];
uniform vec4 crown_style[8];
uniform int crown_count=0;

vec4 car_reflection(vec3 origin,vec3 ray,float distance_m,float blur) {
    vec4 wall=street_reflection(origin,ray,distance_m,blur);
    if(crown_count<1 || ray.y<.03 || distance_m>19. || street_light.z<.5) return wall;
    float best=34.;
    float span=0.;
    int pick=-1;
    for(int i=0;i<crown_count;i++) {
        vec4 site=crown_sites[i];
        vec3 scale=vec3(1.,crown_style[i].x,1.);
        vec3 v=ray*scale;
        vec3 u=(origin-site.xyz)*scale;
        float inv=1./dot(v,v);
        float t=-dot(u,v)*inv;
        vec3 q=u+t*v;
        float h=site.w*site.w-dot(q,q);
        if(h>0. && t>0. && t<best) {
            best=t;
            span=sqrt(h*inv);
            pick=i;
        }
    }
    if(pick<0) return wall;
    vec4 traits=crown_style[pick];
    float species=floor(traits.w);
    float visibility=2.*fract(traits.w)*(1.-smoothstep(10.,19.,distance_m));
    vec4 site=crown_sites[pick];
    vec2 cell=vec2(mod(species,4.),floor(species*.25));
    vec3 scale=vec3(1.,traits.x,1.)/site.w;
    mat2 local_basis=mat2(traits.yz,vec2(-traits.z,traits.y));
    float start=max(.28,best-span);
    vec3 d=ray*scale*((best+span-start)/11.);
    vec3 p=(origin-site.xyz+ray*start)*scale+d*.5;
    p.xz=local_basis*p.xz;
    d.xz=local_basis*d.xz;
    float density=0.;
    for(int i=0;i<11;i++) {
        vec3 uvw=p*.5+.5;
        uvw.xy=(uvw.xy+cell)*.25;
        float cover=textureLod(crown_volume,uvw,0.).x;
        density+=cover*(1.-density);
        p+=d;
    }
    float weight=visibility*density*(1.-smoothstep(17.,34.,best))*
        smoothstep(.025,.19,ray.y)*smoothstep(.0,.91,span);
    vec3 leaf=mix(vec3(.11,.155,.052),vec3(.025,.052,.026),density);
    leaf*=.16+1.2*street_light.x+.09*street_sun.w;
    float keep=wall.a*(1.-weight);
    return vec4((leaf*weight+wall.rgb*keep)/max(.0001,weight+keep),weight+keep);
}
