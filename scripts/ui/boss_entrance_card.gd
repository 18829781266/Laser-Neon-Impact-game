extends CanvasLayer
class_name BossEntranceCard
## Boss 登场立绘卡全屏演出：WARNING 横幅结束后展示对应 Boss 的登场卡，
## 淡入 + 轻微推镜，停留后淡出；任意键/点击可跳过，结束后发 card_finished 由舞台生成 Boss。
## 卡图缺失时 play_card 返回 false，舞台直接生成 Boss（不卡流程）。

signal card_finished

const CARD_PATHS: Dictionary = {
	"B01": "res://assets/ui/boss_cards/boss_card_b01_s03_ares01.jpg",
	"B02": "res://assets/ui/boss_cards/boss_card_b02_s06_titan09.jpg",
	"B03": "res://assets/ui/boss_cards/boss_card_b03_s10_valkyrie07.jpg",
	"B04": "res://assets/ui/boss_cards/boss_card_b04_s15_arcadiax.jpg",
	"B05": "res://assets/ui/boss_cards/boss_card_b05_s18_kagerozero.jpg",
	"B06": "res://assets/ui/boss_cards/boss_card_b06_s20_chronosiv.jpg",
	"B07": "res://assets/ui/boss_cards/boss_card_b07_s23_surtr08.jpg",
	"B08": "res://assets/ui/boss_cards/boss_card_b08_s25_ouroboros.jpg",
}

const FADE_IN: float = 0.35
const FADE_OUT: float = 0.35
const SKIP_UNLOCK: float = 0.4

var _dim: ColorRect
var _card: TextureRect
var _hint: Label
var _active: bool = false
var _elapsed: float = 0.0
var _duration: float = 2.6
var _skipping: bool = false

static func has_card(boss_id: String) -> bool:
	return CARD_PATHS.has(boss_id) and ResourceLoader.exists(str(CARD_PATHS[boss_id]))

func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.02, 1.0)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_card = TextureRect.new()
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)

	_hint = Label.new()
	_hint.text = "任意键跳过 ▸"
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.85))
	_hint.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.position = Vector2(-170.0, -48.0)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)

func play_card(boss_id: String, duration: float = 2.6) -> bool:
	if not has_card(boss_id):
		return false
	var tex := load(str(CARD_PATHS[boss_id])) as Texture2D
	if tex == null:
		return false
	_card.texture = tex
	_duration = maxf(FADE_IN + FADE_OUT + 0.3, duration)
	_elapsed = 0.0
	_skipping = false
	_active = true
	visible = true
	_apply_frame()
	return true

func _input(event: InputEvent) -> void:
	if not _active:
		return
	var pressed_key := event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo
	var pressed_mouse := event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	var pressed_pad := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed
	var pressed_touch := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if not (pressed_key or pressed_mouse or pressed_pad or pressed_touch):
		return
	# 演出期间吞掉输入，避免 Esc 打开暂停菜单或攻击键在 Boss 生成瞬间误触发
	get_viewport().set_input_as_handled()
	if _skipping or _elapsed < SKIP_UNLOCK:
		return
	_skipping = true
	# 跳到淡出段，保留短暂收尾而不是硬切
	_elapsed = maxf(_elapsed, _duration - FADE_OUT)

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_apply_frame()
	if _elapsed >= _duration:
		_active = false
		visible = false
		card_finished.emit()

func _apply_frame() -> void:
	var t := _elapsed
	var alpha := 1.0
	var scale_v := 1.0
	if t < FADE_IN:
		var u := clampf(t / FADE_IN, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 3.0)
		alpha = e
		scale_v = lerpf(1.05, 1.0, e)
	elif t >= _duration - FADE_OUT:
		var u := clampf((t - (_duration - FADE_OUT)) / FADE_OUT, 0.0, 1.0)
		alpha = 1.0 - u * u
		scale_v = lerpf(1.0, 0.99, u)
	else:
		# 停留期极慢推镜，避免静止图发呆
		var hold_u := clampf((t - FADE_IN) / maxf(0.01, _duration - FADE_IN - FADE_OUT), 0.0, 1.0)
		scale_v = lerpf(1.0, 1.015, hold_u)
	_dim.modulate.a = alpha
	_card.modulate.a = alpha
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2(scale_v, scale_v)
	_hint.modulate.a = alpha * clampf((t - 0.8) / 0.4, 0.0, 1.0)
