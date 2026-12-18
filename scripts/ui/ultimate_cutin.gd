extends CanvasLayer
class_name UltimateCutIn
## 左下角大尺寸手绘描边风觉醒大招立绘过场 (热血漫手绘贴纸双层描边 + 钢笔速写爆发底衬)
## - 位于屏幕左下角 (600x430)，立绘饱满醒目且绝不遮挡中右主战场视野
## - 搭载 handdrawn_cutin.gdshader：米白手绘卡纸粗描边 + 浓墨手绘外轮廓 + 内部钢笔线稿与暗部排线质感!

signal cutin_finished(char_id: String)

const TEX_RYAN_CUTIN := preload("res://assets/ui/ryan_cutin.png")
const TEX_HOSHINO_CUTIN := preload("res://assets/ui/hoshino_cutin.png")
const SHADER_HANDDRAWN := preload("res://assets/shaders/handdrawn_cutin.gdshader")

const POD_W: float = 620.0
const POD_H: float = 460.0
const POD_TARGET_POS := Vector2(0.0, 720.0 - POD_H)

var _pod_root: HandDrawnCornerPod
var _portrait_rect: TextureRect
var _caption_bar: HandDrawnCaptionBar
var _shader_mat: ShaderMaterial
var _quote_lbl: Label
var _skill_lbl: Label
var _active_char: String = "ryan"
var _tween: Tween = null

func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _build_ui() -> void:
	_pod_root = HandDrawnCornerPod.new()
	_pod_root.position = Vector2(-POD_W, 720.0)
	_pod_root.size = Vector2(POD_W, POD_H)
	_pod_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pod_root)

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = SHADER_HANDDRAWN

	# 大尺寸左下角觉醒半身立绘 (带手绘双层白纸+浓墨描边，严格按原图比例贴齐左下出血位，顶部完整展现马尾与发梢!)
	_portrait_rect = TextureRect.new()
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait_rect.position = Vector2(-14.0, 76.0)
	_portrait_rect.size = Vector2(590.0, 396.0)
	_portrait_rect.pivot_offset = Vector2(180.0, 360.0)
	_portrait_rect.material = _shader_mat
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pod_root.add_child(_portrait_rect)

	# 位于立绘下沿前方的手绘墨刷台词底衬条
	_caption_bar = HandDrawnCaptionBar.new()
	_caption_bar.position = Vector2.ZERO
	_caption_bar.size = Vector2(POD_W, POD_H)
	_caption_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pod_root.add_child(_caption_bar)

	# 手绘漫画风双层描边爆发台词条 (紧贴左下角斜向扬起)
	var text_holder := Node2D.new()
	text_holder.position = Vector2(22.0, POD_H - 80.0)
	text_holder.rotation = -0.055
	_pod_root.add_child(text_holder)

	_quote_lbl = Label.new()
	_quote_lbl.position = Vector2(0.0, 0.0)
	_quote_lbl.size = Vector2(520.0, 44.0)
	_quote_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quote_lbl.add_theme_font_size_override("font_size", 32)
	_quote_lbl.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94, 1.0))
	_quote_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.11, 1.0))
	_quote_lbl.add_theme_constant_override("outline_size", 11)
	text_holder.add_child(_quote_lbl)

	_skill_lbl = Label.new()
	_skill_lbl.position = Vector2(6.0, 40.0)
	_skill_lbl.size = Vector2(500.0, 26.0)
	_skill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_lbl.add_theme_font_size_override("font_size", 15)
	_skill_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.10, 1.0))
	_skill_lbl.add_theme_constant_override("outline_size", 7)
	text_holder.add_child(_skill_lbl)

