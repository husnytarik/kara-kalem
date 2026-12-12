shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;
// Su (göl, nehir, liman): stilize. Derinliğe göre kademeli renk, kıyıda sert köpük çizgisi, hafif dalga parıltısı.
// Doku yok; her şey dünya koordinatından üretilir. Derinlik, ekran derinliğinden (altındaki zemin) hesaplanır.
uniform vec4 derin : source_color = vec4(0.17, 0.35, 0.46, 1.0);
uniform vec4 sig : source_color = vec4(0.38, 0.60, 0.63, 1.0);
uniform vec4 kopuk : source_color = vec4(0.88, 0.85, 0.76, 1.0);
uniform float derinlik_olcek = 2.6;   // bu kadar metrede tam koyu
uniform float kopuk_gen = 0.55;       // kıyı köpüğü kalınlığı (metre derinlik)
uniform float hiz = 0.35;
uniform sampler2D ekran_derinlik : hint_depth_texture, filter_linear_mipmap;

varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float gurultu(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float dalga(vec2 p, float t) {
	return gurultu(p * 0.12 + vec2(t, t * 0.6)) * 0.6 + gurultu(p * 0.31 - vec2(t * 0.8, -t * 0.5)) * 0.4;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * hiz;
	vec2 p = wp.xz;
	float n = dalga(p, t);
	// dalga normali (sonlu fark)
	float e = 0.6;
	float nx = dalga(p + vec2(e, 0.0), t);
	float nz = dalga(p + vec2(0.0, e), t);
	vec3 wn = normalize(vec3((n - nx) * 0.45, 1.0, (n - nz) * 0.45));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// altındaki zeminin dünya yüksekliği -> su derinliği
	float d = texture(ekran_derinlik, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	vec3 zw = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
	float kal = max(wp.y - zw.y, 0.0);
	float k = clamp(kal / derinlik_olcek, 0.0, 1.0);
	// derinliğe göre yumuşak renk (arazi 8-bit olduğundan bantlama yapılmaz: kare kare basamak verir)
	vec3 col = mix(sig.rgb, derin.rgb, smoothstep(0.0, 1.0, k));
	// seyrek, yumuşak ışık lekeleri (fırça darbesi havası)
	float lk = gurultu(p * 0.05 + vec2(t * 0.4, -t * 0.25));
	col = mix(col, kopuk.rgb, smoothstep(0.62, 0.7, n) * smoothstep(0.45, 0.6, lk) * 0.1);
	// kıyı köpüğü: dalgalı, sert kenarlı
	float kg = kopuk_gen * (0.6 + 0.8 * gurultu(p * 0.5 + vec2(t * 1.5, 0.0)));
	float kp = 1.0 - step(kg, kal);
	float kp2 = (1.0 - step(kg * 1.9, kal)) * step(0.55, gurultu(p * 1.3 - vec2(0.0, t * 2.0)));
	float kpt = max(kp, kp2 * 0.6);
	col = mix(col, kopuk.rgb, kpt * 0.85);

	ALBEDO = col;
	ROUGHNESS = mix(0.5, 0.95, kpt);
	SPECULAR = 0.25;
	METALLIC = 0.0;
	ALPHA = max(mix(0.72, 0.96, smoothstep(0.0, 0.6, k)), kpt * 0.9);
}
