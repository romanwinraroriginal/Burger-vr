extends Node3D
# Бургерная VR: окно выдачи, машины с клиентами, руки по камере, гироскоп, тени и шейдеры.

const SHADOWS := true      # false — выключить тени, если рябят или тормозит
const DISTORT := true      # false — выключить линзовую бочку (искажение для очков)
const SIGN_PITCH := 1.0
const SIGN_YAW := 1.0
const GYRO_SCALE := 1.0
const EYE := 0.032
const PLATE := Vector3(0, 1.0, -0.6)
const BELL := Vector3(0.26, 1.05, -0.48)
const TRASH := Vector3(-0.26, 1.0, -0.48)

const SHADER_CODE := """
shader_type spatial;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float rough = 0.85;
uniform float spec = 0.3;
uniform float noise_amt = 0.07;
uniform float noise_scale = 20.0;
uniform float rim = 0.1;
uniform int pattern = 0;
uniform float emit = 0.0;
uniform float flat_shade = 0.0;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_mix = 0.0;
uniform float tex_scale = 1.0;
uniform vec3 tex_tint = vec3(1.0);
varying vec3 wnorm;
varying vec3 wpos;
varying vec3 lpos;
varying vec3 lnorm;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	lnorm = NORMAL;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float n = vnoise(lpos * noise_scale) * 0.65 + vnoise(lpos * noise_scale * 2.7) * 0.35;
	vec3 c = albedo.rgb * (1.0 + (n - 0.5) * noise_amt * 2.0);
	if (tex_mix > 0.0) {
		vec3 an = abs(wnorm);
		vec2 tuv = wpos.xy;
		if (an.y > 0.5) {
			tuv = wpos.xz;
		} else if (an.x > 0.5) {
			tuv = wpos.zy;
		}
		vec3 tcol = texture(tex, tuv * tex_scale).rgb;
		c = mix(c, tcol * tex_tint, tex_mix);
	}
	if (pattern == 1) {
		vec2 t = wpos.xz / 0.4;
		vec2 g = abs(fract(t) - 0.5);
		float line = step(0.465, max(g.x, g.y));
		float chk = mod(floor(t.x) + floor(t.y), 2.0);
		c *= mix(0.93, 1.05, chk);
		c = mix(c, c * 0.72, line);
	} else if (pattern == 2) {
		float s = smoothstep(0.3, 0.5, abs(fract(lpos.x * 28.0) - 0.5));
		c = mix(c, c * 0.5, s * step(0.5, lnorm.y));
	} else if (pattern == 3) {
		c *= mix(0.8, 1.0, smoothstep(0.0, 0.8, wpos.y));
	} else if (pattern == 4) {
		c *= mix(0.78, 1.1, smoothstep(-0.6, 0.9, lnorm.y));
	} else if (pattern == 5) {
		c *= 0.92 + 0.08 * sin(wpos.z * 260.0 + wpos.x * 40.0);
	} else if (pattern == 7) {
		vec2 t = wpos.xz / 0.5;
		vec2 g = abs(fract(t) - 0.5);
		c = mix(c, c * 0.7, step(0.47, max(g.x, g.y)));
		c *= mix(0.85, 1.0, smoothstep(0.0, 1.5, 2.7 - wpos.y + 1.5));
	} else if (pattern == 8) {
		vec2 t = vec2(wpos.x + wpos.z, wpos.y) / vec2(0.3, 0.15);
		t.x += 0.5 * mod(floor(t.y), 2.0);
		vec2 g = fract(t);
		float line = max(step(0.94, g.x), step(0.88, g.y));
		c = mix(c * (0.94 + 0.12 * hash(vec3(floor(t), 1.0))), c * 0.55, line);
	} else if (pattern == 6) {
		float sp = step(0.985, vnoise(wpos * 60.0));
		c += vec3(sp * 0.25);
	}
	if (flat_shade > 0.5) {
		NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	}
	ALBEDO = c;
	EMISSION = c * emit;
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim;
	RIM_TINT = 0.4;
}
"""

const DIST_CODE := """
shader_type canvas_item;
uniform float k1 = 0.12;
uniform float k2 = 0.03;
uniform float aspect = 1.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.x *= aspect;
	float r2 = dot(p, p);
	vec2 q = p * (1.0 + k1 * r2 + k2 * r2 * r2) * 0.93;
	q.x /= aspect;
	vec2 uv = q * 0.5 + 0.5;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		COLOR = texture(TEXTURE, uv);
	}
}
"""

const VIG_CODE := """
shader_type canvas_item;
uniform float tight = 0.0;
void fragment() {
	vec2 p = UV - 0.5;
	float a = smoothstep(0.38 - 0.16 * tight, 0.82 - 0.22 * tight, length(p)) * (0.5 + 0.4 * tight);
	COLOR = vec4(0.02, 0.03, 0.07, a);
}
"""

const WALK_SPEED := 1.2
const WALK_BLOCKS := [
	Rect2(-0.55, -1.3, 1.1, 1.18),
	Rect2(-1.4, -1.3, 1.07, 1.95),
	Rect2(0.33, -1.3, 1.07, 1.95),
	Rect2(-1.4, 0.5, 0.9, 0.9),
	Rect2(0.7, 0.5, 0.7, 0.9),
]
const MENU_DIST := 0.5
const MENU_SCALE := 0.8
const DWELL := 1.6
const MENU_BTN := Vector3(0.0, 1.03, -0.86)
const WINDOW_PT := Vector3(0.0, 1.45, -1.28)
const SURF_Y := 1.02
const GRACE := 0.35
const SAVE_PATH := "user://burger.cfg"

