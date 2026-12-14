// Weltkoordinaten, ein Windfeld für Rinde, Laub und Schatten.
uniform float rain : hint_range(0.,1.);
uniform float daylight : hint_range(0.,1.) = 1.;
const vec2 wind_dir = vec2(-.93969,-.34202);
// Vorwärtsstreuung zum Auge. Die Lichtenergie und den tatsächlichen
// Schatten berechnet die Engine anschließend über BACKLIGHT.
float tree_transmission(vec3 ray,vec4 sun){
    float alignment=dot(ray,sun.xyz)*inversesqrt(max(.0001,dot(ray,ray)));
    return sun.w*smoothstep(.52,.989,alignment);
}
float crown_wave(vec2 xz){
    float p=dot(xz,wind_dir);
    float t=TIME*(1.+rain*.37);
    float front=sin(.201*p-.885*t+sin(.095*xz.y+.71*t));
    float stem=sin(.337*p-1.534*t+.776*front);
    return (.53+.41*front+.23*stem)*(1.+rain*1.28);
}
vec3 bend_with_gust(vec3 p,vec2 origin,out float wind){
    wind=crown_wave(mix(origin,p.xz,.136));
    // Der Stamm ist am Boden starr. Mit der Ausladung nehmen das
    // Nachschwingen und die vertikale Bewegung der Enden allmählich zu.
    vec2 arm=p.xz-origin;
    float flex=smoothstep(.37,29.,dot(arm,arm))*smoothstep(2.54,5.25,p.y);
    // Nach einer Böe schwingen die langen Seitenäste noch nach, auch
    // quer zur Windrichtung. Die Last am Zweig folgt seiner Ausladung.
    float wave=sin(dot(p,vec3(.791,1.014,.463))+TIME*(1.79+.41*rain)+wind);
    float sway=flex*(.018+.016*rain+.024*wind)*wave;
    vec2 side=vec2(-wind_dir.y,wind_dir.x);
    vec2 drift=wind_dir*(wind*smoothstep(2.46,16.9,p.y)*.154+sway);
    p.xz+=drift+side*(sway*dot(arm,side)*.118);
    p.y-=sway*dot(arm,wind_dir)*.144;
    return p;
}
vec3 bend(vec3 p,vec2 origin){
    float gust;
    return bend_with_gust(p,origin,gust);
}
float tree_seed(vec2 origin){
    vec3 a=fract(origin.xyx*vec3(.153,.217,.092));
    a+=dot(a,a.yzx+11.17);
    return fract((a.x+a.y)*a.z);
}
