#version 320 es

// Homunculus Matrix Rain — cinematic post-processing shader.
//
// Effects: bloom glow, CRT scanlines, chromatic aberration,
// phosphor trail persistence, vignette. Single-pass GPU composite.

precision highp float;

#include <flutter/runtime_effect.glsl>

// Auto-injected by Flutter's ImageFilter.shader:
uniform vec2 u_size;           // Texture dimensions
uniform sampler2D u_content;   // Rendered rain texture

// User-controlled:
uniform float u_time;          // Elapsed seconds (animated)

layout(location = 0) out vec4 frag_color;

// ── Bloom: weighted blur on bright pixels (unrolled, SkSL-safe) ──
vec3 bloomSample(vec2 uv, vec2 texel, float o, float w, inout float total) {
    vec2 dx = vec2(o * texel.x, 0.0);
    vec2 dy = vec2(0.0, o * texel.y);
    vec3 s = texture(u_content, uv + dx).rgb * w
           + texture(u_content, uv - dx).rgb * w
           + texture(u_content, uv + dy).rgb * w
           + texture(u_content, uv - dy).rgb * w;
    total += w * 4.0;
    return s;
}

vec3 bloom(vec2 uv, vec2 texel) {
    float total = 0.0;
    vec3 sum = bloomSample(uv, texel, 0.0, 0.25, total)
             + bloomSample(uv, texel, 1.5, 0.20, total)
             + bloomSample(uv, texel, 3.0, 0.15, total)
             + bloomSample(uv, texel, 5.0, 0.08, total)
             + bloomSample(uv, texel, 7.0, 0.04, total);
    sum /= total;

    // Only bloom bright pixels (threshold)
    float brightness = dot(sum, vec3(0.299, 0.587, 0.114));
    float knee = smoothstep(0.08, 0.35, brightness);
    return sum * knee * 1.8;
}

// ── Scanlines: CRT horizontal line pattern ───────────────────────
float scanline(vec2 uv) {
    float line = sin((uv.y * u_size.y * 0.5) + u_time * 0.3);
    // Subtle: darkens by ~8% on the troughs
    return 1.0 - 0.08 * (0.5 + 0.5 * line);
}

// ── Chromatic aberration: RGB channel split ──────────────────────
vec3 chromatic(vec2 uv, vec2 texel) {
    // Aberration increases toward edges
    vec2 center = uv - 0.5;
    float dist = length(center);
    float intensity = dist * dist * 3.0; // quadratic falloff from center

    vec2 offset = center * intensity * texel * 8.0;

    float r = texture(u_content, uv + offset).r;
    float g = texture(u_content, uv).g;
    float b = texture(u_content, uv - offset).b;
    return vec3(r, g, b);
}

// ── Phosphor persistence: vertical smear below bright pixels ─────
vec3 phosphor(vec2 uv, vec2 texel) {
    vec3 trail = vec3(0.0);
    // Sample pixels above (they fell from above, trail lingers below)
    for (int i = 1; i <= 6; i++) {
        float fi = float(i);
        vec2 above = uv - vec2(0.0, fi * texel.y * 2.5);
        vec3 s = texture(u_content, above).rgb;
        float brightness = dot(s, vec3(0.299, 0.587, 0.114));
        // Exponential decay for the trail
        float fade = exp(-fi * 0.5) * 0.15;
        trail += s * fade * smoothstep(0.05, 0.2, brightness);
    }
    return trail;
}

// ── Vignette: darken edges ───────────────────────────────────────
float vignette(vec2 uv) {
    vec2 center = uv - 0.5;
    float dist = dot(center, center); // squared distance
    // Smooth darkening: 1.0 at center, ~0.6 at corners
    return 1.0 - dist * 0.8;
}

// ── Heat haze: subtle wave distortion for depth ─────────────────
vec2 heatHaze(vec2 uv) {
    // Two overlapping sine waves at different frequencies
    float wave1 = sin(uv.y * 25.0 + u_time * 0.8) * 0.0008;
    float wave2 = sin(uv.y * 40.0 - u_time * 0.5 + uv.x * 10.0) * 0.0004;
    // Stronger near bottom (heat rises)
    float strength = uv.y * uv.y;
    return uv + vec2((wave1 + wave2) * strength, 0.0);
}

// ── Main composite ──────────────────────────────────────────────
void main() {
    vec2 uv = FlutterFragCoord().xy / u_size;

    #ifdef IMPELLER_TARGET_OPENGLES
    uv.y = 1.0 - uv.y;
    #endif

    // Apply heat haze distortion
    uv = heatHaze(uv);

    vec2 texel = 1.0 / u_size;

    // Base color with chromatic aberration
    vec3 color = chromatic(uv, texel);

    // Add bloom glow
    vec3 glow = bloom(uv, texel);
    color += glow;

    // Add phosphor persistence trails
    color += phosphor(uv, texel);

    // Apply scanlines
    color *= scanline(uv);

    // Apply vignette
    color *= vignette(uv);

    // Subtle pulsing glow (whole image breathes slightly)
    float pulse = 1.0 + 0.03 * sin(u_time * 1.5);
    color *= pulse;

    // Preserve original alpha, boost slightly for glow
    float alpha = texture(u_content, uv).a;
    alpha = min(1.0, alpha * 1.2 + dot(glow, vec3(0.33)) * 0.5);

    frag_color = vec4(color, alpha);
}
