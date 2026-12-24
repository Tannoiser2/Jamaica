shader_type spatial;
// Il tabellone: la terra resta il disegno originale, il mare si muove (onde, riflessi, schiuma sulla riva).
uniform sampler2D tab : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ril : filter_linear, repeat_disable;
uniform float notte = 0.0;
uniform float luce = 0.92;
varying vec2 pw;

void vertex() {
	pw = VERTEX.xz;
	float w = texture(ril, UV).g;
	VERTEX.y += w * 0.018 * (sin(TIME * 1.1 + pw.x * 1.7) + sin(TIME * 0.8 + pw.y * 2.1 + pw.x * 0.6));
}

void fragment() {
	vec4 r = texture(ril, UV);
	float w = smoothstep(0.35, 0.8, r.g);
	float t = TIME;
	vec2 g = vec2(cos(pw.x * 3.1 + t * 1.3 + pw.y * 1.2) + 0.7 * cos(pw.x * 6.3 - t * 1.7 + pw.y * 4.1),
		cos(pw.y * 3.7 + t * 1.1 - pw.x * 1.4) + 0.7 * cos(pw.y * 7.1 + t * 1.5 + pw.x * 3.3));
	vec3 c = texture(tab, UV + g * w * 0.00045).rgb;
	float a = sin(pw.x * 4.2 + sin(pw.y * 3.1 + t * 0.7) * 1.4 + t * 0.6);
	float b = sin(pw.y * 5.3 + sin(pw.x * 3.7 - t * 0.6) * 1.5 - t * 0.5);
	float caust = pow(1.0 - abs(a * b), 9.0);
	c += w * caust * 0.055 * vec3(0.8, 1.0, 1.0);
	float schiuma = smoothstep(0.50, 0.72, r.b + 0.13 * sin(t * 0.9 + pw.x * 2.3 + pw.y * 1.9)) * (0.6 + 0.4 * sin(pw.x * 19.0 + sin(pw.y * 23.0 + t)));
	c = mix(c, vec3(0.92, 0.97, 0.95), clamp(schiuma, 0.0, 1.0) * w * 0.34);
	c = mix(c, c * vec3(0.60, 0.70, 1.0), notte * 0.48);
	// le sabbie chiare non devono bruciare
	float chiaro = dot(c, vec3(0.3, 0.59, 0.11));
	c *= 1.0 - 0.20 * smoothstep(0.38, 0.95, chiaro);
	ALBEDO = c * luce;
	vec3 n = normalize(vec3(-g.x * 0.05, 1.0, -g.y * 0.05));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n, 0.0)).xyz, w));
	ROUGHNESS = mix(0.95, 0.34, w);
	SPECULAR = mix(0.1, 0.42, w);
}