func play_cutin(char_id: String) -> void:
	_active_char = char_id
	if _tween and _tween.is_valid():
		_tween.kill()

	var target_w: float = 590.0
	if char_id == "ryan":
		_portrait_rect.texture = TEX_RYAN_CUTIN
		target_w = 605.0
		_pod_root.accent_col = Color(0.32, 0.66, 1.0, 0.96)
		_pod_root.sub_col = Color(0.66, 0.28, 1.0, 0.94)
		_shader_mat.set_shader_parameter("accent_rim_col", Color(0.35, 0.72, 1.0, 1.0))
		_quote_lbl.text = "「 沉入深渊吧！！ 」"
		_skill_lbl.text = "ABYSSAL LEVIATHAN // 深渊冥鲸破浪吞噬"
		_skill_lbl.add_theme_color_override("font_color", Color(0.62, 0.88, 1.0, 1.0))
	else:
		_portrait_rect.texture = TEX_HOSHINO_CUTIN
		target_w = 590.0
		_pod_root.accent_col = Color(0.06, 0.95, 1.0, 0.96)
		_pod_root.sub_col = Color(1.0, 0.22, 0.60, 0.94)
		_shader_mat.set_shader_parameter("accent_rim_col", Color(1.0, 0.28, 0.66, 1.0))
		_quote_lbl.text = "「 远古粒子炮！！ 」"
		_skill_lbl.text = "ANCIENT TRIGGER // 超重型粒子炮轰击"
		_skill_lbl.add_theme_color_override("font_color", Color(0.25, 0.98, 1.0, 1.0))

	var tex_w: float = maxf(1.0, float(_portrait_rect.texture.get_width()))
	var tex_h: float = maxf(1.0, float(_portrait_rect.texture.get_height()))
	var rect_h: float = target_w * (tex_h / tex_w)
	_portrait_rect.size = Vector2(target_w, rect_h)
	# 左缘 (-14px) 与底缘 (POD_H + 12px) 紧贴屏幕左下出血位，顶部完全敞开无任何裁切!
	_portrait_rect.position = Vector2(-14.0, POD_H + 12.0 - rect_h)
	_portrait_rect.pivot_offset = Vector2(120.0, rect_h - 32.0)

	_caption_bar.sub_col = _pod_root.sub_col
	_caption_bar.queue_redraw()
	_pod_root.queue_redraw()
	visible = true
	# 从屏幕左下角外侧斜向上爆发冲出!
	_pod_root.position = Vector2(-220.0, 720.0 - POD_H + 145.0)
	_pod_root.modulate.a = 1.0
	_portrait_rect.scale = Vector2(1.14, 1.14)
	_portrait_rect.rotation = -0.04

	# 雷恩鲸鱼大招仅使用用户提供的完整音轨；星野保留原觉醒触发音。
	if char_id != "ryan":
		AudioSynth.play_sfx("ult_trigger", 0.98, 1.04, -1.0)

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_pod_root, "position", POD_TARGET_POS, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_portrait_rect, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_portrait_rect, "rotation", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_tween.tween_callback(func() -> void:
		GameManager.is_ult_active = false
		cutin_finished.emit(_active_char)
	).set_delay(0.15)

	_tween.tween_property(_pod_root, "position", Vector2(-320.0, 720.0 - POD_H + 120.0), 0.22).set_delay(1.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_property(_pod_root, "modulate:a", 0.0, 0.18).set_delay(1.18)
	_tween.chain().tween_callback(func() -> void:
		visible = false
	)


# =========================================================================
# 左下角热血手绘漫画锯齿爆发框 + 浓墨白边刷痕底衬
# =========================================================================
class HandDrawnCornerPod extends Control:
	var accent_col: Color = Color(0.06, 0.95, 1.0, 0.96)
	var sub_col: Color = Color(1.0, 0.22, 0.60, 0.94)
	var _t: float = 0.0

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_t += delta * 18.0
			queue_redraw()

	func _draw() -> void:
		var h: float = size.y
		var ink := Color(0.05, 0.03, 0.10, 0.96)
		var paper := Color(0.99, 0.98, 0.93, 0.96)

		# 左下角斜向锯齿手绘漫画爆发底板 (外衬浓墨边 + 米白手绘内框 + 深色墨底)
		var wedge := PackedVector2Array([
			Vector2(0.0, h - 255.0),
			Vector2(148.0, h - 278.0),
			Vector2(132.0, h - 242.0),
			Vector2(342.0, h - 238.0),
			Vector2(305.0, h - 194.0),
			Vector2(495.0, h - 142.0),
			Vector2(438.0, h - 88.0),
			Vector2(546.0, h),
			Vector2(0.0, h),
		])
		var closed := wedge.duplicate()
		closed.append(wedge[0])

		draw_colored_polygon(wedge, Color(0.06, 0.07, 0.16, 0.90))
		draw_polyline(closed, ink, 11.0, true)
		draw_polyline(closed, paper, 4.5, true)
		draw_polyline(closed, accent_col, 1.8, true)

		# 从左下角向外放射的手绘漫画集中线 (Action Speed Spikes)
		var origin := Vector2(85.0, h - 42.0)
		for i in range(11):
			var ang: float = lerpf(-1.38, -0.14, float(i) / 10.0) + sin(_t + float(i) * 2.1) * 0.015
			var r0: float = 95.0 + float((i * 23) % 45)
			var r1: float = 290.0 + float((i * 41) % 130)
			var p0 := origin + Vector2.from_angle(ang) * r0
			var p1 := origin + Vector2.from_angle(ang) * r1
			var spike_col := paper if i % 3 == 0 else (accent_col if i % 2 == 0 else sub_col)
			draw_line(p0, p1, Color(ink.r, ink.g, ink.b, 0.75), 5.0, true)
			draw_line(p0, p1, Color(spike_col.r, spike_col.g, spike_col.b, 0.85), 2.2, true)

# =========================================================================
# 立绘前景手绘墨刷台词底衬条 (位于立绘底部前侧、必杀台词后侧)
# =========================================================================
class HandDrawnCaptionBar extends Control:
	var sub_col: Color = Color(1.0, 0.22, 0.60, 0.94)

	func _draw() -> void:
		var h: float = size.y
		var paper := Color(0.99, 0.98, 0.93, 0.96)
		var brush_bar := PackedVector2Array([
			Vector2(0.0, h - 86.0),
			Vector2(488.0, h - 108.0),
			Vector2(462.0, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(brush_bar, Color(0.04, 0.03, 0.09, 0.88))
		draw_line(Vector2(0.0, h - 86.0), Vector2(488.0, h - 108.0), paper, 3.0, true)
		draw_line(Vector2(0.0, h - 82.0), Vector2(484.0, h - 104.0), sub_col, 2.2, true)
