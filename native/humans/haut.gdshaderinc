uniform vec4 scan_balance=vec4(1.,1.,1.,.0);

// Return to the scan's distant response well before the street swaps to
// the small baked atlas. Both sides of the collar use the same distance.
float portrait_weight(vec3 position){
    return 1.-smoothstep(3.74,9.43,length(position));
}

// The scan and the frontal photograph were exposed separately. Bring the
// pale scan back to the same white point on both sides of their shared UV
// cuts. Retain the local complexion, the cool tones of stubble and the ears.
float scan_skin(vec3 c){
    return smoothstep(.018,.088,c.r-c.b)*smoothstep(.064,.184,c.r);
}
vec3 scan_colour(vec3 c,float tissue){
    float ash=1.-smoothstep(.24,.56,(c.r-c.b)/(.046+c.r));
    float pale=smoothstep(.15,.83,dot(c,vec3(.27,.58,.15)));
    vec3 tint=vec3(.018,-.095,-.056)+vec3(.043,-.092,-.105)*ash;
    return c*mix(vec3(1.),(1.+tint-.249*pale)*scan_balance.rgb,tissue);
}
