shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;
// Su (göl, nehir, liman). Doku yok; her şey dünya koordinatından üretilir.
// - Derinlik: ekran derinliğinden (alttaki zemin) metre cinsinden su kalınlığı.
// - Renk: Beer–Lambert emilimi (kırmızı önce söner), dipten kırılan zemin görüntüsü + saçılma rengi.
// - Yüzey: yönlü dalga toplamı + gürültü ayrıntısı; uzakta ayrıntı söner (titreme olmaz).
// - Yansıma: Fresnel ile gökyüzü (ortam) yansıması ve güneş parıltısı (motor ışığı).
// - Kıyı: sığda yumuşak köpük, kıyıya doğru ilerleyen köpük çizgileri, ıslak kenar.

group_uniforms renk;
uniform vec3 emilim = vec3(0.55, 0.16, 0.11);            // metre başına sönüm (R,G,B): kırmızı hızlı söner
uniform vec4 sacilma : source_color = vec4(0.10, 0.25, 0.27, 1.0);   // derin suyun kendi rengi (göl yeşili-mavisi; ışıkla çarpılır)
uniform vec4 sig_renk : source_color = vec4(0.36, 0.45, 0.36, 1.0);  // sığdaki bulanıklık (tortu, yosun)
uniform float bulaniklik = 0.35;                         // sığda tortu payı
uniform float derinlik_carpan = 1.6;                     // harita suları sığ (≤3 m): görsel derinliği büyütür
group_uniforms kopuk;
uniform vec4 kopuk_renk : source_color = vec4(0.86, 0.87, 0.82, 1.0);
uniform float kopuk_gen = 0.45;                          // kıyı köpüğü (metre derinlik)
uniform float kopuk_cizgi = 0.55;                        // kıyıya ilerleyen köpük çizgilerinin gücü
group_uniforms dalga;
uniform float hiz = 0.6;
uniform float dalga_guc = 0.55;
uniform float kirilma = 0.035;
uniform float puruz = 0.06;

uniform sampler2D ekran_derinlik : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D ekran : hint_screen_texture, filter_linear_mipmap;

varying vec3 wp;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// değer gürültüsü + türevleri (normal için)
vec3 gurultu_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	float v = a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y;
	vec2 g = du * (vec2(b - a, c - a) + (a - b - c + d) * u.yx);
	return vec3(v, g);
}

// Yüzey eğimi (dx, dz): yönlü uzun dalgalar + iki katman kayan gürültü. 'ayr' uzakta ayrıntıyı söndürür.
vec2 egim(vec2 p, float t, float ayr) {
	vec2 g = vec2(0.0);
	// uzun dalgalar (rüzgâr yönü kabaca kuzeydoğu)
	const int N = 4;
	vec2 yon[N] = vec2[](vec2(0.8, 0.6), vec2(0.6, 0.8), vec2(0.95, -0.3), vec2(0.3, 0.95));
	float boy[N] = float[](9.0, 5.5, 3.7, 2.3);
	float gen[N] = float[](0.10, 0.07, 0.05, 0.035);
	for (int k = 0; k < N; k++) {
		float w = 6.2832 / boy[k];
		float c = sqrt(9.8 / w);
		float ph = dot(yon[k], p) * w + t * c * w * 0.35;
		float a = gen[k] * (k < 2 ? 1.0 : ayr);
		g += yon[k] * (a * w * cos(ph));
	}
	// ince dalgacıklar
	vec3 n1 = gurultu_d(p * 0.9 + vec2(t * 0.55, t * 0.3));
	vec3 n2 = gurultu_d(p * 2.1 - vec2(t * 0.35, -t * 0.6));
	g += (n1.yz * 0.16 + n2.yz * 0.07) * ayr;
	return g * dalga_guc;
}

