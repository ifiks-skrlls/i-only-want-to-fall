shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform vec4 bubble_tint : source_color = vec4(0.55, 0.85, 0.92, 1.0);
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);
	ALBEDO = mix(bubble_tint.rgb, vec3(0.93, 0.98, 1.0), rim * 0.65);
	ALPHA = 0.035 + rim * 0.48;
}
