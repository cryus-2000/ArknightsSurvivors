shader_type canvas_item;
// 全屏后期：辉光（bloom）、水下滤镜（色差 + 暗角 + 焦散光斑）、亮度、观感曲线（render/look，scripts/render/look.gd）、受伤红边
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float bloom = 0.0;          // 0 关；0.4 左右为标准
uniform float bloom_threshold = 0.84;
uniform float filter_on = 0.0;      // 水下滤镜开关
uniform float aberration = 1.0;     // 色差强度（像素）
uniform float vignette = 0.14;
uniform float caustics = 0.07;
uniform float brightness = 1.0;
// 观感曲线（render/look ≥ 3 / 4；缺省值 = 不改）：亮度高光软肩、黑位、暗部伽马、饱和度
uniform float shoulder = 0.0;       // >0：乘亮度后超过它的部分按指数软肩压回 1 以内（亮度 > 1 时白色不再硬截）
uniform float black_pt = 0.0;       // 黑位：减掉后重新拉伸到 0–1
uniform float toe = 1.0;            // 暗部伽马（>1 压暗部），只作用在亮度 < pivot 的像素，按亮度缩放保色相
uniform float pivot = 0.35;
uniform float sat = 0.0;            // 饱和度增量（0.1 = +10%，按鲜艳度：灰的多加、已饱和 / 高光少加）
uniform float hurt = 0.0;           // 0..1 受伤红边
uniform float desat = 0.0;
uniform vec4 wave = vec4(0.5, 0.5, -1.0, 0.0);
uniform float wave_desat = 0.6;          // 0..1 去色（最终 Boss 击破演出）
uniform float time = 0.0;
// 失色区（10-25 拉普兰德 S3「噤声」，ob_summon._mark_draw 写）：屏幕 uv 椭圆（x 按宽高比校正、y 按 zone_ratio 压扁）内去色；
// zone_hole = 施放者本人（uv 中心 + 半径）保留颜色
uniform float zone_amt = 0.0;
uniform vec2 zone_c = vec2(0.5);
uniform float zone_r = 0.0;
uniform float zone_ratio = 0.6;
uniform vec3 zone_hole = vec3(0.5, 0.5, 0.0);
uniform bool zone_mask_on = false;
uniform sampler2D zone_mask : filter_nearest, repeat_disable;

// 引力透镜（11-07 安洁莉娜终结技黑洞版，ult/an_fine = 2；ult_an_fine.gd lens_tick 写）：lens.xy 屏幕 uv 中心、z 视界半径（屏高为单位）、w 强度 0..1；
// lens2.x 透镜外缘（视界半径的倍数）、lens2.y 旋转（弧度，越靠近视界越大）。视界以内不扭（黑影与盘前沿是世界层画的）
uniform vec4 lens = vec4(0.5, 0.5, 0.0, 0.0);
uniform vec2 lens2 = vec2(6.0, 0.9);

vec2 lens_uv(vec2 uv, vec2 px) {
	float asp = px.y / px.x;
	vec2 d = vec2((uv.x - lens.x) * asp, uv.y - lens.y);
	float r = length(d);
	float rh = lens.z;
	float ro = rh * lens2.x;
	if (r <= rh || r >= ro) {
		return uv;
	}
	float f = smoothstep(rh, rh * 1.25, r) * (1.0 - smoothstep(ro * 0.55, ro, r)) * lens.w;
	float q = rh / r;
	float rs = r + rh * 1.6 * q * f;                 // 往外取样：外面的地面被挤进视界周围一圈（爱因斯坦环的观感）
	float th = atan(d.y, d.x) + lens2.y * q * q * f;   // 靠近视界被拖着转
	vec2 s = vec2(cos(th), sin(th)) * rs;
	return vec2(lens.x + s.x / asp, lens.y + s.y);
}

// 空间冲击波 + 沿裂纹错位（11-23 提丰终结技「冰原的影子」，fx_pxplane_ty._post_tick 每帧写；docs/404 §8.6）：
// shock[i] xy 屏幕 uv 圆心、z 半径（屏高为单位）、w 推开量（屏高为单位）——一圈透明的波往外扩，经过的地方背景被往外推一下（折射），波峰略提亮；
// slip[i] xy 屏幕 uv 上一点、z 裂纹方向（弧度）、w 错位像素——裂纹一侧 slip_band 宽内的画面顺着裂纹滑开（镜子碎了的错位）
uniform vec4 shock[8];
uniform int shock_n = 0;
uniform vec4 slip[6];
uniform int slip_n = 0;
uniform float slip_band = 0.14;