vec3 dunya_konum(vec2 uv, float d, mat4 inv_proj, mat4 inv_view) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	return (inv_view * vec4(v.xyz, 1.0)).xyz;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * hiz;
	vec2 p = wp.xz;
	float uzak = length(CAMERA_POSITION_WORLD - wp);
	float ayr = 1.0 - smoothstep(60.0, 260.0, uzak);   // uzakta ince ayrıntı titremesin

	// --- derinlik (kırılmasız) ---
	vec3 zw = dunya_konum(SCREEN_UV, texture(ekran_derinlik, SCREEN_UV).r, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	float kal = max(wp.y - zw.y, 0.0);
	float sig = smoothstep(0.0, 0.25, kal);   // tam kıyıda dalga/kırılma sıfıra iner

	// --- normal ---
	vec2 g = egim(p, t, ayr) * mix(0.35, 1.0, sig);
	vec3 wn = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// --- kırılma: normalle kaydırılmış ekran örneği; önündeki nesneyi (iskele, tekne) yakalarsa iptal ---
	vec2 kay = wn.xz * kirilma * sig * clamp(kal, 0.0, 1.5);
	vec2 uv2 = SCREEN_UV + kay;
	float d2 = texture(ekran_derinlik, uv2).r;
	vec3 zw2 = dunya_konum(uv2, d2, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	if (zw2.y > wp.y) {
		uv2 = SCREEN_UV;
		zw2 = zw;
	}
	float kal2 = max(wp.y - zw2.y, 0.0);
	vec3 dip = textureLod(ekran, uv2, 0.0).rgb;

	// --- Beer–Lambert: göz → dip yolu (dikey kalınlık / bakış eğimi) ---
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float yol = kal2 * derinlik_carpan / max(V.y, 0.25);
	vec3 gecen = exp(-emilim * yol);
	// sığda tortu: dibi hafif bulandırır
	float tortu = bulaniklik * (1.0 - exp(-yol * 0.9));
	vec3 su_ici = mix(dip, sig_renk.rgb * dip * 2.2, tortu);
	vec3 kirilan = su_ici * gecen;          // dipten gelen (ekran görüntüsü zaten ışıklı)
	vec3 sac = sacilma.rgb * (1.0 - gecen);  // suyun kendi rengi: sahne ışığıyla aydınlanır (gece kararır)

	// --- kıyı köpüğü ---
	float gn = gurultu_d(p * 0.7 + vec2(t * 0.9, -t * 0.4)).x;
	float gn2 = gurultu_d(p * 2.3 - vec2(t * 1.3, t * 0.5)).x;
	float kenar = 1.0 - smoothstep(kopuk_gen * (0.55 + 0.7 * gn) * 0.6, kopuk_gen * (0.55 + 0.7 * gn), kal);
	// kıyıya doğru ilerleyen çizgiler: derinlikle fazlanır, zamanla kıyıya kayar, gürültüyle kırılır
	float cz = sin(kal * 9.0 + t * 2.6 + gn * 3.0) * 0.5 + 0.5;
	float cizgi = smoothstep(0.82, 0.95, cz) * (1.0 - smoothstep(0.2, kopuk_gen * 3.2, kal)) * smoothstep(0.35, 0.65, gn2) * kopuk_cizgi;
	float kpt = clamp(max(kenar * smoothstep(0.25, 0.55, gn2 + 0.25), cizgi), 0.0, 1.0);
	// ıslak kenar: en kıyıda renk biraz koyulur
	kirilan *= mix(1.0, 0.82, (1.0 - smoothstep(0.0, 0.12, kal)) * (1.0 - kpt));

	// --- çıktı: kırılan dip -> EMISSION (ışık iki kez uygulanmasın); suyun rengi ve köpük -> ALBEDO (ışıklı) ---
	ALBEDO = mix(sac, kopuk_renk.rgb, kpt * 0.9);
	EMISSION = kirilan * (1.0 - kpt * 0.9);
	ROUGHNESS = mix(puruz + (1.0 - ayr) * 0.06, 0.9, kpt);
	SPECULAR = mix(0.32, 0.1, kpt);   // Fresnel motor tarafından (schlick): sığ açıda gökyüzü yansıması artar
	METALLIC = 0.0;
	// kıyıda çizgiyi yumuşat (zemin ile su arası sert kesilmesin)
	ALPHA = clamp(smoothstep(0.0, 0.05, kal) + kpt, 0.0, 1.0);
}
