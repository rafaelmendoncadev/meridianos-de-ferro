shader_type canvas_item;
render_mode unshaded;

uniform bool effects = true;
uniform bool high_quality = true;
uniform float rate = 1.0;

void fragment() {
	vec2 p = UV;
	vec2 q = p - vec2(0.52,0.46);
	float glow = exp(-dot(q * vec2(1.15, 1.08), q * vec2(1.15, 1.08)) * 4.5);
	vec3 tint = mix(vec3(0.022, 0.055, 0.09), vec3(0.060, 0.158, 0.214), glow);
	tint += exp(-pow((p.x - 0.23) + (p.y - 0.49) * 0.8, 2.0) * 42.0) * vec3(0.005, 0.027, 0.031);
	if (effects) {
		vec2 t = p * vec2(9.8, 7.9);
		float contour = sin(t.x * 0.7 + cos(t.y * 0.62) * 1.3) + sin(t.y * 1.18 + sin(t.x * 0.52) * 1.3);
		float lines = 1.0 - smoothstep(0.018, 0.080, abs(fract(contour * 4.1 + TIME * 0.014 * rate) - 0.5));
		tint += lines * vec3(0.014, 0.032, 0.044);
		float grain = fract(sin(dot(floor(p * 1200.0), vec2(12.9898,78.233))) * 43758.5453);
		if (high_quality) {
			tint += (grain - 0.5) * 0.012;
		}
	}
	COLOR = vec4(tint, 1.0);
}
