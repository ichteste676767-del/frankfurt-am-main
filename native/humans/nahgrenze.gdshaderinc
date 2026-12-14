// The same screen-space mask covers the face, back of the head, clothing
// and skin. Each retained pixel still participates in opaque depth tests.
instance uniform float passer_mask=0.0;
bool hide_passer_pixel(vec2 pixel) {
    float grain=fract(52.9829189*fract(dot(floor(pixel),vec2(.06711056,.00583715))));
    return grain<passer_mask;
}
