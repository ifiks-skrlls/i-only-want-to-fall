shader_type sky;

uniform vec4 top_tint : source_color = vec4(0.3, 0.5, 0.7, 1.0);
uniform vec4 horizon_tint : source_color = vec4(0.8, 0.9, 0.9, 1.0);
uniform vec4 ground_tint : source_color = vec4(0.3, 0.4, 0.5, 1.0);
uniform vec3 sun_dir = vec3(0.0, 0.35, -0.94);
uniform vec4 sun_tint : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float sun_radius = 0.055;
uniform float sun_strength = 1.0;
uniform vec3 moon_dir = vec3(0.5, 0.2, 0.8);
uniform vec4 moon_tint : source_color = vec4(0.8, 0.9, 1.0, 1.0);
uniform float moon_radius = 0.075;
uniform float moon_strength = 0.0;
uniform vec3 moon_light_dir = vec3(0.0, 0.0, -1.0);
uniform vec3 other_dir = vec3(-0.5, 0.25, -0.8);
uniform float other_radius = 0.028;
uniform float other_strength = 0.0;
// 0.11.0 detail layer: far cloud banks and two thin planetary rings. Set to 0 to disable.
uniform float detail_amount = 1.0;
uniform vec2 cloud_offset = vec2(0.0);
uniform vec3 ring_normal = vec3(0.0, 0.42, 0.91);
uniform vec4 cloud_tint : source_color = vec4(0.92, 0.96, 0.98, 1.0);
uniform vec4 ring_tint : source_color = vec4(0.86, 0.80, 0.70, 1.0);

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(cell);
	float b = hash2(cell + vec2(1.0, 0.0));
	float c = hash2(cell + vec2(0.0, 1.0));
	float d = hash2(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float disc(vec3 ray, vec3 direction, float radius) {
	return smoothstep(cos(radius + 0.002), cos(max(radius - 0.002, 0.001)), dot(ray, direction));
}

vec3 moon_color(vec3 ray, vec3 direction, float radius, vec3 tint, vec3 light_dir) {
	// Reconstruct the visible spherical surface in a local angular disc.
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), direction));
	vec3 up = cross(direction, side);
	vec2 uv = vec2(dot(ray, side), dot(ray, up)) / max(sin(radius), 0.001);
	float z = sqrt(max(0.0, 1.0 - dot(uv, uv)));
	vec3 normal = normalize(side * uv.x + up * uv.y - direction * z);
	float light = 0.22 + 0.78 * max(dot(normal, light_dir), 0.0);
	float band = 0.93 + 0.07 * sin(uv.y * 17.0 + sin(uv.x * 8.0));
	return tint * light * band;
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	float elevation = ray.y;
	vec3 background = mix(horizon_tint.rgb, top_tint.rgb, pow(clamp(elevation, 0.0, 1.0), 0.48));
	background = mix(background, ground_tint.rgb, pow(clamp(-elevation, 0.0, 1.0), 0.62));
	float glow = pow(max(dot(ray, sun_dir), 0.0), 26.0) * 0.18 * sun_strength;
	background += sun_tint.rgb * glow;
	if (detail_amount > 0.0 && elevation > -0.02) {
		// Far cloud banks: planar noise on the dome only; no geometry, lights or collision.
		vec2 uv = ray.xz / (ray.y + 0.45) * 1.4 + cloud_offset;
		float density = value_noise(uv) * 0.62 + value_noise(uv * 2.7) * 0.38;
		float banks = smoothstep(0.55, 0.80, density) * smoothstep(-0.02, 0.22, elevation);
		background = mix(background, cloud_tint.rgb, banks * 0.42 * detail_amount);
		// Planetary rings: a soft band and a thinner one offset from it.
		float across = dot(ray, ring_normal);
		float ring = smoothstep(0.085, 0.0, abs(across)) * 0.30 + smoothstep(0.018, 0.0, abs(across - 0.16)) * 0.22;
		background = mix(background, ring_tint.rgb, clamp(ring, 0.0, 1.0) * detail_amount);
	}
	float solar = disc(ray, sun_dir, sun_radius) * sun_strength;
	background = mix(background, sun_tint.rgb, solar);
	float lunar = disc(ray, moon_dir, moon_radius) * moon_strength;
	if (lunar > 0.0) {
		background = mix(background, moon_color(ray, moon_dir, moon_radius, moon_tint.rgb, moon_light_dir), lunar);
	}
	float satellite = disc(ray, other_dir, other_radius) * other_strength;
	if (satellite > 0.0) {
		background = mix(background, moon_color(ray, other_dir, other_radius, moon_tint.rgb * vec3(1.0, 0.87, 0.78), moon_light_dir), satellite);
	}
	COLOR = background;
}
