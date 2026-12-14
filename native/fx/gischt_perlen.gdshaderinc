// The directional source represents a much wider patch of sky through
// heavy rain. Only broaden reflections toward that patch. Leave practical
// lights, dry weather and residual water after the shower unchanged.
float rain_glare(vec3 ray,float film) {
    float overcast=street_light.x*smoothstep(.43,.82,film)*(1.-smoothstep(.86,3.7,street_sun.w));
    return overcast*smoothstep(.76,.958,dot(ray,street_sun.xyz));
}

// Sample small water caps in undeformed body space. Intersecting a 3D
// distribution avoids a UV seam or a stretched patch at the window pillars.
// xy = area-weighted slope in view space, z = filtered coverage.
vec3 water_caps(vec3 p,vec3 dx,vec3 dy,float pixel) {
    vec3 id=floor(p);
    vec4 r=fract(id.xyzz*vec4(.1031,.1030,.0973,.1099));
    r+=dot(r,r.wzxy+33.33);
    r=fract((r.xxzy+r.yzzw)*r.zywx);
    float bead_radius=.094+.152*r.w;
    vec3 center=.5+(r.xyz-.5)*(.89-2.*bead_radius);
    // A few of the larger beads leave a taper above the round lower lip.
    float run=smoothstep(.72,.97,r.w)*smoothstep(.35,.91,r.y);
    center.y=mix(center.y,.32,run);
    vec3 q=fract(p)-center;
    float tail=run*smoothstep(.02,.23,q.y);
    q.y*=1.-.49*tail;
    q.xz*=1.+.69*tail;
    float blur=max(.018,.58*pixel);
    float mask=1.-smoothstep(bead_radius-blur,bead_radius+blur,length(q));
    mask*=min(1.,bead_radius/blur)*(1.-smoothstep(.205,.55,pixel));
    vec2 gradient=vec2(dot(dx,q),-dot(dy,q));
    gradient/=max(vec2(.0001),bead_radius*vec2(length(dx),length(dy)));
    return vec3(clamp(gradient,vec2(-1.),vec2(1.)),1.)*mask;
}

vec3 beading(vec3 body,float plate,float film,float scale) {
    vec3 p=body*vec3(31.,23.,31.)*scale+vec3(1.3,4.7,8.2)+mod(plate,59.);
    vec3 dx=dFdx(p),dy=dFdy(p);
    float pixel=max(length(dx),length(dy));
    if(pixel>=.55)return vec3(0.);
    vec3 caps=water_caps(p,dx,dy,pixel);
    if(pixel<.22){
        vec3 fine=water_caps(p*2.5+7.13,dx*2.5,dy*2.5,pixel*2.5);
        caps+=.74*fine*(1.-caps.z);
    }
    return caps*smoothstep(.025,.73,film);
}

// Integrate the bright and dark hemispheres of each tiny lens over the
// existing street reflection. Keep the expensive wall ray smooth and single.
vec4 wet_reflection(vec4 street,vec3 caps,float day) {
    float amount=caps.z;
    float sky=smoothstep(-.43,.67,caps.y/max(.0001,amount));
    vec3 dome=mix(vec3(.098,.123,.16),vec3(.65,.79,.96),day);
    vec3 lens=dome*(.045+1.23*sky);
    float base=street.a*(1.-amount);
    float alpha=base+amount;
    return vec4((street.rgb*base+lens*amount)/max(.0001,alpha),alpha);
}