vec2 shock_uv(vec2 uv, vec2 px, out float crest) {
	float asp = px.y / px.x;
	vec2 o = vec2(0.0);
	crest = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= shock_n) {
			break;
		}
		vec4 s = shock[i];
		vec2 d = vec2((uv.x - s.x) * asp, uv.y - s.y);
		float r = length(d);
		float th = atan(d.y, d.x);
		float fi = float(i);
		float rz = s.z * (1.0 + 0.07 * sin(th * 3.0 + fi * 1.7) + 0.045 * sin(th * 7.0 - fi * 2.3));   // 半径随角度抖：不是一个正圆
		float band = s.z * 0.22 + 0.012;
		float x = (r - rz) / band;
		if (abs(x) < 1.0 && r > 0.0001) {
			float f = sin(x * 3.14159) * (1.0 - abs(x));
			vec2 n = d / r;
			o -= n * f * s.w;
			float seg = step(0.5, fract(sin(floor(th * 2.6 + fi * 3.1) * 12.9898 + fi) * 43758.5453));   // 波峰提亮只留一半的角度段，断开
			crest += max(0.0, 1.0 - abs(x + 0.3) * 7.0) * min(s.w, 0.03) * 5.0 * seg;   // 只描一条细边
		}
	}
	return uv + vec2(o.x / asp, o.y);
}

vec2 slip_uv(vec2 uv, vec2 px) {
	float asp = px.y / px.x;
	vec2 o = vec2(0.0);
	for (int i = 0; i < 6; i++) {
		if (i >= slip_n) {
			break;
		}
		vec4 s = slip[i];
		vec2 dir = vec2(cos(s.z), sin(s.z));
		vec2 nrm = vec2(-dir.y, dir.x);
		vec2 d = vec2((uv.x - s.x) * asp, uv.y - s.y);
		float side = dot(d, nrm);
		float along = dot(d, dir);
		if (side > 0.0 && side < slip_band && abs(along) < 0.28) {
			float k = (1.0 - side / slip_band) * (1.0 - smoothstep(0.16, 0.28, abs(along)));
			o += vec2(dir.x / asp, dir.y) * s.w * px.y * step(0.15, k);
		}
	}
	return uv + o;
}

// 玻璃碎片（11-23 提丰终结技「空间碎裂」第三版）：冲击点周围一片画面按角度切 7 刀、按距离切 3 圈（刀口角度 / 半径随机抖），
// 每块碎片各自错开、亮度冷暖略不同，缝是白色细亮线（冷却转紫）；shard.xy 屏幕 uv 中心、z 半径（屏高）、w 进度 0..1（< 0 关）；shard_seed 每次不同
uniform vec4 shard = vec4(0.5, 0.5, 0.0, -1.0);
uniform float shard_seed = 0.0;

float shard_h(float x) {
	return fract(sin(x * 12.9898 + shard_seed * 78.233) * 43758.5453);
}

