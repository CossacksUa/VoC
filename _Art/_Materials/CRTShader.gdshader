shader_type canvas_item;
render_mode unshaded;

// CRT Monitor Shader with Glitch Effects
// Based on classic CRT simulation + glitch corruption for stress visualization

uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.15;
uniform float scanline_speed : hint_range(0.0, 10.0) = 2.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.3;
uniform float curvature : hint_range(0.0, 0.1) = 0.02;
uniform float chromatic_aberration : hint_range(0.0, 0.05) = 0.0;
uniform float noise_amount : hint_range(0.0, 1.0) = 0.02;
uniform float flicker_speed : hint_range(0.0, 50.0) = 15.0;

varying vec2 uv;

void fragment() {
    uv = UV;

    // Screen curvature (barrel distortion)
    vec2 center = uv - 0.5;
    float dist = length(center);
    float distortion = 1.0 + curvature * dist * dist;
    uv = center * distortion + 0.5;

    // Base color from texture (UI content)
    vec4 col = texture(TEXTURE, uv);

    // Scanlines
    float scanline = sin(uv.y * 800.0 + TIME * scanline_speed) * 0.5 + 0.5;
    col.rgb *= mix(1.0, 1.0 - scanline_strength, scanline);

    // Vignette
    float vignette = 1.0 - vignette_strength * smoothstep(0.3, 0.8, dist * 2.0);
    col.rgb *= vignette;

    // Chromatic aberration (RGB shift)
    if (chromatic_aberration > 0.0) {
        vec2 ca_offset = center * chromatic_aberration;
        float r = texture(TEXTURE, uv + ca_offset).r;
        float g = texture(TEXTURE, uv).g;
        float b = texture(TEXTURE, uv - ca_offset).b;
        col.rgb = vec3(r, g, b);
    }

    // Noise/grain
    if (noise_amount > 0.0) {
        float noise = hash(uv * 100.0 + TIME * 10.0) * 2.0 - 1.0;
        col.rgb += noise * noise_amount;
    }

    // Flicker
    float flicker = sin(TIME * flicker_speed) * 0.5 + 0.5;
    col.rgb *= mix(1.0, 0.98, flicker * 0.1);

    // === GLITCH EFFECTS (driven by stress) ===
    if (glitch_intensity > 0.0) {
        // Horizontal line displacement
        float glitch_line = floor(uv.y * 200.0);
        float glitch_seed = hash(glitch_line * 17.0 + TIME * 5.0);
        float glitch_trigger = step(1.0 - glitch_intensity * 0.1, glitch_seed);

        if (glitch_trigger > 0.5) {
            float shift = (hash(glitch_line * 23.0 + TIME * 3.0) * 2.0 - 1.0) * glitch_intensity * 0.1;
            uv.x += shift;
            col = texture(TEXTURE, uv);
        }

        // Random color channel corruption
        if (hash(TIME * 7.0) < glitch_intensity * 0.05) {
            int channel = int(hash(TIME * 11.0) * 3.0);
            if (channel == 0) col.r = hash(uv * 50.0 + TIME);
            else if (channel == 1) col.g = hash(uv * 50.0 + TIME);
            else col.b = hash(uv * 50.0 + TIME);
        }

        // Vertical tear lines
        if (hash(TIME * 13.0) < glitch_intensity * 0.02) {
            float tear_x = hash(TIME * 17.0);
            float tear_width = 0.02 * glitch_intensity;
            float tear_mask = smoothstep(tear_x, tear_x + tear_width, uv.x) * smoothstep(tear_x + tear_width, tear_x, uv.x);
            col.rgb = mix(col.rgb, vec3(1.0, 0.0, 1.0), tear_mask * glitch_intensity);
        }

        // Text corruption simulation (random character blocks)
        if (glitch_intensity > 0.5) {
            vec2 block_uv = floor(uv * vec2(80.0, 24.0));
            float block_noise = hash(block_uv + TIME * 2.0);
            if (block_noise < glitch_intensity * 0.01) {
                // Corrupt this character cell
                col.rgb = vec3(hash(block_uv * 1.7), hash(block_uv * 2.3), hash(block_uv * 3.1));
            }
        }
    }

    // Green phosphor tint (terminal aesthetic)
    col.rgb = mix(col.rgb, col.rgb * vec3(0.2, 1.0, 0.3), 0.15);

    // Slight gamma correction for CRT feel
    col.rgb = pow(col.rgb, vec3(0.9));

    COLOR = col;
}

// Hash functions for noise
float hash(float x) {
    return fract(sin(x * 12.9898) * 43758.5453);
}

float hash(vec2 v) {
    return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453);
}

float hash(vec3 v) {
    return fract(sin(dot(v, vec3(12.9898, 78.233, 53.539))) * 43758.5453);
}