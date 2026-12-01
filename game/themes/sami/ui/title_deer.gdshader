// 萨米标题页角兽：融进中景（11-25 退回改）——乘中景色调、亮度封顶（不比 Logo 亮）、按远近混一点大气色；
// 外圈 1 美术像素冷深色描边（11-25 第四次：浅色雪原上角兽对比不够，1280×720 整屏要一眼看到）。
shader_type canvas_item;

uniform vec3 tint = vec3(0.97, 0.99, 1.0);   // 中景色调：比周围雪面高一档
uniform float cap = 0.92;                    // 亮度上限：Logo 是近白，角兽压在它下面
uniform vec3 haze = vec3(0.58, 0.64, 0.72);  // 大气色（中景雾）
uniform float haze_amt = 0.06;               // 大气透视量（GDScript 按离镜头远近给）
uniform vec4 rim = vec4(0.18, 0.23, 0.31, 0.85);   // 描边色

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float n = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		COLOR = n > 0.5 ? vec4(rim.rgb, rim.a * COLOR.a) : vec4(0.0);
	} else {
		vec3 col = min(c.rgb * tint, vec3(cap));
		col = mix(col, haze, haze_amt);
		COLOR = vec4(col, c.a * COLOR.a);
	}
}
