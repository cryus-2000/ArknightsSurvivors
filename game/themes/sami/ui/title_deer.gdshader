// 萨米标题页角兽（用户 12-28「有点突兀，和背景不搭」）：原来是发蓝白光的，跟雪原的灰暖调不是一路。
// 现在按逆光画：身体压进石头和冷杉的那几档深灰，朝太阳（右上）的一侧勾一格暖边；影子（shade > 0.5）只用一个颜色。
shader_type canvas_item;

uniform float side = 1.0;    // 帧条朝右 = 1，翻过来 = -1：暖边永远在画面的右上
uniform float shade = 0.0;
uniform float gust = 0.3;    // 风大时蹄子埋进贴地的吹雪里

const vec3 TONE[4] = vec3[4](vec3(0.067, 0.075, 0.098), vec3(0.082, 0.098, 0.133), vec3(0.114, 0.133, 0.173), vec3(0.149, 0.173, 0.224));

float solid(sampler2D tex, vec2 uv) {
	return step(0.5, texture(tex, uv).a);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		COLOR = vec4(0.0);
	} else if (shade > 0.5) {
		COLOR = vec4(0.082, 0.098, 0.145, 0.55 * COLOR.a);
	} else {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		int k = l < 0.76 ? 0 : (l < 0.86 ? 1 : (l < 0.93 ? 2 : (l < 0.985 ? 3 : 1)));
		vec3 col = TONE[k];
		float up = solid(TEXTURE, UV - vec2(0.0, px.y));
		float rt = solid(TEXTURE, UV + vec2(px.x * side, 0.0));
		float dn = solid(TEXTURE, UV + vec2(0.0, px.y));
		float dn2 = solid(TEXTURE, UV + vec2(0.0, px.y * 2.0));
		float lf = solid(TEXTURE, UV - vec2(px.x * side, 0.0));
		float lf2 = solid(TEXTURE, UV - vec2(px.x * side * 2.0, 0.0));
		if (up < 0.5 && dn > 0.5 && dn2 > 0.5) {
			col = vec3(0.592, 0.596, 0.627);   // 背脊
		} else if (rt < 0.5 && lf > 0.5 && lf2 > 0.5) {
			col = vec3(0.337, 0.373, 0.439);   // 朝太阳那侧
		}
		float row = floor(UV.y / px.y);   // 0–63，63 = 脚底
		float k2 = clamp((row - 57.0 + 5.0 * gust) / 7.0, 0.0, 1.0);
		col = mix(col, vec3(0.408, 0.443, 0.518), floor(k2 * 3.0 + 0.5) / 3.0 * 0.62);
		COLOR = vec4(col, COLOR.a);
	}
}
