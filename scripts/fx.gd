class_name Fx
extends RefCounted
## 탄환, 총구 화염, 명중 효과의 모양. 납작한 판 하나에 셰이더로 그린다.
## 붉은색은 적 탄에만 쓴다. 내 탄은 총마다 색과 모양이 다르다.

enum {TRACER, BOLT, ORB, FLASH, STAR, BEAM, PUFF, RING}

## len: 꼬리 길이, stay: 끝난 뒤 남는 시간, flash: 총구 화염 [폭, 길이], smoke: 연기 수
const LOOK := {
	"sparrow": {"kind": TRACER, "col": "e6f0ea", "w": 0.16, "len": 1.1, "stay": 0.04, "flash": [0.3, 0.35], "smoke": 1, "light": 0.0},
	"swarm": {"kind": TRACER, "col": "ffd45a", "w": 0.22, "len": 1.2, "stay": 0.04, "flash": [0.6, 0.75], "smoke": 0, "light": 1.2},
	"longpole": {"kind": TRACER, "col": "ffab4a", "w": 0.27, "len": 3.0, "stay": 0.05, "flash": [0.75, 1.25], "smoke": 0, "light": 1.8},
	"hammer": {"kind": TRACER, "col": "ffc27a", "w": 0.3, "len": 0.85, "stay": 0.05, "flash": [1.9, 1.7], "smoke": 3, "light": 3.2},
	"spark": {"kind": BOLT, "col": "6fd2ff", "w": 0.95, "len": 40.0, "stay": 0.07, "flash": [0.6, 0.5], "smoke": 0, "light": 1.5},
	"awl": {"kind": BEAM, "col": "b08fff", "w": 0.5, "len": 60.0, "stay": 0.3, "flash": [1.3, 2.0], "smoke": 2, "light": 4.0},
	"foe": {"kind": ORB, "col": "ff4a36", "w": 0.8, "len": 1.25, "stay": 0.0, "flash": [0.6, 0.6], "smoke": 0, "light": 0.0}}
## 손잡이에서 총구까지
const MUZZLE := {"sparrow": 0.59, "swarm": 0.54, "longpole": 0.97, "hammer": 0.82, "spark": 0.85, "awl": 1.33}

const CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color;
uniform int kind;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
instance uniform float len = 1.0;
float h(float n){ return fract(sin(n * 127.1 + seed * 31.7) * 43758.5); }
float n2(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); float a = i.x + i.y * 57.0;
	return mix(mix(h(a), h(a + 1.0), f.x), mix(h(a + 57.0), h(a + 58.0), f.x), f.y); }