const UI_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec4 c_top : source_color = vec4(0.15, 0.1, 0.1, 0.95);
uniform vec4 c_bot : source_color = vec4(0.08, 0.06, 0.07, 0.95);
uniform vec4 c_edge : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform vec4 c_fill : source_color = vec4(1.0, 1.0, 1.0, 0.3);
uniform vec2 size = vec2(1.0, 0.5);
uniform float radius = 0.04;
uniform float edge_w = 0.004;
uniform float glow = 0.0;
uniform float fill = 0.0;
uniform float boost = 1.45;
uniform float radial = 0.0;
float sdbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 p = (UV - vec2(0.5)) * size;
	float d = sdbox(p, size * 0.5, radius);
	float a = 1.0 - smoothstep(-0.001, 0.001, d);
	vec4 base = mix(c_top, c_bot, UV.y);
	vec3 col = base.rgb + vec3(0.18, 0.12, 0.04) * glow;
	float fx = mix(UV.x, atan(p.x, -p.y) / 6.2831853 + 0.5, radial);
	col = mix(col, c_fill.rgb, step(fx, fill) * c_fill.a);
	float e = 1.0 - smoothstep(0.0, edge_w, abs(d + edge_w * 0.5));
	col = mix(col, c_edge.rgb, e * (0.55 + 0.45 * glow));
	ALBEDO = col * boost;
	ALPHA = a * mix(base.a, 1.0, e);
}
"""

const SOLID: Array[String] = ["cheese", "salad", "tomato", "ham", "pickle", "egg", "bacon", "patty", "bun_b", "bun_t"]
const LEFT_IDS: Array[String] = ["cheese", "salad", "tomato", "ham", "pickle"]
const RIGHT_IDS: Array[String] = ["egg", "bacon", "patty", "bun_b", "bun_t"]

# [название, цвет, высота, радиус]
var ING := {
	"bun_b": ["Булка низ", Color("e3a650"), 0.04, 0.07],
	"patty": ["Котлета", Color("6e3b24"), 0.03, 0.068],
	"cheese": ["Сыр", Color("ffd23f"), 0.012, 0.07],
	"salad": ["Салат", Color("8fd957"), 0.02, 0.078],
	"tomato": ["Помидор", Color("e5412d"), 0.015, 0.06],
	"ham": ["Ветчина", Color("f39aa6"), 0.012, 0.07],
	"pickle": ["Огурец", Color("7fae3f"), 0.01, 0.05],
	"bacon": ["Бекон", Color("c0443a"), 0.012, 0.065],
	"egg": ["Яйцо", Color("fffdf5"), 0.02, 0.075],
	"ketchup": ["Кетчуп", Color("d11a1a"), 0.008, 0.05],
	"mayo": ["Майонез", Color("fff3d0"), 0.008, 0.05],
	"mustard": ["Горчица", Color("e6c200"), 0.008, 0.05],
	"bun_t": ["Булка верх", Color("eab255"), 0.05, 0.07],
}

var shader: Shader
var head: Node3D
var cams: Array[Camera3D] = []
var eyes: Array[SubViewportContainer] = []
var vigs: Array[ColorRect] = []
var divider: ColorRect
var hands: Array[Node3D] = []
var fist: Array[bool] = [false, false]
var held: Array[Node3D] = [null, null]
var held_id: Array[String] = ["", ""]
var held_sauce: Array[int] = [-1, -1]
var sauce_cd: Array[float] = [0.0, 0.0]
var hand_pos: Array[Vector3] = [Vector3(-0.3, 1.2, -0.5), Vector3(0.3, 1.2, -0.5)]
var bins: Array[Dictionary] = []
var sauces: Array[Dictionary] = []
var stack: Array[String] = []
var stack_nodes: Array[Node3D] = []
var stack_h := 1.02
var order: Array[String] = []
var board_prev: Node3D
var board_txt: Label3D
var timer_lbl: Label3D
var status_lbl: Label3D
var served_lbl: Label3D
var lives: Array[MeshInstance3D] = []
var car: Node3D
var car_state := "none"
var time_left := 60.0
var score := 0
var served := 0
var strikes := 0
var tutorial := true
var started := false
var over := false
var bell_cd := 0.0
var ori_off := Basis.IDENTITY
var ori_ready := false
var yaw := 0.0
var pitch := 0.0
var touches := {}
var mats := {}
var ht: Object = null
var ht_started := false
var skels: Array[Node3D] = []
var joints: Array = []
var bones: Array = []
var skel_prev: Array = []
var skel_init: Array[bool] = [false, false]
var skel_mat: StandardMaterial3D
var skel_mat_fist: StandardMaterial3D
var hud: Array[Label] = []
var dbg_t := 0.0
var clock_h: Node3D
var clock_m: Node3D
var hand_on: Array[bool] = [false, false]
var ok_t: Array[float] = [0.0, 0.0]
var ok_on: Array[bool] = [false, false]
var vel := Vector3.ZERO
var vig_t := 0.0
var skel_st: Array[int] = [0, 0]
var skel_mat_ok: StandardMaterial3D
var menu_open := true
var menu_page := "main"
var menu_back := "main"
var menu_root: Node3D
var menu_dyn: Node3D
var menu_burger: Node3D
var menu_btns: Array[Dictionary] = []
var menu_cur: Array[MeshInstance3D] = []
var menu_hover: Array[int] = [-1, -1, -1]
var menu_dwell := 0.0
var menu_dwell_k := -1
var menu_t := 0.0
var menu_btn_t := 0.0
var menu_cap: MeshInstance3D
var ui_shader: Shader
var best := 0
var new_rec := false
var touched_once := false
var ctrl_mode := 0
var aim_s: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.5, 0.5)]
var aim_init: Array[bool] = [false, false]
var lost_t: Array[float] = [9.0, 9.0]
var live_h: Array[bool] = [false, false]
var fstate: Array[bool] = [false, false]
var fst_t: Array[float] = [0.0, 0.0]
var hand_dir: Array[Vector3] = [Vector3(0, -0.5, -1).normalized(), Vector3(0, -0.5, -1).normalized()]
var hov: Array[Dictionary] = [{}, {}]
var dw_t: Array[float] = [0.0, 0.0]
var dw_k: Array[String] = ["", ""]
var dw_need: Array[float] = [0.0, 0.0]
var dwell_cool := 0.0
var dots: Array[MeshInstance3D] = []
var dot_shader: Shader

const BONES := [[0, 1], [1, 2], [2, 3], [3, 4], [0, 5], [5, 6], [6, 7], [7, 8], [5, 9], [9, 10], [10, 11], [11, 12], [9, 13], [13, 14], [14, 15], [15, 16], [13, 17], [17, 18], [18, 19], [19, 20], [0, 17]]


func _ready() -> void:
	shader = Shader.new()
	shader.code = SHADER_CODE
	if OS.get_name() == "Android" and Engine.has_singleton("HandTracker"):
		ht = Engine.get_singleton("HandTracker")
		OS.request_permissions()
	_build_stereo()
	_build_world()
	_build_room()
	_build_back_room()
	_build_boards()
	_build_sauces()
	_new_customer()
	_update_hud()
	_load_best()
	_build_menu()


# ---------- стерео ----------
func _build_stereo() -> void:
	head = Node3D.new()
	head.position = Vector3(0, 1.5, 0)
	add_child(head)
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	for i in 2:
		var c := SubViewportContainer.new()
		c.stretch = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if DISTORT:
			var ds := Shader.new()
			ds.code = DIST_CODE
			var dm := ShaderMaterial.new()
			dm.shader = ds
			c.material = dm
		layer.add_child(c)
		eyes.append(c)
		var sv := SubViewport.new()
		sv.world_3d = get_world_3d()
		sv.msaa_3d = Viewport.MSAA_2X
		c.add_child(sv)
		var cam := Camera3D.new()
		cam.fov = 80
		cam.current = true
		sv.add_child(cam)
		cams.append(cam)
	for i in 2:
		var v := ColorRect.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vs := Shader.new()
		vs.code = VIG_CODE
		var vm := ShaderMaterial.new()
		vm.shader = vs
		v.material = vm
		layer.add_child(v)
		vigs.append(v)
	divider = ColorRect.new()
	divider.color = Color.BLACK
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(divider)
	for i in 2:
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.add_theme_font_size_override("font_size", 16)
		lb.add_theme_color_override("font_color", Color("e8f4ff"))
		lb.add_theme_color_override("font_outline_color", Color.BLACK)
		lb.add_theme_constant_override("outline_size", 5)
		layer.add_child(lb)
		hud.append(lb)
	_layout()


func _layout() -> void:
	var sz := get_viewport().get_visible_rect().size
	var gap := 6.0
	var w := floorf((sz.x - gap) / 2.0)
	for i in 2:
		eyes[i].position = Vector2(i * (w + gap), 0)
		eyes[i].size = Vector2(w, sz.y)
		vigs[i].position = eyes[i].position
		vigs[i].size = eyes[i].size
		if DISTORT:
			(eyes[i].material as ShaderMaterial).set_shader_parameter("aspect", w / sz.y)
	divider.position = Vector2(w, 0)
	divider.size = Vector2(gap, sz.y)
	for i in hud.size():
		hud[i].position = Vector2(eyes[i].position.x + 20, sz.y - 40)
		hud[i].size = Vector2(w - 40, 28)


# ---------- материалы и примитивы ----------
func _mat(c: Color, pat: int = 0, rough: float = 0.85, spec: float = 0.3, noise: float = 0.07, rim: float = 0.2, emit: float = 0.0, flat: float = 0.0) -> ShaderMaterial:
	var key := "%s_%d_%.2f_%.2f_%.2f_%.2f_%.2f_%.0f" % [c.to_html(), pat, rough, spec, noise, rim, emit, flat]
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("pattern", pat)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("spec", spec)
	m.set_shader_parameter("noise_amt", noise)
	m.set_shader_parameter("rim", rim)
	m.set_shader_parameter("emit", emit)
	m.set_shader_parameter("flat_shade", flat)
	mats[key] = m
	return m


var texcache := {}


func _tex(tname: String) -> Texture2D:
	if texcache.has(tname):
		return texcache[tname]
	var t: Texture2D = null
	var path := "res://textures/%s.jpg" % tname
	if ResourceLoader.exists(path):
		var src := load(path) as Texture2D
		if src != null:
			var img := src.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				img.generate_mipmaps()
				t = ImageTexture.create_from_image(img)
	texcache[tname] = t
	return t


# материал с настоящей CC0-текстурой; если файла нет — запасной процедурный
func _tmat(tname: String, tint: Color, tscale: float, fallback: ShaderMaterial, rough: float = 0.8, spec: float = 0.25, amount: float = 0.92) -> ShaderMaterial:
	var t := _tex(tname)
	if t == null:
		return fallback
	var key := "tex_%s_%s_%.2f_%.2f_%.2f" % [tname, tint.to_html(), tscale, rough, spec]
	if mats.has(key):
		return mats[key]
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("albedo", Color.WHITE)
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("tex_mix", amount)
	m.set_shader_parameter("tex_scale", tscale)
	m.set_shader_parameter("tex_tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("spec", spec)
	m.set_shader_parameter("noise_amt", 0.03)
	m.set_shader_parameter("rim", 0.05)
	mats[key] = m
	return m


func _ns(m: GeometryInstance3D) -> GeometryInstance3D:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _box(parent: Node, size: Vector3, pos: Vector3, col: Color, mat: ShaderMaterial = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat if mat != null else _mat(col)
	parent.add_child(m)
	return m


func _cyl(parent: Node, r: float, h: float, pos: Vector3, col: Color, r2: float = -1.0, mat: ShaderMaterial = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0.0 else r2
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	c.rings = 1
	m.mesh = c
	m.position = pos
	m.material_override = mat if mat != null else _mat(col)
	parent.add_child(m)
	return m


func _sphere(parent: Node, r: float, pos: Vector3, col: Color, mat: ShaderMaterial = null, seg: int = 16) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(int(seg / 2.0), 3)
	m.mesh = s
	m.position = pos
	m.material_override = mat if mat != null else _mat(col)
	parent.add_child(m)
	return m


func _torus(parent: Node, r_in: float, r_out: float, pos: Vector3, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = 16
	t.ring_segments = 6
	m.mesh = t
	m.position = pos
	m.material_override = _mat(col)
	parent.add_child(m)
	return m


func _string(x: float, z: float, y_top: float, y_bot: float) -> MeshInstance3D:
	return _cyl(self, 0.004, y_top - y_bot, Vector3(x, (y_top + y_bot) / 2.0, z), Color("8d949a"))


func _wall(size: Vector3, pos: Vector3, col: Color, pat: int = 3) -> void:
	var m: MeshInstance3D
	if pat == 8:
		m = _box(self, size, pos, col, _tmat("tile", Color("86bcc6"), 1.1, _mat(col, 8, 0.35, 0.5, 0.03, 0.1), 0.35, 0.5))
	else:
		m = _box(self, size, pos, col, _tmat("plaster", col * 1.1, 0.8, _mat(col, 3, 0.95, 0.1, 0.04, 0.0), 0.9, 0.1))
	_ns(m)


# ---------- мир снаружи ----------
func _tree(pos: Vector3, s: float) -> void:
	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * s
	add_child(t)
	_ns(_cyl(t, 0.1, 0.5, Vector3(0, 0.25, 0), Color("6b5545")))
	var greens: Array[Color] = [Color("4aa384"), Color("3f9575"), Color("368668")]
	for k in 3:
		var cone := _cyl(t, 0.78 - k * 0.2, 0.9, Vector3(0, 0.75 + k * 0.6, 0), greens[k], 0.0)
		_ns(cone)
		var cap := _cyl(t, (0.78 - k * 0.2) * 0.62, 0.5, Vector3(0, 0.98 + k * 0.6, 0), Color("e6eff6"), 0.0)
		_ns(cap)


func _build_world() -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("4a86c2")
	sm.sky_horizon_color = Color("9fbad2")
	sm.ground_horizon_color = Color("9fbad2")
	sm.ground_bottom_color = Color("e8f1f7")
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8d9aaa")
	env.ambient_light_energy = 0.3
	env.fog_enabled = true
	env.fog_light_color = Color("9db3c8")
	env.fog_density = 0.01
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.tonemap_exposure = 0.62
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 50, 0)
	sun.light_color = Color("fff1dc")
	sun.light_energy = 0.62
	if SHADOWS:
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 3.8
		sun.shadow_bias = 0.03
		sun.shadow_normal_bias = 1.0
		sun.shadow_blur = 2.2
		sun.shadow_opacity = 0.85
	add_child(sun)
	# снег, дорога, холмы, облака, ёлки
	_ns(_box(self, Vector3(60, 0.1, 30), Vector3(0, -0.06, -16.3), Color("a9b9c6"), _tmat("snow", Color("c9d6de"), 0.4, _mat(Color("a9b9c6"), 6, 0.6, 0.5, 0.03, 0.0), 0.6, 0.4)))
	_ns(_box(self, Vector3(60, 0.02, 1.4), Vector3(0, 0.0, -2.1), Color("7b8791"), _tmat("asphalt", Color("9aa3a9"), 0.6, _mat(Color("7b8791")))))
	for k in 12:
		_ns(_box(self, Vector3(0.9, 0.003, 0.12), Vector3(-5.5 + k, 0.012, -2.1), Color("dfe5e9")))
	for k in 4:
		var hill := _sphere(self, 7.0, Vector3(-14 + k * 9.0, -2.6, -16 - (k % 2) * 3.0), Color("9fb1bf"))
		hill.scale = Vector3(1.6, 0.6, 1.0)
		_ns(hill)
	for k in 6:
		var cl := _sphere(self, 1.6, Vector3(-14 + k * 6.0, 9 + (k % 3), -20), Color.WHITE)
		cl.scale = Vector3(2.2, 0.5, 1.0)
		_ns(cl)
	seed(11)
	for i in 26:
		_tree(Vector3(randf_range(-11, 11), 0, randf_range(-12.5, -4.8)), randf_range(0.9, 1.6))
	randomize()
	# падающий снег
	var p := GPUParticles3D.new()
	p.amount = 220
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.visibility_aabb = AABB(Vector3(-9, -7, -4), Vector3(18, 9, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(8, 0.2, 3)
	pm.direction = Vector3(0.2, -1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, -0.05, 0)
	p.process_material = pm
	var fm := SphereMesh.new()
	fm.radius = 0.016
	fm.height = 0.032
	fm.radial_segments = 6
	fm.rings = 3
	var flake := StandardMaterial3D.new()
	flake.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.albedo_color = Color.WHITE
	fm.material = flake
	p.draw_pass_1 = fm
	p.position = Vector3(0, 6, -6)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


# ---------- кухня ----------
func _counter(center: Vector3, yaw_deg: float, hot: bool) -> Node3D:
	var c := Node3D.new()
	c.position = center
	c.rotation_degrees.y = yaw_deg
	add_child(c)
	_box(c, Vector3(0.55, 0.88, 1.2), Vector3(0, 0.44, 0), Color("6b8491"), _mat(Color("6b8491"), 0, 0.6, 0.35, 0.03, 0.15))
	_box(c, Vector3(0.62, 0.12, 1.27), Vector3(0, 0.94, 0), Color("8c9ca5"), _tmat("metal", Color("b4c3cc"), 1.5, _mat(Color("8c9ca5"), 0, 0.35, 0.5, 0.02, 0.2), 0.4, 0.45))
	var ids: Array[String] = RIGHT_IDS if hot else LEFT_IDS
	if hot:
		_box(c, Vector3(0.52, 0.02, 1.17), Vector3(0, 1.01, 0), Color("3a5566"), _mat(Color("3a5566"), 5, 0.35, 0.8, 0.02, 0.1))
	var blue := _mat(Color("2b6a92"), 0, 0.45, 0.55, 0.03, 0.25)
	var rimc := _mat(Color("78aecb"), 0, 0.4, 0.5, 0.02, 0.2)
	for k in ids.size():
		var lz := 0.4 - k * 0.2
		var id := ids[k]
		var base_y := 1.02
		if not hot:
			_box(c, Vector3(0.44, 0.04, 0.19), Vector3(0, 1.02, lz), Color.WHITE, blue)
			_box(c, Vector3(0.46, 0.05, 0.015), Vector3(0, 1.035, lz - 0.095), Color.WHITE, rimc)
			_box(c, Vector3(0.46, 0.05, 0.015), Vector3(0, 1.035, lz + 0.095), Color.WHITE, rimc)
			_box(c, Vector3(0.015, 0.05, 0.19), Vector3(-0.225, 1.035, lz), Color.WHITE, rimc)
			_box(c, Vector3(0.015, 0.05, 0.19), Vector3(0.225, 1.035, lz), Color.WHITE, rimc)
			base_y = 1.04
		var n := 5
		if id.begins_with("bun"):
			n = 2
		elif id == "patty" or id == "egg":
			n = 3
		var hh: float = ING[id][2]
		for j in n:
			var it := _make_item(id)
			it.position = Vector3(randf_range(-0.012, 0.012), base_y + hh * (j + 0.5), lz + randf_range(-0.012, 0.012))
			it.rotation_degrees.y = randf() * 360.0
			c.add_child(it)
		var lb := Label3D.new()
		lb.text = ING[id][0]
		lb.font_size = 28
		lb.pixel_size = 0.0007
		lb.modulate = Color("e6f4fc") if not hot else Color("e9eef2")
		lb.outline_size = 0
		lb.rotation_degrees = Vector3(-90, 0, 0)
		lb.position = Vector3(0.0, 1.043, lz + 0.075)
		c.add_child(lb)
		bins.append({"id": id, "pos": c.to_global(Vector3(0, 1.0, lz))})
	return c


func _build_room() -> void:
	var white := Color("b0aba1")
	var wall := Color("b3a587")
	var tile := Color("4f8c96")
	var wood := Color("8a6a48")
	var wood_mat := _tmat("wood", Color("d3ad84"), 1.4, _mat(wood))
	# пол-плитка (шейдер), тёмный
	_ns(_box(self, Vector3(2.9, 0.1, 2.7), Vector3(0, -0.05, -0.05), Color("6f7d86"), _tmat("floor", Color("98a6b0"), 0.7, _mat(Color("6f7d86"), 1, 0.45, 0.5, 0.05, 0.1), 0.45, 0.45)))
	# стены: низ — плитка, верх — тёплая краска
	_wall(Vector3(2.9, 1.0, 0.1), Vector3(0, 0.5, -1.3), tile, 8)
	_wall(Vector3(2.9, 0.7, 0.1), Vector3(0, 2.25, -1.3), wall)
	_wall(Vector3(0.7, 0.9, 0.1), Vector3(-1.05, 1.45, -1.3), wall)
	_wall(Vector3(0.7, 0.9, 0.1), Vector3(1.05, 1.45, -1.3), wall)
	for sx in [-1.4, 1.4]:
		_wall(Vector3(0.1, 1.0, 2.7), Vector3(sx, 0.5, -0.05), tile, 8)
		_wall(Vector3(0.1, 1.6, 2.7), Vector3(sx, 1.8, -0.05), wall)
		_ns(_box(self, Vector3(0.14, 0.05, 2.7), Vector3(sx * 0.964, 1.0, -0.05), wood, wood_mat))
	# потолок с балками и лампами
	_ns(_box(self, Vector3(2.9, 0.1, 2.7), Vector3(0, 2.65, -0.05), Color("8f877a"), _tmat("plaster", Color("a9a090"), 0.8, _mat(Color("8f877a"), 7, 0.9, 0.1, 0.05, 0.0), 0.9, 0.1)))
	for bz in [-1.0, -0.2, 0.6]:
		_ns(_box(self, Vector3(2.9, 0.12, 0.14), Vector3(0, 2.57, bz), wood, wood_mat))
	var lamp := _mat(Color("fff0c8"), 0, 0.5, 0.1, 0.0, 0.0, 1.6)
	for lx in [-0.6, 0.6]:
		_ns(_box(self, Vector3(0.12, 0.04, 0.8), Vector3(lx, 2.58, -0.5), Color.WHITE, lamp))
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0, 2.4, -0.5)
	bulb.light_color = Color("ffd9a8")
	bulb.light_energy = 0.2
	bulb.omni_range = 4.0
	add_child(bulb)
	# рама окна, подоконник, навес
	var pl := _box(self, Vector3(0.1, 1.0, 0.12), Vector3(-0.72, 1.45, -1.24), white)
	pl.rotation_degrees.z = -5
	var pr := _box(self, Vector3(0.1, 1.0, 0.12), Vector3(0.72, 1.45, -1.24), white)
	pr.rotation_degrees.z = 5
	_box(self, Vector3(1.5, 0.08, 0.12), Vector3(0, 1.94, -1.24), white)
	_box(self, Vector3(1.6, 0.06, 0.2), Vector3(0, 1.02, -1.18), white)
	_ns(_box(self, Vector3(3.0, 0.06, 1.3), Vector3(0, 2.62, -1.95), white)).rotation_degrees.x = -8
	for sx in [-0.85, 0.85]:
		_ns(_box(self, Vector3(0.09, 0.09, 1.5), Vector3(sx, 2.35, -1.95), white)).rotation_degrees.x = -22
	# стойка у окна
	_box(self, Vector3(0.74, 0.88, 0.6), Vector3(0, 0.44, -0.6), Color("6b8491"), _mat(Color("6b8491"), 0, 0.6, 0.35, 0.03, 0.15))
	_box(self, Vector3(0.8, 0.12, 0.66), Vector3(0, 0.94, -0.6), Color("8c9ca5"), _tmat("metal", Color("b4c3cc"), 1.5, _mat(Color("8c9ca5"), 0, 0.35, 0.5, 0.02, 0.2), 0.4, 0.45))
	for k in 3:
		var kb := _cyl(self, 0.018, 0.02, Vector3(-0.12 + k * 0.12, 0.7, -0.29), Color("e8ecef"))
		kb.rotation_degrees.x = 90
	# тарелка, мусорная дырка, звонок
	_cyl(self, 0.12, 0.012, Vector3(PLATE.x, 1.006, PLATE.z), Color("cfd3d6"), -1.0, _mat(Color("cfd3d6"), 0, 0.3, 0.6, 0.0, 0.2))
	_cyl(self, 0.095, 0.014, Vector3(PLATE.x, 1.008, PLATE.z), Color("e9ebec"), -1.0, _mat(Color("e9ebec"), 0, 0.25, 0.7, 0.0, 0.2))
	_ns(_cyl(self, 0.1, 0.004, Vector3(TRASH.x, 1.002, TRASH.z), Color("bfc6cc")))
	_ns(_cyl(self, 0.08, 0.006, Vector3(TRASH.x, 1.004, TRASH.z), Color("0c0e10")))
	_cyl(self, 0.055, 0.012, Vector3(BELL.x, 1.006, BELL.z), Color("b8921a"))
	var dome := _sphere(self, 0.048, Vector3(BELL.x, 1.012, BELL.z), Color("f2c22b"), _mat(Color("f2c22b"), 0, 0.2, 0.9, 0.0, 0.3))
	dome.scale = Vector3(1, 0.75, 1)
	_sphere(self, 0.013, Vector3(BELL.x, 1.05, BELL.z), Color("b8921a"))
	# боковые стойки: слева холодные, справа горячие (как на фото)
	_counter(Vector3(-0.78, 0, -0.7), -12.0, false)
	_counter(Vector3(0.78, 0, -0.7), 12.0, true)
	# декор справа: блины и бутылка; слева: тостер и радио
	var rc := Node3D.new()
	rc.position = Vector3(0.8, 0, 0.1)
	add_child(rc)
	_box(rc, Vector3(0.55, 0.88, 0.7), Vector3(0, 0.44, 0), Color("6b8491"))
	_box(rc, Vector3(0.62, 0.12, 0.75), Vector3(0, 0.94, 0), Color("8c9ca5"), _tmat("metal", Color("b4c3cc"), 1.5, _mat(Color("8c9ca5"), 0, 0.35, 0.5, 0.02, 0.2), 0.4, 0.45))
	for k in 4:
		_cyl(rc, 0.1, 0.022, Vector3(0, 1.011 + k * 0.022, 0.1), Color("e6b975"))
	_box(rc, Vector3(0.16, 0.16, 0.22), Vector3(0.1, 1.14, -0.2), Color("2f84a2"))
	_box(rc, Vector3(0.12, 0.01, 0.05), Vector3(0.1, 1.225, -0.2), Color("14171a"))
	var lc := Node3D.new()
	lc.position = Vector3(-0.8, 0, 0.1)
	add_child(lc)
	_box(lc, Vector3(0.55, 0.88, 0.7), Vector3(0, 0.44, 0), Color("6b8491"))
	_box(lc, Vector3(0.62, 0.12, 0.75), Vector3(0, 0.94, 0), Color("8c9ca5"), _tmat("metal", Color("b4c3cc"), 1.5, _mat(Color("8c9ca5"), 0, 0.35, 0.5, 0.02, 0.2), 0.4, 0.45))
	_box(lc, Vector3(0.16, 0.16, 0.22), Vector3(-0.1, 1.14, -0.15), Color("63b274"))
	_cyl(lc, 0.03, 0.14, Vector3(0.1, 1.13, 0.1), Color("d12a2a"))
	_cyl(lc, 0.08, 0.05, Vector3(0.0, 1.045, 0.25), Color("ffffff"), 0.1)
	# полки на боковых стенах
	for sx in [-1.33, 1.33]:
		for sy in [1.45, 1.8]:
			_box(self, Vector3(0.22, 0.04, 1.3), Vector3(sx, sy, -0.2), wood, wood_mat)
			for k in 3:
				_cyl(self, 0.07, 0.06, Vector3(sx, sy + 0.05, -0.65 + k * 0.45), Color.from_hsv(0.05 + 0.27 * k + (0.1 if sx > 0 else 0.0), 0.3, 0.97), 0.09)
	# руки-перчатки
	for i in 2:
		var h := Node3D.new()
		var skin := Color("f4c7a4")
		var palm := _sphere(h, 0.05, Vector3.ZERO, skin)
		palm.scale = Vector3(1.0, 0.55, 1.15)
		_sphere(h, 0.022, Vector3(-0.05 if i == 1 else 0.05, 0.0, -0.02), skin)
		_box(h, Vector3(0.055, 0.045, 0.1), Vector3(0, 0, 0.09), Color("f4f6f8"))
		var f := Node3D.new()
		f.name = "fingers"
		f.position = Vector3(0, 0, -0.05)
		h.add_child(f)
		for k in 4:
			_box(f, Vector3(0.017, 0.017, 0.06), Vector3(-0.027 + k * 0.018, 0, -0.03), skin)
		add_child(h)
		hands.append(h)
		_build_skeleton()


func _build_back_room() -> void:
	var wall := Color("b3a587")
	var tile := Color("4f8c96")
	var wood := Color("8a6a48")
	var wood_mat := _tmat("wood", Color("d3ad84"), 1.4, _mat(wood))
	var steel := _tmat("metal", Color("b4c3cc"), 1.5, _mat(Color("9fb0b9"), 0, 0.35, 0.6, 0.02, 0.2), 0.4, 0.5)
	var zb := 1.35
	# задняя стена с проёмом двери
	_wall(Vector3(1.5, 1.0, 0.1), Vector3(-0.65, 0.5, zb), tile, 8)
	_wall(Vector3(1.5, 1.6, 0.1), Vector3(-0.65, 1.8, zb), wall)
	_wall(Vector3(0.4, 1.0, 0.1), Vector3(1.2, 0.5, zb), tile, 8)
	_wall(Vector3(0.4, 1.6, 0.1), Vector3(1.2, 1.8, zb), wall)
	_wall(Vector3(0.9, 0.5, 0.1), Vector3(0.55, 2.35, zb), wall)
	_ns(_box(self, Vector3(1.5, 0.05, 0.14), Vector3(-0.65, 1.0, 1.29), wood, wood_mat))
	_ns(_box(self, Vector3(0.4, 0.05, 0.14), Vector3(1.2, 1.0, 1.29), wood, wood_mat))
	# дверь: рама, полотно со стеклом, ручка
	_box(self, Vector3(0.96, 0.07, 0.14), Vector3(0.55, 2.13, 1.3), wood, wood_mat)
	_box(self, Vector3(0.07, 2.1, 0.14), Vector3(0.07, 1.05, 1.3), wood, wood_mat)
	_box(self, Vector3(0.07, 2.1, 0.14), Vector3(1.03, 1.05, 1.3), wood, wood_mat)
	_box(self, Vector3(0.88, 2.05, 0.05), Vector3(0.55, 1.025, 1.4), Color("a07a52"), _tmat("wood", Color("e0bb90"), 1.2, _mat(Color("a07a52"))))
	_box(self, Vector3(0.4, 0.55, 0.01), Vector3(0.55, 1.5, 1.37), Color("9fd0e8"), _mat(Color("9fd0e8"), 0, 0.2, 0.8, 0.0, 0.2, 0.5))
	_sphere(self, 0.03, Vector3(0.22, 1.0, 1.35), Color("d9b74a"), _mat(Color("d9b74a"), 0, 0.25, 0.9, 0.0, 0.3))
	var exit_lbl := Label3D.new()
	exit_lbl.text = "СКЛАД"
	exit_lbl.font_size = 40
	exit_lbl.pixel_size = 0.0012
	exit_lbl.modulate = Color("f4e7c8")
	exit_lbl.outline_size = 0
	exit_lbl.rotation_degrees.y = 180
	exit_lbl.position = Vector3(0.55, 2.35, 1.28)
	add_child(exit_lbl)
	# меню-доска
	_box(self, Vector3(1.12, 0.77, 0.03), Vector3(-0.62, 1.65, 1.32), wood, wood_mat)
	_box(self, Vector3(1.0, 0.65, 0.03), Vector3(-0.62, 1.65, 1.305), Color("27403a"), _mat(Color("27403a"), 0, 0.95, 0.05, 0.08, 0.0))
	var menu := Label3D.new()
	menu.text = "МЕНЮ\nЧизбургер ....... 5\nДабл бургер ...... 8\nБекон-бургер ..... 7\nКартошка ......... 3\nКола ............. 2"
	menu.font_size = 34
	menu.pixel_size = 0.0012
	menu.modulate = Color("f1efe2")
	menu.outline_size = 0
	menu.rotation_degrees.y = 180
	menu.position = Vector3(-0.62, 1.65, 1.285)
	add_child(menu)
	# часы
	_cyl(self, 0.17, 0.03, Vector3(-1.15, 2.2, 1.3), Color("6b4a2e"), -1.0, wood_mat).rotation_degrees.x = 90
	var face := _cyl(self, 0.15, 0.03, Vector3(-1.15, 2.2, 1.285), Color("f2efe6"))
	face.rotation_degrees.x = 90
	clock_h = Node3D.new()
	clock_h.position = Vector3(-1.15, 2.2, 1.268)
	add_child(clock_h)
	_box(clock_h, Vector3(0.016, 0.075, 0.006), Vector3(0, 0.0375, 0), Color("2b2f33"))
	clock_m = Node3D.new()
	clock_m.position = Vector3(-1.15, 2.2, 1.262)
	add_child(clock_m)
	_box(clock_m, Vector3(0.011, 0.11, 0.006), Vector3(0, 0.055, 0), Color("2b2f33"))
	# холодильник в левом углу
	_box(self, Vector3(0.7, 1.9, 0.62), Vector3(-1.0, 0.95, 0.99), Color("9fb0b9"), steel)
	_box(self, Vector3(0.68, 0.015, 0.02), Vector3(-1.0, 1.3, 0.675), Color("56626a"))
	_box(self, Vector3(0.03, 0.4, 0.03), Vector3(-0.72, 1.6, 0.665), Color("56626a"))
	_box(self, Vector3(0.03, 0.5, 0.03), Vector3(-0.72, 0.85, 0.665), Color("56626a"))
	for k in 3:
		_box(self, Vector3(0.06, 0.06, 0.012), Vector3(-1.2 + k * 0.1, 1.55 + (k % 2) * 0.07, 0.675), Color.from_hsv(0.0 + k * 0.3, 0.7, 0.9))
	# стеллаж с коробками справа
	for sx in [0.9, 1.35]:
		_box(self, Vector3(0.04, 1.8, 0.04), Vector3(sx, 0.9, 0.7), wood, wood_mat)
		_box(self, Vector3(0.04, 1.8, 0.04), Vector3(sx, 0.9, 1.25), wood, wood_mat)
	for sy in [0.45, 0.95, 1.45]:
		_box(self, Vector3(0.5, 0.04, 0.6), Vector3(1.125, sy, 0.975), wood, wood_mat)
		for k in 2:
			_box(self, Vector3(0.2, 0.22, 0.25), Vector3(1.0 + k * 0.24, sy + 0.13, 0.9 + k * 0.1), Color("c19a6b"))
	for k in 4:
		_cyl(self, 0.045, 0.14, Vector3(1.0 + k * 0.1, 1.54, 1.15), Color.from_hsv(0.08 * k, 0.6, 0.9))
	# ведро для швабры и мусорка
	_cyl(self, 0.13, 0.3, Vector3(0.1, 0.15, 1.15), Color("f2c22b"), 0.16)
	_cyl(self, 0.2, 0.62, Vector3(-0.05, 0.31, 0.4), Color("6b7780"), 0.22)
	# ковёр-дорожка
	_ns(_box(self, Vector3(1.0, 0.012, 1.8), Vector3(0, 0.006, 0.4), Color("7a3b34"), _mat(Color("7a3b34"), 0, 1.0, 0.05, 0.12, 0.0)))
	# окна на боковых стенах
	for sx in [-1.345, 1.345]:
		_ns(_box(self, Vector3(0.02, 0.7, 0.8), Vector3(sx, 1.6, 0.9), Color("a9d4ee"), _mat(Color("a9d4ee"), 0, 0.2, 0.8, 0.0, 0.2, 0.6)))
		_box(self, Vector3(0.04, 0.78, 0.04), Vector3(sx, 1.6, 0.5), wood, wood_mat)
		_box(self, Vector3(0.04, 0.78, 0.04), Vector3(sx, 1.6, 1.3), wood, wood_mat)
		_box(self, Vector3(0.04, 0.04, 0.84), Vector3(sx, 1.99, 0.9), wood, wood_mat)
		_box(self, Vector3(0.04, 0.04, 0.84), Vector3(sx, 1.21, 0.9), wood, wood_mat)
		_box(self, Vector3(0.04, 0.7, 0.03), Vector3(sx, 1.6, 0.9), wood, wood_mat)
	# освещение сзади
	var lamp := _mat(Color("fff0c8"), 0, 0.5, 0.1, 0.0, 0.0, 1.6)
	for lx in [-0.6, 0.6]:
		_ns(_box(self, Vector3(0.12, 0.04, 0.8), Vector3(lx, 2.58, 0.7), Color.WHITE, lamp))
	var bulb2 := OmniLight3D.new()
	bulb2.position = Vector3(0, 2.4, 0.8)
	bulb2.light_color = Color("ffd9a8")
	bulb2.light_energy = 0.2
	bulb2.omni_range = 4.0
	add_child(bulb2)


func _build_sauces() -> void:
	# рейка и висящие на верёвках бутылки
	_box(self, Vector3(0.9, 0.04, 0.05), Vector3(0, 1.97, -0.85), Color("f8f9fa"))
	var defs: Array = [["mustard", -0.3, Color("e6c200"), 25.0], ["mayo", 0.0, Color("fff3d0"), 0.0], ["ketchup", 0.3, Color("d11a1a"), -25.0]]
	for d in defs:
		var rest := Vector3(d[1], 1.3, -0.85)
		var b := Node3D.new()
		b.position = rest
		b.rotation_degrees.z = d[3]
		b.scale = Vector3.ONE * 1.3
		add_child(b)
		var gloss := _mat(d[2], 0, 0.25, 0.8, 0.02, 0.35)
		_cyl(b, 0.04, 0.17, Vector3.ZERO, d[2], -1.0, gloss)
		_cyl(b, 0.04, 0.07, Vector3(0, -0.12, 0), d[2], 0.012, gloss)
		_cyl(b, 0.016, 0.03, Vector3(0, -0.17, 0), Color("f4f4f4"))
		_cyl(b, 0.042, 0.06, Vector3(0, 0.0, 0), Color("fafafa"), -1.0, _mat(Color("fafafa"), 0, 0.5, 0.2, 0.0, 0.0))
		_cyl(b, 0.02, 0.03, Vector3(0, 0.1, 0), Color("f4f4f4"))
		var st := _string(rest.x, rest.z, 1.95, rest.y + 0.16)
		sauces.append({"id": d[0], "node": b, "rest": rest, "string": st})


func _build_boards() -> void:
	# цифровой таймер на верёвках
	_box(self, Vector3(0.5, 0.26, 0.03), Vector3(0, 1.78, -1.15), Color("101418"))
	_string(-0.18, -1.15, 1.94, 1.91)
	_string(0.18, -1.15, 1.94, 1.91)
	timer_lbl = Label3D.new()
	timer_lbl.font_size = 150
	timer_lbl.pixel_size = 0.0014
	timer_lbl.modulate = Color("39ff5a")
	timer_lbl.outline_size = 0
	timer_lbl.text = "--"
	timer_lbl.position = Vector3(0, 1.78, -1.133)
	add_child(timer_lbl)
	# картинка заказа в рамке
	_box(self, Vector3(0.44, 0.44, 0.02), Vector3(0.52, 1.68, -1.15), Color("c9d3d8"))
	_box(self, Vector3(0.38, 0.38, 0.021), Vector3(0.52, 1.68, -1.15), Color("c9c3b0"))
	_string(0.38, -1.15, 1.94, 1.9)
	_string(0.66, -1.15, 1.94, 1.9)
	board_prev = Node3D.new()
	board_prev.position = Vector3(0.52, 1.56, -1.13)
	board_prev.scale = Vector3.ONE * 1.15
	add_child(board_prev)
	# список заказа справа на стене + памятка
	_box(self, Vector3(0.52, 0.5, 0.02), Vector3(1.05, 1.62, -1.24), Color("c9c3b0"))
	board_txt = Label3D.new()
	board_txt.font_size = 32
	board_txt.pixel_size = 0.0014
	board_txt.modulate = Color("222222")
	board_txt.outline_size = 0
	board_txt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	board_txt.position = Vector3(1.05, 1.84, -1.225)
	add_child(board_txt)
	_box(self, Vector3(0.46, 0.22, 0.01), Vector3(1.05, 1.17, -1.24), Color("f4c27a"))
	var note := Label3D.new()
	note.text = "Кулак — взять\nРазжать — положить\nБутылка над бургером\nЗвонок — ладонью\nЗнак ОК — идти"
	note.font_size = 26
	note.pixel_size = 0.0011
	note.modulate = Color("5a3a12")
	note.outline_size = 0
	note.position = Vector3(1.05, 1.17, -1.232)
	add_child(note)
	# счётчик клиентов слева
	_box(self, Vector3(0.52, 0.55, 0.02), Vector3(-1.05, 1.6, -1.24), Color("1a2733"))
	var cap := Label3D.new()
	cap.text = "КЛИЕНТОВ"
	cap.font_size = 30
	cap.pixel_size = 0.0014
	cap.modulate = Color("9fc4e0")
	cap.outline_size = 0
	cap.position = Vector3(-1.05, 1.82, -1.23)
	add_child(cap)
	served_lbl = Label3D.new()
	served_lbl.text = "0"
	served_lbl.font_size = 150
	served_lbl.pixel_size = 0.0014
	served_lbl.modulate = Color("39ff5a")
	served_lbl.outline_size = 0
	served_lbl.position = Vector3(-1.05, 1.6, -1.23)
	add_child(served_lbl)
	for k in 3:
		var s := _sphere(self, 0.028, Vector3(-1.15 + k * 0.1, 1.37, -1.225), Color("39d353"))
		lives.append(s)
	# статус над окном
	status_lbl = Label3D.new()
	status_lbl.font_size = 44
	status_lbl.pixel_size = 0.0011
	status_lbl.modulate = Color("1f2a33")
	status_lbl.outline_size = 0
	status_lbl.position = Vector3(0, 2.25, -1.24)
	add_child(status_lbl)


func _update_hud() -> void:
	served_lbl.text = str(served)
	for k in 3:
		lives[k].material_override = _mat(Color("39d353") if k >= strikes else Color("e0352b"), 0, 0.3, 0.6, 0.0, 0.3)


# ---------- ингредиенты ----------
func _make_item(id: String) -> Node3D:
	var d: Array = ING[id]
	var root := Node3D.new()
	var r: float = d[3]
	var h: float = d[2]
	var col: Color = d[1]
	match id:
		"bun_b":
			_cyl(root, r, h, Vector3.ZERO, col, r * 0.92, _mat(col, 4, 0.7, 0.3, 0.1, 0.25))
		"bun_t":
			var s := _sphere(root, r, Vector3(0, -h / 2.0, 0), col, _mat(col, 4, 0.55, 0.45, 0.1, 0.3))
			s.scale = Vector3(1, h / r, 1)
			for k in 7:
				var a := k * TAU / 7.0
				var rr := r * 0.5 * (0.4 + 0.6 * float(k % 3) / 2.0)
				var sy := -h / 2.0 + h * sqrt(maxf(0.0, 1.0 - pow(rr / r, 2))) + 0.002
				var sd := _sphere(root, 0.006, Vector3(cos(a) * rr, sy, sin(a) * rr), Color("f7e9b8"))
				sd.scale = Vector3(1.4, 0.7, 1)
		"patty":
			_cyl(root, r, h, Vector3.ZERO, col, r * 0.95, _mat(col, 2, 0.6, 0.4, 0.14, 0.15))
		"cheese":
			var c := _box(root, Vector3(r * 1.8, h, r * 1.8), Vector3.ZERO, col, _mat(col, 0, 0.3, 0.6, 0.04, 0.3))
			c.rotation_degrees.y = 20
		"salad":
			_cyl(root, r * 0.85, h, Vector3.ZERO, col)
			_torus(root, r * 0.8, r * 1.08, Vector3.ZERO, Color("5fb83a")).scale = Vector3(1, 0.5, 1)
		"tomato":
			_cyl(root, r, h, Vector3.ZERO, col, -1.0, _mat(col, 0, 0.25, 0.7, 0.03, 0.3))
			_cyl(root, r * 0.78, h + 0.002, Vector3.ZERO, Color("f4735a"))
		"ham":
			_cyl(root, r * 0.92, h, Vector3.ZERO, col, -1.0, _mat(col, 0, 0.4, 0.5, 0.05, 0.25))
			_torus(root, r * 0.85, r * 1.05, Vector3.ZERO, Color("f7c5cb")).scale = Vector3(1, 0.45, 1)
		"pickle":
			for k in 2:
				var px := -0.03 + k * 0.06
				_cyl(root, r, h, Vector3(px, 0, 0), col, -1.0, _mat(col, 0, 0.25, 0.7, 0.03, 0.3))
				_cyl(root, r * 0.72, h + 0.002, Vector3(px, 0, 0), Color("b9d77a"))
		"bacon":
			for k in 2:
				var z := -0.03 + k * 0.06
				var b := _box(root, Vector3(r * 2.2, h, 0.045), Vector3(0, 0, z), col)
				b.rotation_degrees.y = -8 + k * 16
				var st := _box(root, Vector3(r * 2.2, h + 0.002, 0.012), Vector3(0, 0, z), Color("f0b1a0"))
				st.rotation_degrees.y = -8 + k * 16
		"egg":
			_cyl(root, r, h * 0.6, Vector3(0, -h * 0.2, 0), col, -1.0, _mat(col, 0, 0.3, 0.6, 0.02, 0.3))
			var y := _sphere(root, 0.03, Vector3(0, h * 0.1, 0), Color("f7a81b"), _mat(Color("f7a81b"), 0, 0.2, 0.9, 0.0, 0.3))
			y.scale = Vector3(1, 0.6, 1)
		"ketchup", "mayo", "mustard":
			var sm := _mat(col, 0, 0.2, 0.8, 0.0, 0.3)
			_cyl(root, r * 0.85, h, Vector3.ZERO, col, -1.0, sm)
			for k in 4:
				var a2 := k * TAU / 4.0
				_sphere(root, 0.014, Vector3(cos(a2) * r * 0.55, h * 0.4, sin(a2) * r * 0.55), col, sm)
		_:
			_cyl(root, r, h, Vector3.ZERO, col)
	return root


# ---------- клиенты, машины ----------
func _make_car() -> Node3D:
	var pal: Array[String] = ["f2a65a", "e8697a", "7bc4a4", "8ab4e8", "f2d06b", "b79ae0", "ef8354", "5fb0b7"]
	var col := Color(pal[randi() % pal.size()])
	var dark := col.darkened(0.25)
	var shiny := _mat(col, 0, 0.3, 0.7, 0.02, 0.3)
	var kind := randi() % 4
	var c := Node3D.new()
	var length := 2.3
	var roof_len := 1.4
	var roof_x := -0.1
	var roof_y := 1.72
	match kind:
		1:
			length = 1.9
			roof_len = 1.3
			roof_x = -0.15
			roof_y = 1.76
		2:
			length = 2.6
			roof_len = 1.1
			roof_x = 0.1
			roof_y = 1.7
			_box(c, Vector3(1.1, 0.35, 1.05), Vector3(-0.75, 0.9, 0), dark)
		3:
			length = 2.4
			roof_len = 2.2
			roof_x = 0.0
			roof_y = 1.88
	_box(c, Vector3(length, 0.5, 1.05), Vector3(0, 0.55, 0), col, shiny)
	_box(c, Vector3(length, 0.1, 1.05), Vector3(0, 0.85, 0), dark)
	_box(c, Vector3(roof_len, 0.07, 1.05), Vector3(roof_x, roof_y, 0), col, shiny)
	var px: float = roof_x - roof_len / 2.0 + 0.04
	var px2: float = roof_x + roof_len / 2.0 - 0.04
	var ph := roof_y - 0.85
	for sx in [px, px2]:
		for sz in [-0.5, 0.5]:
			_box(c, Vector3(0.07, ph, 0.07), Vector3(sx, 0.85 + ph / 2.0, sz), col)
	if kind == 3:
		_box(c, Vector3(0.7, 0.6, 1.05), Vector3(-0.85, 1.15, 0), col, shiny)
	for sx in [-length / 2.0 + 0.4, length / 2.0 - 0.4]:
		var w := _cyl(c, 0.27, 0.2, Vector3(sx, 0.27, 0.52), Color("23272b"))
		w.rotation_degrees.x = 90
		var hc := _cyl(c, 0.12, 0.21, Vector3(sx, 0.27, 0.52), Color("d3d9de"), -1.0, _mat(Color("d3d9de"), 0, 0.2, 0.9, 0.0, 0.2))
		hc.rotation_degrees.x = 90
	# фары
	_sphere(c, 0.07, Vector3(length / 2.0, 0.6, 0.3), Color("fff4b0"))
	_sphere(c, 0.07, Vector3(length / 2.0, 0.6, -0.3), Color("fff4b0"))
	c.set_meta("brows", _make_driver(c))
	return c


func _make_driver(c: Node3D) -> Array:
	var dn := Node3D.new()
	dn.position = Vector3(0, -0.25, -0.025)
	dn.scale = Vector3.ONE * 1.25
	c.add_child(dn)
	c = dn
	var skins: Array[String] = ["f0c8a0", "e0a57c", "c68a5e", "9a6542", "6e4430"]
	var hairs: Array[String] = ["3b2a22", "1c1816", "8a5a2b", "d9b25a", "b5532a", "c9c9c9"]
	var skin := Color(skins[randi() % skins.size()])
	var hair := Color(hairs[randi() % hairs.size()])
	var sweater := Color.from_hsv(randf(), 0.5, 0.65)
	var sk := _mat(skin, 0, 0.8, 0.1, 0.04, 0.1, 0.0, 1.0)
	var hm := _mat(hair, 0, 0.9, 0.05, 0.05, 0.05, 0.0, 1.0)
	var sw := _mat(sweater, 0, 0.9, 0.05, 0.05, 0.05, 0.0, 1.0)
	# плечи и торс — угловатые
	_box(c, Vector3(0.46, 0.34, 0.26), Vector3(0, 1.02, 0.1), sweater, sw)
	var sh := _box(c, Vector3(0.52, 0.14, 0.24), Vector3(0, 1.22, 0.1), sweater, sw)
	sh.rotation_degrees.z = 0
	_box(c, Vector3(0.1, 0.12, 0.1), Vector3(0, 1.36, 0.1), skin, sk)
	# голова: вытянутая граненая, подбородок, нос, уши
	var hd := _sphere(c, 0.15, Vector3(0, 1.53, 0.1), skin, sk, 7)
	hd.scale = Vector3(0.9, 1.2, 0.95)
	var jaw := _box(c, Vector3(0.17, 0.1, 0.17), Vector3(0, 1.4, 0.13), skin, sk)
	jaw.rotation_degrees.x = 10
	var nose := _box(c, Vector3(0.04, 0.075, 0.06), Vector3(0, 1.5, 0.27), skin, sk)
	nose.rotation_degrees.x = -15
	_box(c, Vector3(0.025, 0.07, 0.05), Vector3(-0.145, 1.52, 0.1), skin, sk)
	_box(c, Vector3(0.025, 0.07, 0.05), Vector3(0.145, 1.52, 0.1), skin, sk)
	var style := randi() % 5
	match style:
		0:
			var hr := _sphere(c, 0.16, Vector3(0, 1.6, 0.07), hair, hm, 7)
			hr.scale = Vector3(1, 0.62, 1)
		1:
			var capc := Color.from_hsv(randf(), 0.7, 0.75)
			var cm := _mat(capc, 0, 0.8, 0.1, 0.05, 0.05, 0.0, 1.0)
			_box(c, Vector3(0.3, 0.1, 0.3), Vector3(0, 1.67, 0.08), capc, cm)
			_box(c, Vector3(0.24, 0.015, 0.16), Vector3(0, 1.63, 0.27), capc, cm)
		2:
			var bc := Color.from_hsv(randf(), 0.6, 0.8)
			var bm := _mat(bc, 0, 0.9, 0.05, 0.05, 0.05, 0.0, 1.0)
			var bn := _sphere(c, 0.17, Vector3(0, 1.62, 0.08), bc, bm, 7)
			bn.scale = Vector3(1, 0.75, 1)
			_box(c, Vector3(0.05, 0.05, 0.05), Vector3(0, 1.78, 0.08), Color.WHITE)
		4:
			var hr2 := _sphere(c, 0.16, Vector3(0, 1.6, 0.07), hair, hm, 7)
			hr2.scale = Vector3(1, 0.62, 1)
			_box(c, Vector3(0.3, 0.34, 0.06), Vector3(0, 1.45, -0.05), hair, hm)
	var brows: Array = []
	for ex in [-0.065, 0.065]:
		_box(c, Vector3(0.05, 0.03, 0.012), Vector3(ex, 1.55, 0.255), Color.WHITE)
		_box(c, Vector3(0.022, 0.026, 0.012), Vector3(ex + 0.01, 1.55, 0.262), Color.BLACK)
		brows.append(_box(c, Vector3(0.07, 0.014, 0.012), Vector3(ex, 1.6, 0.258), hair, hm))
	_box(c, Vector3(0.07, 0.012, 0.012), Vector3(0, 1.43, 0.25), Color("8a4a3a"))
	if randf() < 0.35:
		for ex in [-0.065, 0.065]:
			var g := _box(c, Vector3(0.065, 0.05, 0.01), Vector3(ex, 1.55, 0.275), Color("22272b"))
			g.scale = Vector3(1, 1, 1)
		_box(c, Vector3(0.05, 0.008, 0.008), Vector3(0, 1.56, 0.275), Color("22272b"))
	if randf() < 0.3:
		_box(c, Vector3(0.11, 0.025, 0.02), Vector3(0, 1.46, 0.28), hair, hm)
	_box(c, Vector3(0.12, 0.12, 0.45), Vector3(0.26, 1.0, 0.38), sweater, sw)
	_box(c, Vector3(0.1, 0.1, 0.1), Vector3(0.26, 1.0, 0.64), skin, sk)
	if randf() < 0.25:
		var dog := Color("a8723e")
		var dm := _mat(dog, 0, 0.9, 0.05, 0.05, 0.05, 0.0, 1.0)
		_sphere(c, 0.12, Vector3(-0.55, 1.2, 0.3), dog, dm, 7)
		_box(c, Vector3(0.05, 0.12, 0.04), Vector3(-0.66, 1.26, 0.28), dog.darkened(0.2), dm)
		_box(c, Vector3(0.05, 0.12, 0.04), Vector3(-0.44, 1.26, 0.28), dog.darkened(0.2), dm)
		_box(c, Vector3(0.06, 0.05, 0.06), Vector3(-0.55, 1.17, 0.4), Color("1c1816"))
		_box(c, Vector3(0.02, 0.02, 0.01), Vector3(-0.6, 1.24, 0.41), Color.BLACK)
		_box(c, Vector3(0.02, 0.02, 0.01), Vector3(-0.5, 1.24, 0.41), Color.BLACK)
	return brows


func _new_customer() -> void:
	order = ["bun_b", "patty"]
	if tutorial:
		order.append("bun_t")
	else:
		var extras: Array[String] = ["cheese", "salad", "tomato", "ham", "pickle", "bacon", "egg", "ketchup", "mayo", "mustard"]
		extras.shuffle()
		for k in randi_range(1, mini(5, 1 + int(served / 3.0))):
			order.append(extras[k])
		order.append("bun_t")
	time_left = maxf(35.0, 70.0 - served * 3.0)
	car = _make_car()
	car.position = Vector3(7, 0, -1.9)
	add_child(car)
	car_state = "arriving"
	_refresh_board()


func _refresh_board() -> void:
	for c in board_prev.get_children():
		c.queue_free()
	var y := 0.0
	var lines: Array[String] = []
	for k in order.size():
		var id := order[k]
		var h: float = ING[id][2]
		var it := _make_item(id)
		it.position = Vector3(0, y + h / 2.0, 0)
		board_prev.add_child(it)
		y += h
		lines.append("%d) %s" % [k + 1, ING[id][0]])
	board_txt.text = "\n".join(lines)


func _clear_plate() -> void:
	for n in stack_nodes:
		n.queue_free()
	stack.clear()
	stack_nodes.clear()
	stack_h = 1.02


func _push_stack(id: String, node: Node3D = null) -> void:
	var it := node
	if it == null:
		it = _make_item(id)
		add_child(it)
	if stack.size() >= 14:
		it.queue_free()
		return
	var h: float = ING[id][2]
	stack.append(id)
	stack_nodes.append(it)
	it.position = Vector3(PLATE.x, stack_h + h / 2.0, PLATE.z)
	it.rotation_degrees.y = 0
	stack_h += h


func _serve() -> void:
	if stack == order:
		if not tutorial:
			score += 10 + int(time_left)
		tutorial = false
		served += 1
	elif not tutorial:
		strikes += 1
	_leave()


func _leave() -> void:
	_clear_plate()
	car_state = "leaving"
	if strikes >= 3:
		over = true
	_update_hud()


func _restart() -> void:
	score = 0
	served = 0
	strikes = 0
	over = false
	_update_hud()
	if car == null:
		_new_customer()


# ---------- цикл ----------
func _process(dt: float) -> void:
	_layout()
	if ht != null and not ht_started and "android.permission.CAMERA" in OS.get_granted_permissions():
		ht.start()
		ht_started = true
	dbg_t -= dt
	if dbg_t <= 0.0:
		dbg_t = 0.4
		var tx := _hud_text()
		for l in hud:
			l.text = tx
		if clock_m != null:
			var tm := Time.get_datetime_dict_from_system()
			clock_m.rotation_degrees.z = float(tm["minute"]) * 6.0
			clock_h.rotation_degrees.z = (float(tm["hour"] % 12) + float(tm["minute"]) / 60.0) * 30.0
	_update_head(dt)
	_update_hands(dt)
	_update_move(dt)
	_menu_update(dt)
	_update_game(dt)


func _poll_ori() -> Array:
	if not OS.has_feature("web"):
		return []
	var s = JavaScriptBridge.eval("JSON.stringify(window.ori||[])")
	if typeof(s) != TYPE_STRING:
		return []
	var r = JSON.parse_string(s)
	return r if r is Array else []


func _update_head(dt: float) -> void:
	var q := _poll_ori()
	if q.size() == 4:
		var b := Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized())
		if not ori_ready or touches.size() >= 3:
			var f := b * Vector3(0, 0, -1)
			ori_off = Basis(Vector3.UP, -atan2(-f.x, -f.z))
			ori_ready = true
		head.basis = ori_off * b
	else:
		var g := Input.get_gyroscope() * GYRO_SCALE
		yaw += g.y * dt * SIGN_YAW
		pitch += g.x * dt * SIGN_PITCH
		yaw += Input.get_axis("ui_right", "ui_left") * dt
		pitch += Input.get_axis("ui_down", "ui_up") * dt
		pitch = clampf(pitch, -1.2, 1.2)
		head.basis = Basis.from_euler(Vector3(pitch, yaw, 0))
	for i in 2:
		cams[i].global_transform = head.global_transform * Transform3D(Basis(), Vector3((i * 2 - 1) * EYE, 0, 0))


func _input(e: InputEvent) -> void:
	var sz := get_viewport().get_visible_rect().size
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		_menu_toggle()
	if e is InputEventScreenTouch:
		touched_once = true
		if e.pressed:
			touches[e.index] = e.position / sz
			if menu_open:
				_menu_touch(e.position / sz)
		else:
			touches.erase(e.index)
	elif e is InputEventScreenDrag:
		touches[e.index] = e.position / sz


func _poll_js() -> Array:
	var raw = ""
	if ht != null:
		raw = ht.getHands()
	elif OS.has_feature("web"):
		raw = JavaScriptBridge.eval("JSON.stringify(window.hands||[])")
	else:
		return []
	if typeof(raw) != TYPE_STRING:
		return []
	var r = JSON.parse_string(raw)
	return r if r is Array else []


func _update_hands(dt: float) -> void:
	# прицел руки: положение кисти на экране камеры -> луч из головы -> точка на стойке
	var tg: Array = [null, null]
	var hs := _poll_js()
	if hs.size() > 0:
		hs.sort_custom(func(a, b): return a["x"] < b["x"])
		var idxs: Array = [1] if hs.size() == 1 else [0, 1]
		for k in idxs.size():
			var h = hs[k]
			tg[idxs[k]] = [Vector2(float(h["x"]), float(h["y"])), float(h["f"]) > 0.5, h]
	elif touches.size() > 0:
		var p: Vector2 = touches.get(0, touches.values()[0])
		tg[1] = [p, touches.has(1), null]
	var walk_ok := started and not menu_open
	var eye := head.global_position
	var has_lm: Array[bool] = [false, false]
	var ok_raw: Array[bool] = [false, false]
	for i in 2:
		var has: bool = tg[i] != null
		if has:
			lost_t[i] = 0.0
		else:
			lost_t[i] += dt
		var live: bool = has or lost_t[i] < GRACE
		live_h[i] = live
		if has:
			var hd = tg[i][2]
			var rawf: bool = tg[i][1]
			if hd != null and (hd as Dictionary).has("lm"):
				var lm: Array = hd["lm"]
				has_lm[i] = true
				ok_raw[i] = walk_ok and _is_ok(lm)
				# кулак с гистерезисом: закрыть легко, держать крепко
				rawf = _fist_metric(lm) < (1.6 if fstate[i] else 1.3)
				if ok_raw[i]:
					rawf = false
			if rawf != fstate[i]:
				fst_t[i] += dt
				if fst_t[i] >= 0.05:
					fstate[i] = rawf
					fst_t[i] = 0.0
			else:
				fst_t[i] = 0.0
			_smooth_aim(i, tg[i][0])
		elif not live:
			fstate[i] = false
			fst_t[i] = 0.0
			aim_init[i] = false
		# знак ОК (с задержкой, чтобы не дёргалось)
		if ok_raw[i]:
			ok_t[i] = minf(ok_t[i] + dt, 0.3)
		else:
			ok_t[i] = maxf(ok_t[i] - dt, 0.0)
		if ok_on[i] and ok_t[i] < 0.05:
			ok_on[i] = false
		elif not ok_on[i] and ok_t[i] >= 0.15:
			ok_on[i] = true
		if not walk_ok:
			ok_on[i] = false
			ok_t[i] = 0.0
	if ctrl_mode == 0:
		# управление трекингом: каждая рука целится своей точкой
		for i in 2:
			var live: bool = live_h[i]
			hand_on[i] = live
			var want := false
			if live:
				var dir := _aim_dir(aim_s[i])
				_set_pointer(i, dir)
				hov[i] = {} if menu_open else _pick(i, eye, dir)
				want = fstate[i]
				if has_lm[i] and tg[i] != null:
					var bl := head.global_transform.affine_inverse() * hand_pos[i]
					_update_skeleton(i, bl, tg[i][2], 2 if ok_raw[i] else (1 if want else 0))
			else:
				hov[i] = {}
				skel_init[i] = false
			skels[i].visible = live and skel_init[i]
			hands[i].visible = (not live) and hs.size() == 0 and not menu_open
			hands[i].global_transform = Transform3D(head.global_transform.basis, hand_pos[i])
			(hands[i].get_node("fingers") as Node3D).rotation_degrees.x = -75.0 if want else 0.0
			_hand_edge(i, want, i)
	else:
		# управление точкой: прицел в центре взгляда, клик — кулак любой руки или задержка взгляда
		for i in 2:
			skels[i].visible = false
			hands[i].visible = false
			skel_init[i] = false
		var dir0 := -head.global_transform.basis.z
		_set_pointer(0, dir0)
		hand_on[0] = true
		hand_on[1] = false
		hov[0] = {} if menu_open else _pick(0, eye, dir0)
		hov[1] = {}
		_hand_edge(0, fstate[0] or fstate[1], 2)
		fist[1] = false
	for i in 2:
		if held[i] != null:
			held[i].global_position = hand_pos[i] + Vector3(0, -0.04, 0)
		if held_sauce[i] >= 0:
			var bn: Node3D = sauces[held_sauce[i]]["node"]
			bn.global_position = hand_pos[i] + Vector3(0, 0.12, 0)
			sauce_cd[i] = maxf(0.0, sauce_cd[i] - dt)
			var hp := hand_pos[i]
			if sauce_cd[i] == 0.0 and Vector2(hp.x - PLATE.x, hp.z - PLATE.z).length() < 0.17:
				sauce_cd[i] = 1.0
				_push_stack(sauces[held_sauce[i]]["id"])
	_update_dots()


func _hand_edge(i: int, want: bool, menu_idx: int) -> void:
	if want and not fist[i]:
		if menu_open:
			_menu_click(menu_idx)
		else:
			_grab(i)
	elif not want and fist[i]:
		if not menu_open:
			_release(i)
	fist[i] = want


func _smooth_aim(i: int, raw: Vector2) -> void:
	if not aim_init[i]:
		aim_s[i] = raw
		aim_init[i] = true
		return
	# медленно — сильное сглаживание (убирает дрожь), быстро — почти без задержки
	var d := raw.distance_to(aim_s[i])
	aim_s[i] = aim_s[i].lerp(raw, clampf(0.18 + d * 14.0, 0.18, 0.9))


func _aim_dir(a: Vector2) -> Vector3:
	var yaw := deg_to_rad((a.x - 0.5) * (70.0 if menu_open else 130.0))
	var pitch := deg_to_rad((-14.0 if menu_open else -38.0) + (0.5 - a.y) * (34.0 if menu_open else 90.0))
	var dl := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	return (head.global_transform.basis * dl).normalized()


func _set_pointer(i: int, dir: Vector3) -> void:
	hand_dir[i] = dir
	var eye := head.global_position
	var t := 1.0
	var lift := 0.07
	if menu_open:
		t = MENU_DIST
		lift = 0.0
	elif dir.y < -0.05:
		t = clampf((SURF_Y - eye.y) / dir.y, 0.25, 1.15)
	hand_pos[i] = eye + dir * t + Vector3(0, lift, 0)


func _fist_metric(lm: Array) -> float:
	var palm := _d2(lm[0], lm[9])
	if palm < 0.001:
		return 9.0
	var sum := 0.0
	for k in [8, 12, 16, 20]:
		sum += _d2(lm[k], lm[0]) / palm
	return sum / 4.0


func _plate_pt() -> Vector3:
	return Vector3(PLATE.x, (PLATE.y + stack_h) * 0.5 + 0.03, PLATE.z)


func _ray_d(eye: Vector3, dir: Vector3, p: Vector3) -> float:
	var v := p - eye
	var t := v.dot(dir)
	if t < 0.1:
		return 99.0
	return (v - dir * t).length()


# что под прицелом: ближайшая к лучу цель с щедрым радиусом (не зависит от глубины руки)
func _pick(i: int, eye: Vector3, dir: Vector3) -> Dictionary:
	var holding := held[i] != null or held_sauce[i] >= 0
	var cands: Array = []
	if not holding:
		for k in bins.size():
			cands.append(["bin", k, (bins[k]["pos"] as Vector3) + Vector3(0, 0.07, 0), 0.11])
		for k in sauces.size():
			if not _sauce_taken(k):
				cands.append(["sauce", k, (sauces[k]["node"] as Node3D).global_position, 0.10])
		if not stack.is_empty():
			cands.append(["plate", 0, _plate_pt(), 0.15])
			if ctrl_mode == 0:
				cands.append(["window", 0, WINDOW_PT, 0.3])
		cands.append(["bell", 0, BELL, 0.12])
		cands.append(["menu", 0, MENU_BTN, 0.09])
	else:
		cands.append(["plate", 0, _plate_pt(), 0.2])
		cands.append(["trash", 0, TRASH, 0.14])
	var rh := _best_of(cands, eye, dir, 1.0, false)
	if ctrl_mode == 1:
		return rh[1]
	# подсказка взглядом: если рука целится неточно, берём то, на что смотришь (предмет «прилетает» в руку)
	var rg := _best_of(cands, eye, -head.global_transform.basis.z, 1.7, true)
	if not (rh[1] as Dictionary).is_empty() and float(rh[0]) < 0.6:
		return rh[1]
	if not (rg[1] as Dictionary).is_empty():
		return rg[1]
	return rh[1]


func _best_of(cands: Array, eye: Vector3, dir: Vector3, rs: float, assist: bool) -> Array:
	var best := {}
	var bs := 1.0
	for c in cands:
		if assist and (c[0] == "window" or c[0] == "menu"):
			continue
		var sc: float = _ray_d(eye, dir, c[2]) / (float(c[3]) * rs)
		if sc < bs:
			bs = sc
			best = {"kind": c[0], "i": c[1], "pos": c[2]}
	return [bs, best]


func _ring() -> void:
	if bell_cd > 0.0:
		return
	bell_cd = 1.0
	if over:
		_restart()
	elif car_state == "waiting":
		_serve()


# задержка на цели: звонок и кнопка МЕНЮ — открытой ладонью; в режиме «точка» — всё взглядом
func _update_dwell(dt: float) -> void:
	dwell_cool = maxf(0.0, dwell_cool - dt)
	var mp := 0.0
	for i in 2:
		var h: Dictionary = hov[i]
		var need := 0.0
		var holding := held[i] != null or held_sauce[i] >= 0
		if not h.is_empty() and dwell_cool == 0.0 and hand_on[i] and not fist[i]:
			var kind: String = h["kind"]
			if ctrl_mode == 1:
				match kind:
					"bin", "sauce":
						need = 0.7
					"bell":
						need = 0.6
					"plate":
						need = 0.7 if holding else 2.0
					"trash":
						need = 0.5
					"menu":
						need = 1.0
			else:
				if kind == "bell":
					need = 0.5
				elif kind == "menu":
					need = 0.6
		dw_need[i] = need
		if need > 0.0:
			var key := "%s%d" % [h["kind"], h["i"]]
			if dw_k[i] != key:
				dw_k[i] = key
				dw_t[i] = 0.0
			dw_t[i] += dt
			if dw_k[i] == "menu0":
				mp = maxf(mp, dw_t[i] / need)
			if dw_t[i] >= need:
				dw_t[i] = 0.0
				dw_k[i] = ""
				dwell_cool = 0.5
				if holding:
					_release(i)
				else:
					_grab(i)
		else:
			dw_k[i] = ""
			dw_t[i] = 0.0
	menu_cap.scale.y = 1.0 - 0.6 * clampf(mp, 0.0, 1.0)


func _update_dots() -> void:
	var eye := head.global_position
	for i in 2:
		var d := dots[i]
		var show := false
		if not menu_open:
			show = (ctrl_mode == 0 and live_h[i]) or (ctrl_mode == 1 and i == 0)
		d.visible = show
		if not show:
			continue
		var h: Dictionary = hov[i]
		var hv := not h.is_empty()
		var pos: Vector3 = (h["pos"] as Vector3) if hv else (hand_pos[i] - Vector3(0, 0.07, 0))
		d.global_position = pos
		var away := pos - eye
		if away.length() > 0.05 and absf(away.normalized().y) < 0.97:
			d.look_at(pos + away, Vector3.UP)
		d.scale = Vector3.ONE * clampf(away.length() / 0.8, 0.8, 1.5) * (1.3 if hv else 1.0)
		var holding := held[i] != null or held_sauce[i] >= 0
		var m := d.material_override as ShaderMaterial
		var ec := Color(0.3, 0.9, 1.0)
		if holding:
			ec = Color(1.0, 0.75, 0.2)
		elif hv:
			ec = Color(0.4, 1.0, 0.55)
		m.set_shader_parameter("c_edge", ec)
		m.set_shader_parameter("glow", 1.0 if hv else 0.0)
		m.set_shader_parameter("fill", (dw_t[i] / dw_need[i]) if (hv and dw_need[i] > 0.0) else 0.0)


# ---------- знак ОК и ходьба ----------
func _d2(a: Array, b: Array) -> float:
	return Vector2(float(a[0]) - float(b[0]), float(a[1]) - float(b[1])).length()


func _is_ok(lm: Array) -> bool:
	if lm.size() < 21:
		return false
	var palm := _d2(lm[0], lm[9])
	if palm < 0.001:
		return false
	# большой и указательный сомкнуты в кольцо
	if _d2(lm[4], lm[8]) / palm > 0.5:
		return false
	# остальные три пальца выпрямлены
	var ext := 0
	for k in [12, 16, 20]:
		if _d2(lm[k], lm[0]) / palm > 1.4:
			ext += 1
	return ext >= 2


func _blocked(p: Vector2) -> bool:
	if p.x < -1.2 or p.x > 1.2 or p.y < -1.1 or p.y > 1.0:
		return true
	for r in WALK_BLOCKS:
		if (r as Rect2).has_point(p):
			return true
	return false


func _update_move(dt: float) -> void:
	var want := Vector3.ZERO
	if started and not menu_open:
		var f := -head.global_transform.basis.z
		f.y = 0.0
		if f.length() > 0.05:
			f = f.normalized()
			var n := int(ok_on[0]) + int(ok_on[1])
			if n == 1:
				want += f
			elif n == 2:
				want -= f * 0.6
			var r := f.cross(Vector3.UP)
			if Input.is_key_pressed(KEY_W):
				want += f
			if Input.is_key_pressed(KEY_S):
				want -= f * 0.6
			if Input.is_key_pressed(KEY_D):
				want += r
			if Input.is_key_pressed(KEY_A):
				want -= r
	vel = vel.lerp(want * WALK_SPEED, clampf(dt * 6.0, 0.0, 1.0))
	var sp := vel.length()
	if sp > 0.01:
		var step := Vector2(vel.x, vel.z) * dt
		var cur := Vector2(head.position.x, head.position.z)
		if not _blocked(cur + step):
			cur += step
		elif not _blocked(Vector2(cur.x + step.x, cur.y)):
			cur.x += step.x
		elif not _blocked(Vector2(cur.x, cur.y + step.y)):
			cur.y += step.y
		head.position.x = cur.x
		head.position.z = cur.y
	# при ходьбе края экрана затемняются — меньше укачивает
	vig_t = lerpf(vig_t, clampf(sp / WALK_SPEED, 0.0, 1.0), clampf(dt * 5.0, 0.0, 1.0))
	for v in vigs:
		(v.material as ShaderMaterial).set_shader_parameter("tight", vig_t)


# ---------- скелет руки (21 сустав MediaPipe) ----------
func _build_skeleton() -> void:
	if skel_mat == null:
		skel_mat = StandardMaterial3D.new()
		skel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skel_mat.albedo_color = Color("3fe8ff")
		skel_mat.no_depth_test = true
		skel_mat.render_priority = 20
		skel_mat_fist = StandardMaterial3D.new()
		skel_mat_fist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skel_mat_fist.albedo_color = Color("ff9a2e")
		skel_mat_fist.no_depth_test = true
		skel_mat_fist.render_priority = 20
		skel_mat_ok = StandardMaterial3D.new()
		skel_mat_ok.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skel_mat_ok.albedo_color = Color("5dff8a")
		skel_mat_ok.no_depth_test = true
		skel_mat_ok.render_priority = 20
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	var js: Array[MeshInstance3D] = []
	for k in 21:
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		var r := 0.007
		if k == 0:
			r = 0.014
		elif k % 4 == 0:
			r = 0.0085
		sp.radius = r
		sp.height = r * 2.0
		sp.radial_segments = 8
		sp.rings = 4
		m.mesh = sp
		m.material_override = skel_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
		js.append(m)
	var bs: Array[MeshInstance3D] = []
	for k in BONES.size():
		var m2 := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0045
		cm.bottom_radius = 0.0045
		cm.height = 1.0
		cm.radial_segments = 6
		cm.rings = 1
		m2.mesh = cm
		m2.material_override = skel_mat
		m2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m2)
		bs.append(m2)
	skels.append(root)
	joints.append(js)
	bones.append(bs)
	var prev: Array = []
	for k in 21:
		prev.append(Vector3.ZERO)
	skel_prev.append(prev)


func _bone_basis(dir: Vector3) -> Basis:
	var axis := Vector3.UP.cross(dir)
	if axis.length() < 0.0001:
		return Basis() if dir.y > 0.0 else Basis(Vector3.RIGHT, PI)
	return Basis(axis.normalized(), acos(clampf(Vector3.UP.dot(dir), -1.0, 1.0)))


func _update_skeleton(i: int, base_local: Vector3, hd: Dictionary, state: int) -> void:
	var lm: Array = hd["lm"]
	if lm.size() < 21:
		return
	var scale_m := 0.085 / maxf(float(hd["s"]), 0.03)
	var px: float = lm[9][0]
	var py: float = lm[9][1]
	var pz: float = lm[9][2]
	var pts: Array[Vector3] = []
	var sp: Array = skel_prev[i]
	for k in 21:
		var off := Vector3((float(lm[k][0]) - px) * scale_m, -(float(lm[k][1]) - py) * scale_m, -(float(lm[k][2]) - pz) * scale_m)
		var lp := base_local + off
		if skel_init[i]:
			lp = (sp[k] as Vector3).lerp(lp, 0.55)
		sp[k] = lp
		var wp: Vector3 = head.global_transform * lp
		pts.append(wp)
		(joints[i][k] as Node3D).global_position = wp
	skel_init[i] = true
	for n in BONES.size():
		var a := pts[BONES[n][0]]
		var b := pts[BONES[n][1]]
		var ln := a.distance_to(b)
		var bn := bones[i][n] as Node3D
		if ln < 0.001:
			bn.visible = false
			continue
		bn.visible = true
		var bb := _bone_basis((b - a) / ln) * Basis.from_scale(Vector3(1, ln, 1))
		bn.global_transform = Transform3D(bb, (a + b) * 0.5)
	if state != skel_st[i]:
		skel_st[i] = state
		var mt := skel_mat if state == 0 else (skel_mat_fist if state == 1 else skel_mat_ok)
		for k in 21:
			(joints[i][k] as MeshInstance3D).material_override = mt
		for n in BONES.size():
			(bones[i][n] as MeshInstance3D).material_override = mt


func _hud_text() -> String:
	if ht != null:
		var st = JSON.parse_string(str(ht.getStatus()))
		if st is Dictionary:
			var er := str(st.get("err", ""))
			if er != "":
				return "Ошибка: " + er
			return "Камера: %s | Руки: %d | %d к/с" % [str(st.get("cam", "?")), int(st.get("hands", 0)), int(st.get("fps", 0))]
		return "Камера: нет данных"
	if not OS.has_feature("web"):
		return "Нет плагина трекинга: собери APK через GitHub Actions (android.yml)"
	var js = JavaScriptBridge.eval("JSON.stringify(window.dbg||{})")
	if typeof(js) != TYPE_STRING:
		return ""
	var d = JSON.parse_string(js)
	if not (d is Dictionary):
		return "Камера: нет данных"
	var err := str(d.get("err", ""))
	if err != "":
		return "Ошибка: " + err
	return "Камера: %s %s | Руки: %d | Гиро: %s | %d к/с" % [str(d.get("cam", "?")), str(d.get("vid", "")), int(d.get("hands", 0)), "ок" if d.get("ori", false) else "нет", int(d.get("fps", 0))]


func _grab(i: int) -> void:
	if held[i] != null or held_sauce[i] >= 0:
		return
	var h: Dictionary = hov[i]
	if h.is_empty():
		return
	match h["kind"]:
		"sauce":
			var k: int = h["i"]
			if not _sauce_taken(k):
				held_sauce[i] = k
				(sauces[k]["string"] as Node3D).visible = false
		"bin":
			var id: String = bins[h["i"]]["id"]
			held_id[i] = id
			held[i] = _make_item(id)
			add_child(held[i])
		"plate":
			if not stack.is_empty():
				held_id[i] = stack.pop_back()
				held[i] = stack_nodes.pop_back()
				stack_h -= float(ING[held_id[i]][2])
		"bell", "window":
			_ring()
		"menu":
			_menu_show("pause")


func _sauce_taken(k: int) -> bool:
	return held_sauce[0] == k or held_sauce[1] == k


func _release(i: int) -> void:
	if held_sauce[i] >= 0:
		var k := held_sauce[i]
		held_sauce[i] = -1
		(sauces[k]["node"] as Node3D).position = sauces[k]["rest"]
		(sauces[k]["string"] as Node3D).visible = true
		return
	var it := held[i]
	if it == null:
		return
	held[i] = null
	var h: Dictionary = hov[i]
	var p := hand_pos[i]
	var on_plate: bool = (not h.is_empty() and h["kind"] == "plate") or Vector2(p.x - PLATE.x, p.z - PLATE.z).length() < 0.18
	if on_plate:
		_push_stack(held_id[i], it)
	else:
		it.queue_free()


func _hint() -> String:
	if Vector2(head.position.x, head.position.z).length() > 0.45:
		return "Вернись к стойке: знак ОК — идти вперёд"
	if held[0] != null or held[1] != null:
		return "Неси к тарелке и разожми кулак"
	if stack.size() == 0:
		return "ТРЕНИНГ: посмотри на булку и сожми кулак"
	if stack != order:
		return "Собери бургер как на картинке"
	return "Готово! Кулак на звонок или протяни бургер в окно"


func _update_game(dt: float) -> void:
	if menu_open:
		return
	if not started:
		return
	bell_cd = maxf(0.0, bell_cd - dt)
	_update_dwell(dt)
	if menu_open:
		return
	if car != null:
		match car_state:
			"arriving":
				car.position.x = move_toward(car.position.x, 0.0, 4.0 * dt)
				car.position.y = absf(sin(Time.get_ticks_msec() * 0.012)) * 0.015
				if car.position.x == 0.0:
					car_state = "waiting"
					car.position.y = 0.0
			"leaving":
				car.position.x = move_toward(car.position.x, -7.0, 4.0 * dt)
				car.rotation_degrees.z = 0.0
				if car.position.x <= -7.0:
					car.queue_free()
					car = null
					if not over:
						_new_customer()
	if car_state == "waiting" and not over:
		if not tutorial:
			time_left -= dt
			if time_left <= 0.0:
				strikes += 1
				_leave()
		# нетерпеливый клиент: брови и дрожь
		var angry := (not tutorial) and time_left < 12.0
		var br: Array = car.get_meta("brows") if car != null else []
		if br.size() == 2:
			(br[0] as Node3D).rotation_degrees.z = -25.0 if angry else 0.0
			(br[1] as Node3D).rotation_degrees.z = 25.0 if angry else 0.0
		if angry and car != null:
			car.rotation_degrees.z = sin(Time.get_ticks_msec() * 0.04) * 0.6
	if over and car == null and not menu_open:
		_menu_show("over")
		return
	timer_lbl.text = "--" if (tutorial or over) else str(int(ceil(maxf(time_left, 0.0))))
	if over:
		status_lbl.text = "Игра окончена! Клиентов: %d" % served
	elif tutorial:
		status_lbl.text = _hint()
	else:
		status_lbl.text = "Счёт: %d" % score


# ---------- меню ----------
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_menu_toggle()


func _load_best() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		best = int(cf.get_value("s", "best", 0))
		ctrl_mode = int(cf.get_value("s", "ctrl", 0))


func _save_best() -> void:
	var cf := ConfigFile.new()
	cf.set_value("s", "best", best)
	cf.set_value("s", "ctrl", ctrl_mode)
	cf.save(SAVE_PATH)


func _ui_mat(top: Color, bot: Color, edge: Color, size: Vector2, radius: float, prio: int = 1, nodepth: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = dot_shader if nodepth else ui_shader
	m.render_priority = prio
	m.set_shader_parameter("c_top", top)
	m.set_shader_parameter("c_bot", bot)
	m.set_shader_parameter("c_edge", edge)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("radius", radius)
	return m


func _ui_quad(parent: Node, size: Vector2, pos: Vector3, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _ui_label(parent: Node, text: String, pos: Vector3, fsize: int, col: Color, bold: bool = false, left: bool = false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = fsize
	l.pixel_size = 0.001
	var c := Color(col.r * 1.45, col.g * 1.45, col.b * 1.45, 1.0)
	l.modulate = c
	if bold:
		l.outline_size = 6
		l.outline_modulate = c
	else:
		l.outline_size = 0
	l.render_priority = 6
	l.outline_render_priority = 5
	if left:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.position = pos
	parent.add_child(l)
	return l


func _build_menu() -> void:
	ui_shader = Shader.new()
	ui_shader.code = UI_CODE
	dot_shader = Shader.new()
	dot_shader.code = UI_CODE.replace("depth_draw_never", "depth_draw_never, depth_test_disabled")
	menu_root = Node3D.new()
	menu_root.visible = false
	add_child(menu_root)
	var psz := Vector2(0.95, 0.78)
	_ui_quad(menu_root, psz, Vector3.ZERO, _ui_mat(Color(0.17, 0.11, 0.10, 0.95), Color(0.07, 0.05, 0.07, 0.95), Color(1.0, 0.66, 0.2), psz, 0.06, 1))
	menu_dyn = Node3D.new()
	menu_root.add_child(menu_dyn)
	# вращающийся бургер над названием
	menu_burger = Node3D.new()
	menu_root.add_child(menu_burger)
	var y := 0.0
	for id in ["bun_b", "patty", "cheese", "salad", "tomato", "bun_t"]:
		var it := _make_item(id)
		var h: float = ING[id][2]
		it.position = Vector3(0, y + h / 2.0, 0)
		menu_burger.add_child(it)
		y += h
	menu_burger.position = Vector3(0, 0.17, 0.03)
	menu_burger.scale = Vector3.ONE * 1.1
	# курсоры: две руки и взгляд
	for i in 3:
		var csz := Vector2(0.034, 0.034) if i < 2 else Vector2(0.02, 0.02)
		var cc := Color(0.3, 0.9, 1.0, 0.9) if i < 2 else Color(1, 1, 1, 0.15)
		var ce := Color(0.3, 0.9, 1.0) if i < 2 else Color(1, 1, 1)
		var cm := _ui_mat(cc, cc, ce, csz, csz.x * 0.5, 8)
		cm.set_shader_parameter("edge_w", 0.003)
		var cur := _ui_quad(menu_root, csz, Vector3(0, 0, 0.012), cm)
		cur.visible = false
		menu_cur.append(cur)
	# точки-прицелы рук
	for i in 2:
		var dm := _ui_mat(Color(0.3, 0.9, 1.0, 0.16), Color(0.3, 0.9, 1.0, 0.16), Color(0.3, 0.9, 1.0), Vector2(0.05, 0.05), 0.025, 9, true)
		dm.set_shader_parameter("edge_w", 0.006)
		dm.set_shader_parameter("radial", 1.0)
		dm.set_shader_parameter("c_fill", Color(0.4, 1.0, 0.6, 0.85))
		dm.set_shader_parameter("boost", 1.7)
		var dq := _ui_quad(self, Vector2(0.05, 0.05), Vector3.ZERO, dm)
		dq.visible = false
		dots.append(dq)
	# кнопка МЕНЮ на стойке
	_cyl(self, 0.05, 0.016, Vector3(MENU_BTN.x, 1.008, MENU_BTN.z), Color("30363b"))
	menu_cap = _cyl(self, 0.034, 0.03, Vector3(MENU_BTN.x, 1.026, MENU_BTN.z), Color("ff7a2e"), -1.0, _mat(Color("ff7a2e"), 0, 0.3, 0.6, 0.0, 0.3, 0.25))
	var ml := Label3D.new()
	ml.text = "МЕНЮ"
	ml.font_size = 28
	ml.pixel_size = 0.0007
	ml.modulate = Color("e9eef2")
	ml.outline_size = 0
	ml.rotation_degrees = Vector3(-90, 0, 0)
	ml.position = Vector3(MENU_BTN.x, 1.0165, MENU_BTN.z + 0.075)
	add_child(ml)
	_menu_show("main")


func _menu_show(page: String) -> void:
	menu_open = true
	for i in 2:
		_release(i)
		fist[i] = false
	vel = Vector3.ZERO
	var f := -head.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.05:
		f = Vector3(0, 0, -1)
	f = f.normalized()
	var th := atan2(-f.x, -f.z)
	var pos := head.global_position + f * MENU_DIST
	pos.y = head.global_position.y + 0.03
	menu_root.global_transform = Transform3D(Basis(Vector3.UP, th).scaled(Vector3.ONE * MENU_SCALE), pos)
	menu_root.visible = true
	for n in stack_nodes:
		(n as Node3D).visible = false
	if page == "over":
		new_rec = score > best
		if new_rec:
			best = score
			_save_best()
	_menu_build(page)


func _menu_hide() -> void:
	menu_open = false
	menu_root.visible = false
	for n in stack_nodes:
		(n as Node3D).visible = true


func _menu_toggle() -> void:
	if menu_open:
		if menu_page == "pause":
			_menu_hide()
		elif menu_page == "help":
			_menu_act("back")
	elif started and not over:
		_menu_show("pause")


func _ctrl_label() -> String:
	return "УПРАВЛЕНИЕ: " + ("ТРЕКИНГ" if ctrl_mode == 0 else "ТОЧКА")


func _menu_button(label: String, act: String, y: float, primary: bool, w: float = 0.6, fsize: int = 46) -> void:
	var sz := Vector2(w, 0.085)
	var top := Color(0.22, 0.2, 0.26, 0.96)
	var bot := Color(0.14, 0.12, 0.18, 0.96)
	var edge := Color(0.55, 0.5, 0.62)
	var tc := Color("f1ece4")
	if primary:
		top = Color(1.0, 0.78, 0.22, 1.0)
		bot = Color(0.96, 0.52, 0.1, 1.0)
		edge = Color(1.0, 0.92, 0.55)
		tc = Color("2a1500")
	var mat := _ui_mat(top, bot, edge, sz, 0.03, 2)
	var node := _ui_quad(menu_dyn, sz, Vector3(0, y, 0.004), mat)
	_ui_label(node, label, Vector3(0, 0, 0.003), fsize, tc, true)
	menu_btns.append({"rect": Rect2(Vector2(-w * 0.5, y - 0.0425), sz), "node": node, "mat": mat, "act": act, "g": 0.0, "y": y})


func _menu_build(page: String) -> void:
	menu_page = page
	menu_t = 0.0
	menu_dwell = 0.0
	menu_dwell_k = -1
	for c in menu_dyn.get_children():
		c.queue_free()
	menu_btns.clear()
	menu_burger.visible = (page == "main" or page == "pause")
	var gold := Color("ffd24a")
	var soft := Color("c9bfb2")
	var line_mat := _ui_mat(Color(1.0, 0.7, 0.2, 1.0), Color(1.0, 0.45, 0.15, 1.0), Color(1.0, 0.7, 0.2), Vector2(0.34, 0.006), 0.003, 2)
	match page:
		"main":
			_ui_label(menu_dyn, "БУРГЕРНАЯ VR", Vector3(0, 0.08, 0.01), 96, gold, true)
			_ui_quad(menu_dyn, Vector2(0.34, 0.006), Vector3(0, 0.018, 0.006), line_mat)
			var sub := "Рекорд: %d" % best if best > 0 else "собери заказ своими руками"
			_ui_label(menu_dyn, sub, Vector3(0, -0.02, 0.01), 34, soft)
			_menu_button("ИГРАТЬ", "play", -0.085, true)
			_menu_button("КАК ИГРАТЬ", "help", -0.185, false)
			_menu_button(_ctrl_label(), "ctrl", -0.285, false, 0.6, 32)
			var foot := "Наведи руку и сожми кулак — или смотри на кнопку"
			if OS.has_feature("web") and not touched_once:
				foot = "Коснись экрана — включится камера и гироскоп"
			_ui_label(menu_dyn, foot, Vector3(0, -0.362, 0.01), 20, soft)
		"pause":
			_ui_label(menu_dyn, "ПАУЗА", Vector3(0, 0.08, 0.01), 96, gold, true)
			_ui_quad(menu_dyn, Vector2(0.34, 0.006), Vector3(0, 0.018, 0.006), line_mat)
			_menu_button("ПРОДОЛЖИТЬ", "resume", -0.03, true)
			_menu_button("ЗАНОВО", "new", -0.13, false)
			_menu_button("КАК ИГРАТЬ", "help", -0.23, false)
			_menu_button(_ctrl_label(), "ctrl", -0.33, false, 0.6, 32)
		"help":
			_ui_label(menu_dyn, "КАК ИГРАТЬ", Vector3(0, 0.315, 0.01), 70, gold, true)
			var body := "Посмотри на продукт (или наведи точку) и сожми кулак — он прилетит в руку.\nНад тарелкой разожми кулак — положить.\nСобери бургер как на доске заказа.\nГотов: кулак на звонок или протяни в окно.\nЗнак ОК (кольцо из пальцев) — идти вперёд,\nобеими руками — назад.\nРежим ТОЧКА: смотри на продукт около секунды —\nвзять, на тарелку — положить, на звонок — отдать.\n3 ошибки — игра окончена."
			_ui_label(menu_dyn, body, Vector3(0, 0.1, 0.01), 26, Color("efe9df"), false, true)
			_menu_button("НАЗАД", "back", -0.27, true, 0.46)
		"over":
			_ui_label(menu_dyn, "ИГРА ОКОНЧЕНА", Vector3(0, 0.29, 0.01), 70, Color("ff6e5a"), true)
			if new_rec and score > 0:
				_ui_label(menu_dyn, "НОВЫЙ РЕКОРД!", Vector3(0, 0.2, 0.01), 38, Color("5dff8a"), true)
			_ui_label(menu_dyn, "Счёт: %d" % score, Vector3(0, 0.1, 0.01), 90, gold, true)
			_ui_label(menu_dyn, "Клиентов: %d     Рекорд: %d" % [served, best], Vector3(0, 0.0, 0.01), 34, soft)
			_menu_button("ЕЩЁ РАЗ", "new", -0.1, true)
			_menu_button("В МЕНЮ", "home", -0.205, false)
		_:
			pass


func _menu_act(act: String) -> void:
	match act:
		"play":
			if over:
				_menu_new_game()
			else:
				started = true
				_menu_hide()
		"new":
			_menu_new_game()
		"resume":
			_menu_hide()
		"help":
			menu_back = menu_page
			_menu_build("help")
		"back":
			_menu_build(menu_back)
		"home":
			_menu_build("main")
		"ctrl":
			ctrl_mode = 1 - ctrl_mode
			_save_best()
			for k in 2:
				_release(k)
				fist[k] = false
				fstate[k] = false
			_menu_build(menu_page)


func _menu_new_game() -> void:
	_clear_plate()
	if car != null:
		car.queue_free()
		car = null
	car_state = "none"
	_restart()
	started = true
	_menu_hide()


func _menu_ray(inv: Transform3D, o: Vector3, d: Vector3) -> Variant:
	var lo := inv * o
	var ld := inv.basis * d
	if ld.z > -0.0001:
		return null
	var t := -lo.z / ld.z
	var p := lo + ld * t
	return Vector2(p.x, p.y)


func _menu_pick(p: Vector2) -> int:
	for k in menu_btns.size():
		if (menu_btns[k]["rect"] as Rect2).grow(0.008).has_point(p):
			return k
	return -1


func _menu_click(i: int) -> void:
	if menu_t < 0.35:
		return
	var k := menu_hover[i]
	if k < 0:
		k = menu_hover[2]
	if k >= 0 and k < menu_btns.size():
		_menu_act(menu_btns[k]["act"])


func _menu_touch(pn: Vector2) -> void:
	if menu_t < 0.35:
		return
	var lv := Vector3((pn.x - 0.5) * 1.5, 0.2 - pn.y * 0.95, -0.6)
	var eye := head.global_position
	var wp := head.global_transform * lv
	var inv := menu_root.global_transform.affine_inverse()
	var p = _menu_ray(inv, eye, (wp - eye).normalized())
	var k := -1
	if p != null:
		k = _menu_pick(p)
	if k < 0:
		k = menu_hover[2]
	if k >= 0 and k < menu_btns.size():
		_menu_act(menu_btns[k]["act"])


func _menu_update(dt: float) -> void:
	if not menu_open:
		return
	menu_t += dt
	var inv := menu_root.global_transform.affine_inverse()
	var eye := head.global_position
	for i in 3:
		var on := true
		var dir := Vector3.ZERO
		if i == 2:
			dir = -head.global_transform.basis.z
		else:
			on = hand_on[i]
			dir = hand_dir[i]
		var p = null
		if on and dir.length() > 0.01:
			p = _menu_ray(inv, eye, dir.normalized())
		menu_hover[i] = -1
		var cur := menu_cur[i]
		if p == null or absf(p.x) > 0.6 or absf(p.y) > 0.5:
			cur.visible = false
		else:
			cur.visible = true
			cur.position = Vector3(p.x, p.y, 0.012)
			menu_hover[i] = _menu_pick(p)
	# выбор взглядом: смотри на кнопку, пока не заполнится полоса
	var hand_h := menu_hover[0] >= 0 or menu_hover[1] >= 0
	var gk := menu_hover[2]
	if gk >= 0 and not hand_h and menu_t > 0.6:
		if gk != menu_dwell_k:
			menu_dwell_k = gk
			menu_dwell = 0.0
		menu_dwell += dt
		if menu_dwell >= DWELL:
			menu_dwell = 0.0
			menu_dwell_k = -1
			_menu_act(menu_btns[gk]["act"])
			return
	else:
		menu_dwell_k = -1
		menu_dwell = 0.0
	for k in menu_btns.size():
		var b: Dictionary = menu_btns[k]
		var hv: bool = menu_hover[0] == k or menu_hover[1] == k or menu_hover[2] == k
		b["g"] = move_toward(float(b["g"]), 1.0 if hv else 0.0, dt * 8.0)
		var m: ShaderMaterial = b["mat"]
		m.set_shader_parameter("glow", b["g"])
		m.set_shader_parameter("fill", (menu_dwell / DWELL) if (menu_dwell_k == k) else 0.0)
		var nd: Node3D = b["node"]
		nd.scale = Vector3.ONE * (1.0 + 0.05 * float(b["g"]))
		nd.position.z = 0.004 + 0.01 * float(b["g"])
	if menu_burger.visible:
		menu_burger.rotation.y += dt * 0.9
		menu_burger.position.y = 0.17 + sin(menu_t * 2.0) * 0.006