vec2 shard_uv(vec2 uv, vec2 px, out float edge, out float tint) {
	edge = 0.0;
	tint = 0.0;
	float asp = px.y / px.x;
	vec2 d = vec2((uv.x - shard.x) * asp, uv.y - shard.y);
	float r = length(d);
	float R = shard.z;
	float t = shard.w;
	if (t < 0.0 || R <= 0.0 || r > R) {
		return uv;
	}
	// 扇形刀口：7 条直线（过中心附近、间距不等），按角度落在第几刀之间
	float th = atan(d.y, d.x) + 3.14159265;
	float N = 7.0;
	float sec = 0.0;
	float lo = 0.0;
	float hi = 6.2831853;
	float b0 = (0.0 + 0.7 * (shard_h(0.5) - 0.5)) / N * 6.2831853;
	for (int k = 0; k < 7; k++) {
		float bk = (float(k) + 0.7 * (shard_h(float(k) + 0.5) - 0.5)) / N * 6.2831853;
		float bn = (float(k + 1) + 0.7 * (shard_h(float(k + 1) + 0.5) - 0.5)) / N * 6.2831853;
		if (k == 6) {
			bn = b0 + 6.2831853;
		}
		float tt = th < b0 ? th + 6.2831853 : th;
		if (tt >= bk && tt < bn) {
			sec = float(k);
			lo = bk;
			hi = bn;
		}
	}
	int klo = int(sec);
	int khi = klo == 6 ? 0 : klo + 1;
	float thx = th < b0 ? th + 6.2831853 : th;
	// 每条刀口只裂到半径的 55–100%，到头就不再是缝（相邻两块在外圈连成一块）
	float elo = r / R < 0.55 + 0.45 * shard_h(float(klo) + 90.0) ? (thx - lo) * r : 1.0;
	float ehi = r / R < 0.55 + 0.45 * shard_h(float(khi) + 90.0) ? (hi - thx) * r : 1.0;
	float e1 = min(elo, ehi);
	// 圈界：沿这一扇的中线方向投影，切成直的弦（每扇高低不同）
	float mid = (lo + hi) * 0.5 - 3.14159265 + (shard_h(sec + 60.0) - 0.5) * 1.1;   // 弦斜着切，不垂直于中线
	float proj = dot(d, vec2(cos(mid), sin(mid))) / R;
	float rf = proj * (1.6 + 1.8 * shard_h(sec + 70.0)) + 0.6 * (shard_h(sec + 40.0) - 0.5);   // 每扇 1–3 条弦
	float ring = clamp(floor(rf), 0.0, 2.0);
	float fr = fract(rf);
	float e2 = (rf < 1.0 && rf > 0.0 && ring < 0.5) ? min(fr, 1.0 - fr) * R / 3.0 : min(fr, 1.0 - fr) * R / 3.0;
	if (rf < 0.6) {
		e2 = 1.0;   // 中心那块不切
	}
	float id = sec * 3.0 + ring + 1.0;
	float a = shard_h(id) * 6.2831853;
	float m = (0.008 + 0.024 * shard_h(id + 17.0)) * (1.3 - 0.3 * ring);
	float fly = smoothstep(0.35, 1.0, t);
	vec2 dir = r > 0.0001 ? d / r : vec2(1.0, 0.0);
	vec2 off = vec2(cos(a), sin(a)) * m + (dir * 0.018 + vec2(0.0, 0.016)) * fly * (0.5 + shard_h(id + 3.0));
	float fade = 1.0 - smoothstep(0.55, 1.0, t);
	float rim = 1.0 - smoothstep(0.78, 1.0, r / R);   // 外缘慢慢收回原位，不在边上拖出亮斑
	off *= fade * rim;
	float ew = px.y * 1.5;
	edge = (1.0 - smoothstep(ew * 0.5, ew, min(e1, e2))) * (1.0 - smoothstep(0.3, 0.65, t)) * rim * (0.45 + 0.55 * shard_h(id + 50.0));
	tint = (shard_h(id + 31.0) - 0.5) * 0.34 * fade * rim;
	return uv + vec2(off.x / asp, off.y);
}


vec3 sample_rgb(vec2 uv) {
	return texture(screen_tex, uv).rgb;
}