float zig(float k, float t){ float i = floor(k); return mix(h(i + t), h(i + 1.0 + t), fract(k)) - 0.5; }
void fragment(){
	float x = (UV.x - 0.5) * 2.0;
	float ax = abs(x);
	float m = UV.y * len;
	float core = 0.0;
	float halo = 0.0;
	float dark = 0.0;
	if (kind == 0) {
		float w = max(0.02, smoothstep(0.0, 0.22, m) * pow(max(0.0, 1.0 - UV.y), 0.6));
		core = (1.0 - smoothstep(w * 0.3, w * 0.48, ax)) * step(0.05, w) * (1.0 - UV.y * 0.6);
		halo = pow(max(0.0, 1.0 - ax / w), 1.4) * (1.0 - UV.y) * 0.75 * step(0.05, w);
	} else if (kind == 1) {
		float t = floor(TIME * 30.0) * 7.0;
		float hold = smoothstep(0.0, 0.5, len - m);
		float d = abs(x - zig(m / 0.55, t) * 0.95 * hold);
		float e = abs(x - zig(m / 0.8, t + 90.0) * 1.5 * hold);
		core = (1.0 - smoothstep(0.06, 0.14, d)) + 0.55 * (1.0 - smoothstep(0.03, 0.08, e)) * step(0.45, h(floor(m / 1.6) + t));
		halo = exp(-d * 5.0) * 0.6 * (1.0 - smoothstep(0.75, 1.0, ax));
	} else if (kind == 2) {
		float px = abs(x * 0.4);
		float y = m - 0.3;
		float t = clamp(y / (len - 0.3), 0.0, 1.0);
		float r = y < 0.0 ? length(vec2(px, y)) : px;
		float w = max(0.004, 0.2 * pow(1.0 - t, 0.8));
		core = (1.0 - smoothstep(w * 0.45, w * 0.62, r)) * step(0.02, w) * (1.0 - smoothstep(0.1, 0.45, t));
		halo = (1.0 - smoothstep(w * 0.85, w + 0.01, r)) * (1.0 - t * t);
		dark = (1.0 - smoothstep(w, w + 0.09, r)) * 0.5 * (1.0 - t);
	} else if (kind == 3) {
		float f = 1.0 - UV.y;
		float jag = 0.75 + 0.5 * h(floor(f * 7.0));
		float w = max(0.01, sin(pow(f, 0.6) * 3.1416) * 0.5 * jag);
		float s = (1.0 - smoothstep(0.03, 0.09, abs(f - 0.12) + ax * 0.05)) * (1.0 - smoothstep(0.35, 0.8, ax));
		core = max(1.0 - smoothstep(w * 0.35, w * 0.6, ax), step(0.75, s)) * step(0.02, f) * step(f, 0.96);
		halo = max(1.0 - smoothstep(w * 0.8, w + 0.02, ax), s) * 0.9 * step(0.02, f) * step(f, 0.96);
	} else if (kind == 4) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float a = atan(p.y, p.x);
		float sp = pow(abs(cos(a * 2.0 + seed * 6.0)), 10.0) + 0.55 * pow(abs(cos(a * 3.0 + seed * 3.0)), 14.0);
		float R = 0.3 + 0.68 * min(1.0, sp);
		core = 1.0 - smoothstep(R * 0.35, R * 0.5, r);
		halo = (1.0 - smoothstep(R * 0.7, R, r)) * 0.85;
	} else if (kind == 5) {
		float w = 0.35 + 0.65 * fade;
		core = 1.0 - smoothstep(0.16 * w, 0.3 * w, ax);
		halo = pow(max(0.0, 1.0 - ax), 1.6) * (0.55 + 0.25 * sin(m * 5.0 - TIME * 50.0));
	} else if (kind == 6) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p) + (n2(p * 2.4 + 9.0) - 0.5) * 0.7;
		halo = (1.0 - smoothstep(0.45, 0.75, r)) * 0.5;
	} else {
		float r = length(UV * 2.0 - 1.0);
		halo = (1.0 - smoothstep(0.04, 0.1, abs(r - 0.86)));
	}
	core = clamp(core, 0.0, 1.0);
	halo = clamp(halo, 0.0, 1.0);
	float a = max(core, halo);
	vec3 c = mix(col.rgb * (kind == 6 ? 1.0 : 1.35), vec3(1.0, 0.98, 0.94) * 1.9, core);
	ALBEDO = mix(vec3(0.05, 0.01, 0.01), c, dark > 0.0 ? clamp(a * 1.4, 0.0, 1.0) : 1.0);
	ALPHA = max(a, dark) * fade;
}
"""

static var shader: Shader
static var mats := {}
static var plane: PlaneMesh
static var shard: BoxMesh


static func mat(kind: int, hex: String) -> ShaderMaterial:
	var k := "%d%s" % [kind, hex]
	if not mats.has(k):
		if shader == null:
			shader = Shader.new()
			shader.code = CODE
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("kind", kind)
		m.set_shader_parameter("col", Color(hex))
		mats[k] = m
	return mats[k]


## 바닥과 나란한 1 × 1 판. 앞은 -z다.
static func quad() -> PlaneMesh:
	if plane == null:
		plane = PlaneMesh.new()
		plane.size = Vector2.ONE
	return plane


## 불똥 하나. 날아가는 방향으로 길다.
static func sliver() -> BoxMesh:
	if shard == null:
		shard = BoxMesh.new()
		shard.size = Vector3(0.04, 0.04, 0.34)
	return shard
