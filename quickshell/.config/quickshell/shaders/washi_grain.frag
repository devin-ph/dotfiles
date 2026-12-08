#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uSize;
    float uGrainOpacity;
    float uIsLight;
    float uRadius;
};

// Precision-safe polynomial hash (no sin() banding across GPU drivers or large coordinates).
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// Smooth value noise for organic laid kozo paper fibres.
float valueNoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void main() {
    vec2 size = max(uSize, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;

    // Anti-aliased rounded-rectangle SDF clip matching GlassSurface radius.
    float cornerMask = 1.0;
    if (uRadius > 0.5) {
        vec2 halfSize = size * 0.5;
        float r = min(uRadius, min(halfSize.x, halfSize.y));
        vec2 q = abs(px - halfSize) - (halfSize - vec2(r));
        float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
        cornerMask = 1.0 - smoothstep(-0.5, 0.5, dist);
    }

    // 1. Fine 1 px matte mineral grain (zero-mean, static, zero flicker).
    float fine = hash12(floor(px)) - 0.5;

    // 2. Subtle anisotropic kozo paper fibre weave along two gently crossed directions.
    vec2 fibreA = vec2(px.x * 0.085 + px.y * 0.022, px.y * 0.42 - px.x * 0.055);
    vec2 fibreB = vec2(px.x * 0.34 + px.y * 0.095,  px.y * 0.075 - px.x * 0.028);
    float weave = (valueNoise(fibreA) * 0.62 + valueNoise(fibreB) * 0.38) - 0.5;

    // Combined zero-mean organic grain signal.
    float grain = fine * 0.62 + weave * 0.38;
    float strength = clamp(abs(grain) * 2.0 * uGrainOpacity, 0.0, 1.0);
    float alpha = strength * cornerMask * qt_Opacity;

    // Warm unbleached kozo highlight & mineral shadow flecks scaled to Light/Dark polarity.
    vec3 lightFleck = mix(vec3(0.92, 0.89, 0.84), vec3(1.00, 0.99, 0.96), clamp(uIsLight, 0.0, 1.0));
    vec3 darkFleck  = mix(vec3(0.05, 0.04, 0.03), vec3(0.30, 0.26, 0.21), clamp(uIsLight, 0.0, 1.0));
    vec3 rgb = (grain >= 0.0) ? lightFleck : darkFleck;

    // Premultiplied alpha output for Qt6 Scene Graph.
    fragColor = vec4(rgb * alpha, alpha);
}
