shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.38, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float thickness = 0.14;

void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv) * 2.0;
	float radius = 0.12 + progress * 0.86;
	float ring = smoothstep(thickness, 0.0, abs(d - radius));
	float core = smoothstep(0.55, 0.0, d) * (1.0 - progress);
	float fade = 1.0 - progress;
	float alpha = (ring * 0.9 + core) * fade;
	COLOR = vec4(tint.rgb, alpha * tint.a);
}