// 反色 / 去色波（逻各斯时停，ult/lg_invert_wave）：圆心 wave.xy（屏幕 uv）、半径 wave.z（屏高为单位）的一圈反色环往外扩，环内去色
vec3 wave_fx(vec3 c, vec2 uv, vec2 px) {
	float asp = px.y / px.x;
	float d = length(vec2((uv.x - wave.x) * asp, uv.y - wave.y));
	float band = 1.0 - smoothstep(0.0, 0.07, abs(d - wave.z));
	float inside = 1.0 - smoothstep(wave.z - 0.03, wave.z, d);
	c = mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), inside * wave_desat);
	return mix(c, clamp(vec3(1.0) - c, 0.0, 1.0), band * 0.85 * wave.w);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (lens.w > 0.001 && lens.z > 0.0) {
		uv = lens_uv(uv, SCREEN_PIXEL_SIZE);
	}
	float shock_crest = 0.0;
	if (shock_n > 0) {
		uv = shock_uv(uv, SCREEN_PIXEL_SIZE, shock_crest);
	}
	if (slip_n > 0) {
		uv = slip_uv(uv, SCREEN_PIXEL_SIZE);
	}
	float sh_e = 0.0;
	float sh_t = 0.0;
	if (shard.w >= 0.0) {
		uv = shard_uv(uv, SCREEN_PIXEL_SIZE, sh_e, sh_t);
	}
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec3 col;
	if (filter_on > 0.5 && aberration > 0.01) {
		// 色差：越靠边越明显，红蓝向外偏移
		vec2 off = c * r2 * aberration * 5.0 * SCREEN_PIXEL_SIZE;
		col.r = texture(screen_tex, uv + off).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - off).b;
	} else {
		col = sample_rgb(uv);
	}
	if (bloom > 0.001) {
		// 用屏幕纹理的 mip 链做廉价大范围模糊，只取亮部
		vec3 b = vec3(0.0);
		// 只用较大的 mip：光晕铺得开，但不会糊在人物轮廓上
		b += textureLod(screen_tex, uv, 3.0).rgb * 0.45;
		b += textureLod(screen_tex, uv, 4.0).rgb * 0.35;
		b += textureLod(screen_tex, uv, 5.0).rgb * 0.20;
		vec3 bright = max(b - vec3(bloom_threshold), vec3(0.0)) / (1.0 - bloom_threshold);
		col += bright * bloom;
	}
	if (filter_on > 0.5) {
		// 焦散：两层缓慢流动的波纹，只在中等亮度区域微微提亮
		vec2 p = uv * vec2(9.0, 5.0);
		float w1 = sin(p.x * 1.7 + time * 0.9 + sin(p.y * 1.3 + time * 0.7) * 1.5);
		float w2 = sin(p.y * 2.1 - time * 0.8 + sin(p.x * 0.9 - time * 0.5) * 1.5);
		float ca = pow(max(0.0, (w1 + w2) * 0.5), 3.0);
		float lum = dot(col, vec3(0.3, 0.5, 0.2));
		col += vec3(0.4, 0.8, 1.0) * ca * caustics * smoothstep(0.02, 0.25, lum);
		// 暗角
		col *= 1.0 - r2 * vignette * 2.0;
	}
	if (shoulder > 0.001 && brightness > shoulder + 0.01) {
		// 软肩：x·b 在 shoulder 以下原样，以上按指数曲线压，输入 1 恰好落到 1（高光层次保留，不再整片截白）
		vec3 x = col * brightness;
		float k = 2.5 / (brightness - shoulder);
		float n = 1.0 - exp(-k * (brightness - shoulder));
		vec3 y = shoulder + (1.0 - shoulder) * (1.0 - exp(-k * max(x - shoulder, vec3(0.0)))) / n;
		col = mix(x, y, step(vec3(shoulder), x));
	} else {
		col *= brightness;
	}
	if (black_pt > 0.0001) {
		col = max(col - vec3(black_pt), vec3(0.0)) / (1.0 - black_pt);
	}
	if (toe > 1.001 || sat > 0.001 || sat < -0.001) {
		float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		if (toe > 1.001 && l > 0.0001 && l < pivot) {
			col *= pivot * pow(l / pivot, toe) / l;
			l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		}
		// 饱和度按「鲜艳度」加：本来就饱和的、接近截顶的像素少加（不把高光推到截白）
		float mx = max(col.r, max(col.g, col.b));
		float s0 = mx > 0.0001 ? (mx - min(col.r, min(col.g, col.b))) / mx : 0.0;
		float amt = sat * (1.0 - s0) * (1.0 - smoothstep(0.75, 1.0, mx));
		col = max(mix(vec3(l), col, 1.0 + amt), vec3(0.0));
	}
	if (desat > 0.001) {
		col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), desat);
	}
	if (wave.z > 0.0) {
		col = wave_fx(col, uv, SCREEN_PIXEL_SIZE);
	}
	if (zone_amt > 0.001 && zone_r > 0.0001) {
		float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		vec2 dz = vec2((uv.x - zone_c.x) * asp, (uv.y - zone_c.y) / zone_ratio);
		float f = 1.0 - smoothstep(zone_r * 0.9, zone_r, length(dz));
		if (zone_mask_on) {
			f *= 1.0 - texture(zone_mask, uv).a;
		}
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, clamp(vec3(l) * 1.35 + vec3(0.06), 0.0, 1.0) * vec3(0.84, 0.93, 1.08), f * zone_amt);   // 冷银偏蓝（用户 10-25）：去色 + 提亮 + 冷调
	}
	if (sh_e > 0.001 || abs(sh_t) > 0.001) {   // 玻璃碎片：每块明暗冷暖略不同，缝是白亮线（冷却转紫）
		col *= 1.0 + sh_t;
		col.b += sh_t * 0.25;
		col = mix(col, mix(vec3(1.0, 0.97, 1.0), vec3(0.72, 0.58, 1.0), clamp(shard.w * 2.2, 0.0, 1.0)), sh_e);
	}
	if (shock_crest > 0.001) {
		col += vec3(0.78, 0.7, 1.0) * min(shock_crest, 0.12);   // 波峰一线冷紫白（空间被推开的那条边）
	}
	if (hurt > 0.001) {
		float edge = smoothstep(0.12, 0.5, r2);
		col = mix(col, vec3(0.9, 0.08, 0.12), edge * hurt * 0.75);
	}
	COLOR = vec4(col, 1.0);
}
