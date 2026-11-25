// 萨米标题页角兽：融进中景景深（11-25 退回改）——乘中景色调、亮度封顶（不比 Logo 亮）、按距离混大气色（越远越灰越淡）。
shader_type canvas_item;

uniform vec3 tint = vec3(0.92, 0.95, 0.99);  // 中景色调（雪原灰蓝）：比周围雪面高一档
uniform float cap = 0.88;                    // 亮度上限：Logo 是近白，角兽压在它下面
uniform vec3 haze = vec3(0.58, 0.64, 0.72);  // 大气色（中景雾）
uniform float haze_amt = 0.12;                // 大气透视量（GDScript 按离镜头远近给）

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 col = min(c.rgb * tint, vec3(cap));
	col = mix(col, haze, haze_amt);
	COLOR = vec4(col, c.a * COLOR.a);
}
