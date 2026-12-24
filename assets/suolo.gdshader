shader_type spatial;
// Il suolo delle isole, ridipinto da tools/isole.py; sotto il pelo dell'acqua si bagna e si scurisce.
uniform sampler2D suolo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float notte = 0.0;
varying float alt;

void vertex() {
	alt = VERTEX.y;
}

void fragment() {
	vec3 c = texture(suolo, UV).rgb;
	c *= mix(0.62, 1.0, smoothstep(0.0, 0.06, alt));
	c = mix(c, c * vec3(0.60, 0.70, 1.0), notte * 0.48);
	float chiaro = dot(c, vec3(0.3, 0.59, 0.11));
	c *= 1.0 - 0.16 * smoothstep(0.45, 0.95, chiaro);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
}
