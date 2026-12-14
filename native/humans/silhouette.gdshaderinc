// The two far surfaces use the same scan. CUSTOM0.xy is garment division
// and skin/shoe protection on those triangles, even inside a merged outfit.
uniform vec3 top_tint = vec3(1.);
uniform vec3 bottom_tint = vec3(1.);
instance uniform float wet = 0.;

void street_scan(vec3 base, vec3 zone, vec3 world_n, float facing,
                 out vec3 albedo, out float roughness, out float specular, out float occlusion){
    vec3 dye=mix(top_tint,bottom_tint,zone.x);
    vec3 weights=vec3(.213,.715,.072);
    float luminance=dot(base,weights);
    float dark=1.-smoothstep(.012,.11,luminance);
    float root=sqrt(luminance);
    vec3 cloth=base+.046*root*dark*mix(vec3(.94,.97,1.),base/max(.006,luminance),.48);
    cloth=mix(cloth,vec3(clamp(root,.11,1.)),.09)*dye;
    // Carry the broad grazing highlight and directional rain response
    // through the atlas switch. The small photo already contains creases.
    float rim=1.-clamp(abs(facing),.0,1.);
    cloth+=vec3(.022,.024,.027)*rim*rim*(1.-.62*wet);
    float pale=smoothstep(.23,.89,dot(cloth,weights));
    float skin=smoothstep(.021,.085,base.r-base.g)*smoothstep(.067,.18,base.r);
    vec3 exposed=base*(.94-skin*(.124+.14*smoothstep(.19,.62,luminance)));
    float damp=wet*(.63+.37*smoothstep(-.4,.34,world_n.y));
    float fabric=1.-zone.y;
    vec3 colour=mix(cloth*(1.-.235*pale),exposed,zone.y);
    // Z transfers the measured cavities from the same dressed body.
    // No additional sampler, screen-space pass or light is required.
    occlusion=1.-.72*zone.z;
    colour*=1.-zone.z*mix(.30,.19,fabric);
    albedo=colour*mix(vec3(.94,.93,.92),vec3(.65,.665,.71),damp*fabric);
    roughness=mix(.78,.59,zone.y)-damp*mix(.124,.231,fabric);
    specular=mix(.31,mix(.384,.325,zone.x),fabric)+.032*damp;
}
