extends Node3D
## TIDAL LANTERN GP — an original kart racer in a flooded festival town.
## 12 lantern karts, 4 canal tracks, 9 festival items, 3 laps, 8 rival captains,
## drift boost, slipstream, festival gates, minimap, position tower, podium.
## Everything is procedural: track splines, town, karts, items, sound, fireworks.

const ROAD_HALF := 7.0
const SAMPLES := 480
const TOTAL_LAPS := 3
const RACER_COUNT := 12
# One canonical best lap for every staged shot: HUD and finish panel both
# read best_lap, and every pose seeds it from this single value so no two
# screenshots can contradict each other (lap 1 = 41.87 in all poses).
const SHOT_BEST_LAP := 41.87

const ITEM_NAMES := ["Ember Boost", "Paper Shield", "Ink Slick", "Firework Rocket",
	"Coin Magnet", "Golden Star", "Lantern Bomb", "Crane Wings", "Slow Bell"]
const ITEM_ICONS := ["BOOST", "SHIELD", "INK", "ROCKET", "MAGNET", "STAR", "BOMB", "WINGS", "BELL"]
const SHORT_NAMES := ["You", "Mira", "Bodo", "Sister", "Tam", "Pippa", "Baron", "Nia", "Rudder", "Kiko", "Monsoon", "Lantern"]
const CAPTAINS := ["You", "Mira the Ferryman", "Captain Bodo", "Sister Lampion",
	"Old Tam the Netter", "Pippa Splash", "Baron Backwater", "Nia Nightmarket",
	"Uncle Rudder", "Kiko Kite", "Madame Monsoon", "Little Lantern"]
const ITEM_COLORS := [Color(0.35, 0.9, 1.0), Color(0.55, 0.75, 1.0), Color(0.25, 0.25, 0.45),
	Color(1.0, 0.45, 0.25), Color(1.0, 0.8, 0.25), Color(1.0, 0.85, 0.3),
	Color(1.0, 0.6, 0.25), Color(0.9, 0.95, 1.0), Color(0.7, 0.55, 0.95)]
const KART_COLORS := [Color(0.95, 0.35, 0.18), Color(0.15, 0.65, 0.85), Color(0.98, 0.75, 0.2),
	Color(0.45, 0.85, 0.4), Color(0.85, 0.4, 0.85), Color(0.95, 0.55, 0.75),
	Color(0.3, 0.35, 0.9), Color(0.9, 0.9, 0.92), Color(0.55, 0.35, 0.2),
	Color(0.2, 0.85, 0.75), Color(0.65, 0.25, 0.55), Color(0.98, 0.85, 0.45)]

var rng := RandomNumberGenerator.new()
var track_index := 0
var difficulty := 1  # 0 gentle, 1 festival, 2 monsoon
var ctrl: Array[Vector3] = []
var samples: Array[Vector3] = []
var tangents: Array[Vector3] = []
var cumlen: Array[float] = []
var track_len := 1.0
var track_name := ""
var state := "menu"  # menu, countdown, race, finished
var race_time := 0.0
var countdown_t := 0.0
var countdown_beep := 4
var racers: Array[Dictionary] = []
var item_boxes: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var slicks: Array[Dictionary] = []
var rockets: Array[Dictionary] = []
var world: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var hud: CanvasLayer
var lbl_pos: Label
var lbl_lap: Label
var lbl_time: Label
var lbl_item: Label
var lbl_speed: Label
var lbl_tower: Label
var lbl_center: Label
var lbl_msg: Label
var lbl_title: Label
var lbl_subtitle: Label
var tower_bg: ColorRect
var item_panel: ColorRect
var item_icon: Control
var hud_panels: Array[ColorRect] = []
var cover_scrim: ColorRect
var cover_logo: Control
var cover_rule: ColorRect
var msg_panel: ColorRect
var msg_rim: ColorRect
var finish_scrim: ColorRect
var finish_panel: PanelContainer
var finish_title: Label
var finish_subtitle: Label
var finish_results_l: Label
var finish_results_r: Label
var podium_view: Control
var blob_mat: StandardMaterial3D
var blob_core_mat: StandardMaterial3D
var water_mat: StandardMaterial3D
var skid_mat: StandardMaterial3D
var skid_marks: Array[MeshInstance3D] = []
var minimap: Control
var menu_panel: PanelContainer
var msg_t := 0.0
var shake := 0.0
var shot_mode := ""
var shot_out := ""
var frames := 0
var simtest := false
var audio_players: Array[AudioStreamPlayer] = []
var audio_idx := 0
var fireworks_t := 0.0
var player_coins := 0
var best_lap := -1.0
var lap_start := 0.0
var wrong_way := false

class ItemIcon:
	extends Control
	var item := -1
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		# Rounded dark slot with a gold rim: the glyph sits in a real slot,
		# never a bare colour square.
		draw_circle(c, r, Color(0.05, 0.12, 0.2, 0.95))
		draw_arc(c, r - 1.5, 0, TAU, 40, Color(1, 0.72, 0.35), 3.0)
		if item < 0:
			draw_line(c + Vector2(-r * 0.45, 0), c + Vector2(r * 0.45, 0),
				Color(0.6, 0.7, 0.8), 5.0)
			return
		var col: Color = ITEM_COLORS[item]
		match item:
			0:  # Ember Boost: flame teardrop + inner core
				var flame := PackedVector2Array()
				for i in 17:
					var a := TAU * float(i) / 16.0
					var rr := r * (0.72 - 0.34 * maxf(sin(a), 0.0))
					flame.append(c + Vector2(cos(a) * rr * 0.72, sin(a) * rr - r * 0.08))
				draw_colored_polygon(flame, Color(1, 0.5, 0.18))
				draw_circle(c + Vector2(0, r * 0.22), r * 0.3, Color(1, 0.85, 0.35))
			1:  # Paper Shield: shield outline
				var sh := PackedVector2Array([c + Vector2(-r*0.55, -r*0.6),
					c + Vector2(r*0.55, -r*0.6), c + Vector2(r*0.55, r*0.05),
					c + Vector2(0, r*0.72), c + Vector2(-r*0.55, r*0.05)])
				draw_colored_polygon(sh, col)
				draw_circle(c + Vector2(0, -r*0.08), r*0.2, Color(0.9, 0.97, 1))
			2:  # Ink Slick: droplet
				draw_circle(c + Vector2(0, r*0.18), r*0.48, Color(0.16, 0.16, 0.4))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r*0.34, r*0.05),
					c + Vector2(r*0.34, r*0.05), c + Vector2(0, -r*0.75)]),
					Color(0.16, 0.16, 0.4))
				draw_circle(c + Vector2(-r*0.16, r*0.1), r*0.12, Color(0.75, 0.85, 1))
			3:  # Firework Rocket: body, nose, fins, spark trail
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r*0.8),
					c + Vector2(r*0.34, -r*0.25), c + Vector2(-r*0.34, -r*0.25)]),
					Color(1, 0.82, 0.3))
				draw_rect(Rect2(c + Vector2(-r*0.34, -r*0.28), Vector2(r*0.68, r*0.72)), col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r*0.34, r*0.1),
					c + Vector2(-r*0.66, r*0.55), c + Vector2(-r*0.34, r*0.45)]),
					Color(0.85, 0.25, 0.18))
				draw_colored_polygon(PackedVector2Array([c + Vector2(r*0.34, r*0.1),
					c + Vector2(r*0.66, r*0.55), c + Vector2(r*0.34, r*0.45)]),
					Color(0.85, 0.25, 0.18))
				draw_circle(c + Vector2(0, -r*0.02), r*0.15, Color(0.9, 0.97, 1))
				for k in 3:
					draw_circle(c + Vector2((float(k) - 1.0) * r * 0.22, r * (0.58 + 0.14 * float(k % 2))),
						r * 0.09, Color(1, 0.75, 0.3))
			4:  # Coin Magnet: horseshoe
				draw_arc(c + Vector2(0, -r*0.1), r*0.52, PI, TAU, 28, Color(0.9, 0.25, 0.2), r*0.34)
				draw_rect(Rect2(c + Vector2(-r*0.69, -r*0.12), Vector2(r*0.34, r*0.62)), Color(0.9, 0.25, 0.2))
				draw_rect(Rect2(c + Vector2(r*0.35, -r*0.12), Vector2(r*0.34, r*0.62)), Color(0.9, 0.25, 0.2))
				draw_rect(Rect2(c + Vector2(-r*0.69, r*0.32), Vector2(r*0.34, r*0.2)), Color(0.92, 0.94, 0.96))
				draw_rect(Rect2(c + Vector2(r*0.35, r*0.32), Vector2(r*0.34, r*0.2)), Color(0.92, 0.94, 0.96))
			5:  # Golden Star: five-point star
				var star := PackedVector2Array()
				for i in 11:
					var a := -PI / 2.0 + PI * float(i) / 5.0
					var rr := r * (0.78 if i % 2 == 0 else 0.34)
					star.append(c + Vector2(cos(a), sin(a)) * rr)
				draw_colored_polygon(star, Color(1, 0.82, 0.25))
				draw_circle(c, r*0.14, Color(1, 0.95, 0.6))
			6:  # Lantern Bomb: round bomb + lit fuse
				draw_circle(c + Vector2(0, r*0.16), r*0.55, Color(0.14, 0.14, 0.2))
				draw_arc(c + Vector2(0, r*0.16), r*0.55, PI * 0.9, PI * 1.7, 20,
					Color(0.85, 0.9, 1), 4.0)
				draw_line(c + Vector2(0, -r*0.38), c + Vector2(r*0.3, -r*0.68),
					Color(0.8, 0.6, 0.35), 5.0)
				draw_circle(c + Vector2(r*0.36, -r*0.72), r*0.13, Color(1, 0.7, 0.25))
			7:  # Crane Wings: two swept wings
				for side in [-1.0, 1.0]:
					var wing := PackedVector2Array([c + Vector2(side * r * 0.08, r * 0.3),
						c + Vector2(side * r * 0.85, -r * 0.55),
						c + Vector2(side * r * 0.78, -r * 0.05),
						c + Vector2(side * r * 0.42, r * 0.05),
						c + Vector2(side * r * 0.6, r * 0.38)])
					draw_colored_polygon(wing, Color(0.93, 0.97, 1))
			8:  # Slow Bell: bell + clapper
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r*0.5, r*0.35),
					c + Vector2(-r*0.34, -r*0.45), c + Vector2(r*0.34, -r*0.45),
					c + Vector2(r*0.5, r*0.35)]), col)
				draw_rect(Rect2(c + Vector2(-r*0.58, r*0.32), Vector2(r*1.16, r*0.16)),
					Color(0.55, 0.4, 0.85))
				draw_circle(c + Vector2(0, r*0.62), r*0.14, Color(1, 0.85, 0.4))
				draw_circle(c + Vector2(0, -r*0.58), r*0.13, Color(0.85, 0.75, 1))


class PodiumView:
	# Three-step podium for the finish screen: 2nd / 1st / 3rd blocks, each
	# carrying that captain's kart in profile (kart colour, driver helmet,
	# lit stern lantern) with the captain's name above the lantern.
	extends Control
	var names: Array[String] = ["", "", ""]
	var kart_colors: Array[Color] = [Color(0.9, 0.9, 0.92), Color(0.95, 0.35, 0.18),
		Color(0.2, 0.85, 0.75)]
	var block_colors: Array[Color] = [Color(0.78, 0.82, 0.88), Color(1.0, 0.78, 0.28),
		Color(0.85, 0.55, 0.32)]
	var heights: Array[float] = [52.0, 84.0, 40.0]
	var ranks: Array[String] = ["2", "1", "3"]
	func _draw_kart(cx: float, ground: float, col: Color) -> void:
		# Side profile facing right, wheels resting on the block top.
		var dark := Color(0.08, 0.1, 0.16)
		# Soft contact shadow so the kart sits on the block, not over it.
		draw_set_transform(Vector2(cx, ground - 1.0), 0.0, Vector2(1.0, 0.12))
		draw_circle(Vector2.ZERO, 52.0, Color(0, 0, 0, 0.18))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Stern lantern mast + lit paper lantern with a warm halo.
		draw_line(Vector2(cx - 34.0, ground - 16.0), Vector2(cx - 40.0, ground - 48.0),
			Color(0.32, 0.2, 0.12), 4.0)
		draw_circle(Vector2(cx - 41.0, ground - 52.0), 15.0, Color(1.0, 0.72, 0.3, 0.28))
		draw_circle(Vector2(cx - 41.0, ground - 52.0), 9.5, Color(1.0, 0.8, 0.42))
		draw_circle(Vector2(cx - 41.0, ground - 52.0), 5.0, Color(1.0, 0.93, 0.66))
		draw_arc(Vector2(cx - 41.0, ground - 52.0), 9.5, 0, TAU, 24,
			Color(0.75, 0.42, 0.16), 2.0)
		# Hull/body: low nose at the right, raised seat back at the left.
		var body := PackedVector2Array([
			Vector2(cx - 48.0, ground - 14.0), Vector2(cx - 44.0, ground - 26.0),
			Vector2(cx - 18.0, ground - 28.0), Vector2(cx + 6.0, ground - 24.0),
			Vector2(cx + 38.0, ground - 20.0), Vector2(cx + 54.0, ground - 13.0),
			Vector2(cx + 50.0, ground - 8.0), Vector2(cx - 40.0, ground - 8.0)])
		draw_colored_polygon(body, col.lightened(0.14))
		draw_polyline(PackedVector2Array([body[1], body[2], body[3], body[4], body[5]]),
			col.lightened(0.45), 3.0)
		# Driver: torso leaning into the seat, helmet in kart colours.
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 20.0, ground - 24.0), Vector2(cx - 12.0, ground - 42.0),
			Vector2(cx - 2.0, ground - 40.0), Vector2(cx - 4.0, ground - 24.0)]),
			col.darkened(0.25))
		draw_circle(Vector2(cx - 8.0, ground - 47.0), 9.0, col.lightened(0.15))
		draw_arc(Vector2(cx - 8.0, ground - 47.0), 9.0, -0.4, 1.5, 16,
			Color(0.96, 0.97, 1.0), 4.0)
		# Steering wheel + arm reaching for it.
		draw_line(Vector2(cx - 4.0, ground - 36.0), Vector2(cx + 12.0, ground - 28.0),
			col.darkened(0.25), 5.0)
		draw_arc(Vector2(cx + 14.0, ground - 28.0), 6.0, 0, TAU, 20, dark, 3.0)
		# Wheels with pale hubs, drawn last so they overlap the hull skirt.
		for wx in [-32.0, 34.0]:
			var wc := Vector2(cx + wx, ground - 10.0)
			draw_circle(wc, 11.0, dark)
			draw_circle(wc, 5.0, Color(0.88, 0.9, 0.94))
			draw_circle(wc, 2.2, col)
	func _draw() -> void:
		var font := get_theme_default_font()
		var bw := size.x / 3.0 - 14.0
		for i in 3:
			var x := 7.0 + float(i) * (size.x / 3.0)
			var h := heights[i]
			var top := size.y - h
			# Block with a lit top face and a shaded right flank.
			draw_rect(Rect2(x, top, bw, h), block_colors[i])
			draw_rect(Rect2(x + bw - 16.0, top, 16.0, h), block_colors[i].darkened(0.22))
			draw_rect(Rect2(x, top, bw, 6.0), block_colors[i].lightened(0.3))
			draw_rect(Rect2(x, top + h - 5.0, bw, 5.0), block_colors[i].darkened(0.18))
			_draw_kart(x + bw * 0.5, top, kart_colors[i])
			draw_string(font, Vector2(x, top - 70.0), names[i],
				HORIZONTAL_ALIGNMENT_CENTER, bw, 21, Color(0.96, 0.97, 1.0))
			var num_size := 38 if i == 1 else 28
			draw_string(font, Vector2(x, top + h - 7.0), ranks[i],
				HORIZONTAL_ALIGNMENT_CENTER, bw, num_size, Color(0.1, 0.12, 0.2, 0.85))

class Minimap:
	extends Control
	var pts: Array[Vector2] = []
	var dots: Array[Vector3] = []  # x, y in map space, z = 1 for player
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.1, 0.14, 0.48))
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.72, 0.35, 0.55), false, 2.0)
		if pts.size() > 2:
			var closed := PackedVector2Array(pts)
			closed.append(pts[0])
			draw_polyline(closed, Color(0.85, 0.92, 0.95, 0.95), 3.0, true)
		for d in dots:
			var p := Vector2(d.x, d.y)
			if d.z > 0.5:
				draw_circle(p, 5.0, Color(1, 0.45, 0.2))
				draw_arc(p, 8.0, 0, TAU, 20, Color(1, 0.85, 0.4), 2.0)
			else:
				draw_circle(p, 3.0, Color(0.75, 0.9, 1.0))

class LogoMark:
	extends Control
	# Hand-drawn festival lantern emblem: ribbed paper lantern over a wave,
	# so the cover carries a logo, not just default-font type.
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		draw_circle(c + Vector2(0, -r * 0.12), r * 1.18, Color(0.05, 0.1, 0.2, 0.55))
		draw_arc(c + Vector2(0, -r * 0.12), r * 1.18, 0, TAU, 48, Color(1, 0.72, 0.35), 3.0)
		var body := PackedVector2Array()
		for k in 25:
			var a := TAU * float(k) / 24.0
			body.append(c + Vector2(cos(a) * r * 0.78, -r * 0.12 + sin(a) * r * 0.92))
		draw_colored_polygon(body, Color(1.0, 0.55, 0.2))
		for fx in [-0.52, -0.26, 0.0, 0.26, 0.52]:
			var pts := PackedVector2Array()
			for k in 13:
				var t := float(k) / 12.0
				var y := lerpf(-0.92, 0.92, t)
				var w := sqrt(maxf(0.0, 1.0 - y * y))
				pts.append(c + Vector2(fx * r * 0.78 * (0.35 + 0.65 * w), -r * 0.12 + y * r * 0.92))
			draw_polyline(pts, Color(0.72, 0.3, 0.1), 2.5)
		draw_rect(Rect2(c + Vector2(-r * 0.34, -r * 1.22), Vector2(r * 0.68, r * 0.2)), Color(0.16, 0.11, 0.08))
		draw_rect(Rect2(c + Vector2(-r * 0.34, r * 0.78), Vector2(r * 0.68, r * 0.2)), Color(0.16, 0.11, 0.08))
		draw_line(c + Vector2(0, r * 0.98), c + Vector2(0, r * 1.3), Color(0.85, 0.22, 0.16), 3.0)
		var wave := PackedVector2Array()
		for k in 21:
			var t := float(k) / 20.0
			wave.append(Vector2(lerpf(4.0, size.x - 4.0, t),
				size.y - 7.0 + sin(t * TAU * 2.0) * 3.5))
		draw_polyline(wave, Color(0.35, 0.85, 0.9), 3.5)


func tracks() -> Array:
	return [
		{"name": "Lantern Canal", "sub": "the flooded festival loop",
			"pts": [Vector2(0, -95), Vector2(55, -88), Vector2(92, -55), Vector2(88, -8),
				Vector2(58, 22), Vector2(66, 62), Vector2(30, 92), Vector2(-18, 88),
				Vector2(-52, 58), Vector2(-44, 12), Vector2(-78, -18), Vector2(-84, -62), Vector2(-45, -92)],
			"sky": Color(0.1, 0.16, 0.38), "water": Color(0.03, 0.24, 0.34)},
		{"name": "Nightmarket Serpent", "sub": "stalls, awnings and hairpins",
			"pts": [Vector2(0, -100), Vector2(70, -95), Vector2(105, -50), Vector2(60, -18),
				Vector2(95, 25), Vector2(70, 75), Vector2(10, 60), Vector2(-25, 95),
				Vector2(-80, 70), Vector2(-55, 20), Vector2(-95, -25), Vector2(-70, -80), Vector2(-30, -95)],
			"sky": Color(0.16, 0.1, 0.34), "water": Color(0.05, 0.26, 0.4)},
		{"name": "Tidegate Spiral", "sub": "quarter gates over a spiral causeway",
			"pts": [Vector2(0, -105), Vector2(80, -90), Vector2(110, -30), Vector2(75, 35),
				Vector2(95, 85), Vector2(35, 110), Vector2(-35, 95), Vector2(-20, 45),
				Vector2(-70, 55), Vector2(-105, 5), Vector2(-85, -60), Vector2(-40, -95)],
			"sky": Color(0.08, 0.2, 0.34), "water": Color(0.03, 0.38, 0.44)},
		{"name": "Firework Rooftops", "sub": "high bridges over the harbour",
			"pts": [Vector2(0, -110), Vector2(65, -100), Vector2(115, -60), Vector2(100, 0),
				Vector2(120, 55), Vector2(70, 105), Vector2(0, 90), Vector2(-45, 115),
				Vector2(-105, 80), Vector2(-90, 15), Vector2(-120, -40), Vector2(-75, -95), Vector2(-35, -105)],
			"sky": Color(0.12, 0.12, 0.36), "water": Color(0.04, 0.3, 0.46)},
	]

func mat(c: Color, emission := 0.0, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	return m

func box(parent: Node, size: Vector3, pos: Vector3, material: Material, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = material
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi

func sphere(parent: Node, radius: float, pos: Vector3, material: Material, squash := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	sm.material = material
	mi.mesh = sm
	mi.position = pos
	mi.scale.y = squash
	parent.add_child(mi)
	return mi

func cyl(parent: Node, radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.material = material
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi

func blob_shadow(parent: Node, radius_x: float, radius_z: float, y := 0.06) -> Node3D:
	# Soft contact shadow: two stacked translucent ellipses (wide faint halo
	# + tighter darker core) so karts and buildings sit ON the causeway
	# instead of floating over it, even where the sun shadow misses.
	if blob_mat == null:
		blob_mat = StandardMaterial3D.new()
		blob_mat.albedo_color = Color(0.01, 0.02, 0.05, 0.5)
		blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		blob_core_mat = StandardMaterial3D.new()
		blob_core_mat.albedo_color = Color(0.01, 0.02, 0.05, 0.62)
		blob_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blob_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var holder := Node3D.new()
	holder.position.y = y
	parent.add_child(holder)
	for layer in [[1.0, blob_mat], [0.72, blob_core_mat]]:
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 0.04
		cm.radial_segments = 24
		cm.material = layer[1]
		disc.mesh = cm
		disc.scale = Vector3(radius_x * float(layer[0]), 1.0, radius_z * float(layer[0]))
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(disc)
	return holder

func fade_ramp() -> Gradient:
	# Particle alpha envelope: fade in, hold, fade out — no hard-edged puffs.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0),
		Color(1, 1, 1, 0.0)])
	return g

func catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

func build_spline() -> void:
	var def: Dictionary = tracks()[track_index]
	track_name = def["name"]
	ctrl.clear()
	var pts: Array = def["pts"]
	for i in pts.size():
		var p: Vector2 = pts[i]
		var h := 0.0
		if track_index == 3:
			h = 3.0 + 3.0 * sin(float(i) * 1.7)
		elif track_index == 2:
			h = 1.2 * sin(float(i) * 2.3)
		ctrl.append(Vector3(p.x, h, p.y))
	samples.clear()
	tangents.clear()
	cumlen.clear()
	var n := ctrl.size()
	for i in SAMPLES:
		var f := float(i) / float(SAMPLES) * float(n)
		var seg := int(floor(f)) % n
		var t: float = f - floor(f)
		samples.append(catmull(ctrl[(seg - 1 + n) % n], ctrl[seg], ctrl[(seg + 1) % n], ctrl[(seg + 2) % n], t))
	var total := 0.0
	for i in SAMPLES:
		var a := samples[i]
		var b := samples[(i + 1) % SAMPLES]
		cumlen.append(total)
		total += a.distance_to(b)
	track_len = total
	for i in SAMPLES:
		var d := samples[(i + 1) % SAMPLES] - samples[(i - 1 + SAMPLES) % SAMPLES]
		d.y *= 0.35
		tangents.append(d.normalized())

func sample_at(s: float) -> int:
	var wrapped := fposmod(s, track_len)
	var lo := 0
	var hi := SAMPLES - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if cumlen[mid] <= wrapped:
			lo = mid
		else:
			hi = mid - 1
	return lo

func pos_at(s: float, lateral := 0.0) -> Vector3:
	var i := sample_at(s)
	var j := (i + 1) % SAMPLES
	var seg_len: float = maxf(samples[i].distance_to(samples[j]), 0.001)
	var f := clampf((fposmod(s, track_len) - cumlen[i]) / seg_len, 0.0, 1.0)
	var p := samples[i].lerp(samples[j], f)
	var right := Vector3(-tangents[i].z, 0, tangents[i].x).normalized()
	return p + right * lateral

func tangent_at(s: float) -> Vector3:
	return tangents[sample_at(s)]

func nearest_s(p: Vector3, hint: float) -> float:
	# Search a window around the hint, then refine; returns unwrapped s near hint.
	var best_i := sample_at(hint)
	var best_d := 1e18
	var center := sample_at(hint)
	for k in range(-70, 71):
		var i := (center + k + SAMPLES * 2) % SAMPLES
		var d := Vector2(samples[i].x - p.x, samples[i].z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best_i = i
	var base := cumlen[best_i]
	var wrapped_hint := fposmod(hint, track_len)
	var delta := base - wrapped_hint
	if delta > track_len * 0.5:
		delta -= track_len
	elif delta < -track_len * 0.5:
		delta += track_len
	return hint + delta

func lateral_of(p: Vector3, s: float) -> float:
	var c := pos_at(s)
	var t := tangent_at(s)
	var right := Vector3(-t.z, 0, t.x).normalized()
	return (p - c).dot(right)

func ribbon(half_width: float, y_off: float, material: Material, v_scale := 0.08, lateral := 0.0) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in SAMPLES + 1:
		var k := i % SAMPLES
		var c := samples[k] + Vector3(0, y_off, 0)
		var t := tangents[k]
		var right := Vector3(-t.z, 0, t.x).normalized()
		verts.append(c + right * (lateral - half_width))
		verts.append(c + right * (lateral + half_width))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		var v := cumlen[k] * v_scale
		uvs.append(Vector2(0, v))
		uvs.append(Vector2(1, v))
		if i < SAMPLES:
			var a := i * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	return mi

func make_road_material() -> StandardMaterial3D:
	# Painted planks-and-stone texture: chequered kerbs, centre dashes, wet sheen.
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var u := float(x) / 256.0
			var c := Color(0.2, 0.23, 0.31)
			if y % 32 == 0:
				c = Color(0.1, 0.12, 0.18)  # dock-plank seams
			elif (x + y * 3) % 61 == 0:
				c = Color(0.3, 0.38, 0.48)  # wet sheen flecks
			if u < 0.07 or u > 0.93:
				c = Color(0.85, 0.25, 0.18) if (y / 32) % 2 == 0 else Color(0.93, 0.9, 0.82)
			elif absf(u - 0.5) < 0.018 and (y % 64) < 34:
				c = Color(1.0, 0.85, 0.45)
			elif absf(u - 0.25) < 0.008 or absf(u - 0.75) < 0.008:
				c = Color(0.55, 0.62, 0.66)
			if (x * 7 + y * 13) % 97 == 0:
				c = c.lightened(0.12)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.set("texture_repeat", 1)  # TextureRepeat enabled
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func make_water_material(base: Color) -> StandardMaterial3D:
	# Painted canal water: ripple dashes, warm lantern reflections, moon glitter.
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var wrng := RandomNumberGenerator.new()
	wrng.seed = 4242
	for y in 256:
		for x in 256:
			var c := base.darkened(0.25 + 0.2 * sin(float(x) * 0.11 + float(y) * 0.05))
			img.set_pixel(x, y, c)
	for i in 620:
		var x := wrng.randi() % 250
		var y := wrng.randi() % 256
		var len := wrng.randi_range(3, 14)
		var warm := wrng.randf() < 0.42
		var c := Color(0.95, 0.55, 0.25) if warm else Color(0.45, 0.85, 0.9)
		c = c.darkened(wrng.randf_range(0.45, 0.78))
		for k in len:
			img.set_pixel((x + k) % 256, y, c)
			if wrng.randf() < 0.5:
				img.set_pixel((x + k) % 256, (y + 1) % 256, c.darkened(0.35))
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission = Color(0.75, 0.85, 0.95)
	m.emission_energy_multiplier = 0.16
	m.set("texture_repeat", 1)
	m.uv1_scale = Vector3(18, 18, 1)
	m.roughness = 0.18
	m.metallic = 0.35
	return m

func build_sky_dome() -> void:
	# Dusk gradient dome in the locked color board: indigo zenith, teal band,
	# warm festival glow at the horizon.
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 430.0
	sm.height = 860.0
	sm.radial_segments = 32
	sm.rings = 16
	dome.mesh = sm
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_front, fog_disabled, depth_draw_never;\nvarying vec3 dir;\nvoid vertex() { dir = VERTEX; }\nvoid fragment() { float h = normalize(dir).y; vec3 hor = vec3(0.82, 0.42, 0.27); vec3 mid = vec3(0.1, 0.16, 0.38); vec3 top = vec3(0.03, 0.06, 0.2); vec3 c = mix(hor, mid, smoothstep(-0.04, 0.24, h)); c = mix(c, top, smoothstep(0.18, 0.72, h)); ALBEDO = c; }"
	var smat := ShaderMaterial.new()
	smat.shader = sh
	dome.material_override = smat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(dome)

func build_world() -> void:
	if world:
		world.queue_free()
	world = Node3D.new()
	add_child(world)
	build_spline()
	var def: Dictionary = tracks()[track_index]
	var sky: Color = def["sky"]
	var water_c: Color = def["water"]
	RenderingServer.set_default_clear_color(sky)
	# Water everywhere: the town is flooded, the road is a raised causeway.
	build_sky_dome()
	var water := MeshInstance3D.new()
	var wp := PlaneMesh.new()
	wp.size = Vector2(760, 760)
	water_mat = make_water_material(water_c)
	wp.material = water_mat
	water.mesh = wp
	water.position.y = -1.6
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(water)
	skid_mat = StandardMaterial3D.new()
	skid_mat.albedo_color = Color(0.015, 0.015, 0.03, 0.85)
	skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skid_marks.clear()
	# Causeway skirts, road, glowing guide lines.
	world.add_child(ribbon(ROAD_HALF + 2.6, -0.55, mat(Color(0.32, 0.24, 0.17))))
	world.add_child(ribbon(ROAD_HALF + 1.1, -0.18, mat(Color(0.45, 0.38, 0.3))))
	world.add_child(ribbon(ROAD_HALF, 0.0, make_road_material()))
	var guide := mat(Color(1.0, 0.58, 0.22), 1.05)
	for side in [-1.0, 1.0]:
		world.add_child(ribbon(0.17, 0.05, guide, 0.08, side * (ROAD_HALF - 0.42)))
	# Start/finish chequered band + gantry.
	var start_p := pos_at(0)
	var start_t := tangent_at(0)
	var start_yaw := atan2(start_t.x, start_t.z)
	for ix in 8:
		for iz in 2:
			var c := Color(0.08, 0.08, 0.1) if (ix + iz) % 2 == 0 else Color(0.95, 0.93, 0.88)
			var local := Vector3(-ROAD_HALF + (float(ix) + 0.5) * (ROAD_HALF * 2.0 / 8.0), 0.05, -1.0 + float(iz))
			var wp2 := start_p + Basis(Vector3.UP, start_yaw) * local
			box(world, Vector3(ROAD_HALF * 2.0 / 8.0, 0.1, 1.0), wp2, mat(c), start_yaw)
	build_gate(0.0, true)
	for q in [0.25, 0.5, 0.75]:
		build_gate(track_len * q, false)
	# Town: canal houses facing the causeway on both banks, seeded per track.
	# Every face gets framed windows (lit warm or dark glass), pitched tile
	# roofs, shopfronts with awnings and hanging lanterns — no blank cubes.
	var town_rng := RandomNumberGenerator.new()
	town_rng.seed = 1234 + track_index * 777
	var wall_cols := [Color(0.6, 0.36, 0.26), Color(0.3, 0.48, 0.5), Color(0.66, 0.48, 0.3),
		Color(0.48, 0.3, 0.38), Color(0.28, 0.4, 0.56), Color(0.56, 0.42, 0.28),
		Color(0.38, 0.52, 0.4), Color(0.62, 0.42, 0.34)]
	var roof_cols := [Color(0.52, 0.2, 0.14), Color(0.24, 0.3, 0.4), Color(0.42, 0.26, 0.16),
		Color(0.3, 0.42, 0.42)]
	var awning_cols := [Color(0.78, 0.24, 0.16), Color(0.1, 0.5, 0.52),
		Color(0.9, 0.58, 0.2), Color(0.55, 0.3, 0.55)]
	var win_lit := mat(Color(1.0, 0.68, 0.32), 1.15)
	var win_lit2 := mat(Color(1.0, 0.82, 0.5), 1.0)
	var win_dark := mat(Color(0.12, 0.2, 0.32), 0.18, 0.3)
	var frame_mat := mat(Color(0.16, 0.11, 0.08))
	var trim_mat := mat(Color(0.85, 0.74, 0.55))
	for i in 190:
		var s := town_rng.randf() * track_len
		var side := 1.0 if town_rng.randf() > 0.5 else -1.0
		var lat := side * town_rng.randf_range(14.5, 44.0)
		var p := pos_at(s, lat)
		if nearest_track_dist(p) < 13.0:
			continue
		var w := town_rng.randf_range(5.5, 9.5)
		var h := town_rng.randf_range(4.5, 13.5)
		var d := town_rng.randf_range(5.0, 8.5)
		var to_track := pos_at(s) - p
		var yaw := atan2(to_track.x, to_track.z) + town_rng.randf_range(-0.16, 0.16)
		var house := Node3D.new()
		house.position = Vector3(p.x, -1.4, p.z)
		house.rotation.y = yaw
		world.add_child(house)
		blob_shadow(house, w * 0.62, d * 0.62, 0.12)
		# Stone plinth + pier posts: houses sit on a foundation in the
		# canal, never sunk straight into the water surface.
		box(house, Vector3(w + 1.3, 1.7, d + 1.3), Vector3(0, 0.35, 0),
			mat(Color(0.36, 0.33, 0.3)))
		for px in [-w * 0.42, w * 0.42]:
			for pz in [-d * 0.42, d * 0.42]:
				cyl(house, 0.22, 2.4, Vector3(px, -0.5, pz), frame_mat)
		var wall := mat(wall_cols[town_rng.randi() % wall_cols.size()])
		box(house, Vector3(w, h, d), Vector3(0, h * 0.5, 0), wall)
		box(house, Vector3(w + 0.3, 0.9, d + 0.3), Vector3(0, 0.45, 0), frame_mat)
		box(house, Vector3(w + 0.35, 0.32, d + 0.35), Vector3(0, h - 0.1, 0), trim_mat)
		# Pitched tile roof: two slabs meeting at a ridge beam + chimney.
		var roof_mat := mat(roof_cols[town_rng.randi() % roof_cols.size()])
		for rs in [-1.0, 1.0]:
			var slab := box(house, Vector3(w * 0.62 + 0.8, 0.26, d + 1.5),
				Vector3(rs * w * 0.26, h + 0.95, 0), roof_mat)
			slab.rotation.z = -rs * 0.46
		box(house, Vector3(0.4, 0.4, d + 1.5), Vector3(0, h + 1.85, 0), roof_mat)
		if town_rng.randf() < 0.6:
			box(house, Vector3(0.8, 1.6, 0.8),
				Vector3(town_rng.randf_range(-w * 0.3, w * 0.3), h + 1.7, 0), frame_mat)
		# Framed windows on all four faces.
		var floors := maxi(1, int(h / 2.6))
		for face in 4:
			var face_w := w if face < 2 else d
			var cols := maxi(2, int(face_w / 2.2))
			for fy in floors:
				for fx in cols:
					if town_rng.randf() < 0.22:
						continue
					var u := (float(fx) + 0.5) / float(cols) - 0.5
					var wy := 2.0 + float(fy) * 2.55
					if wy > h - 0.7:
						continue
					var lit := town_rng.randf() < 0.58
					var pane := win_lit if town_rng.randf() < 0.6 else win_lit2
					if not lit:
						pane = win_dark
					var fp := Vector3.ZERO
					var fs := Vector3(1.0, 1.25, 0.14)
					match face:
						0: fp = Vector3(u * w * 0.82, wy, d * 0.5 + 0.06)
						1: fp = Vector3(u * w * 0.82, wy, -d * 0.5 - 0.06)
						2:
							fp = Vector3(w * 0.5 + 0.06, wy, u * d * 0.82)
							fs = Vector3(0.14, 1.25, 1.0)
						3:
							fp = Vector3(-w * 0.5 - 0.06, wy, u * d * 0.82)
							fs = Vector3(0.14, 1.25, 1.0)
					box(house, fs, fp, frame_mat)
					var ps := fs * Vector3(0.78, 0.82, 0.78)
					ps.y = 1.02
					if face >= 2:
						ps = Vector3(0.16, 1.02, 0.78)
					else:
						ps = Vector3(0.78, 1.02, 0.16)
					box(house, ps, fp, pane)
		# Shopfront: glowing ground floor, striped awning, sign board.
		if town_rng.randf() < 0.75:
			box(house, Vector3(w * 0.72, 1.7, 0.16), Vector3(0, 1.25, d * 0.5 + 0.07), win_lit2)
			var awn := box(house, Vector3(w * 0.85, 0.14, 1.7),
				Vector3(0, 2.45, d * 0.5 + 0.8),
				mat(awning_cols[town_rng.randi() % awning_cols.size()]))
			awn.rotation.x = 0.42
			box(house, Vector3(w * 0.6, 0.55, 0.14), Vector3(0, 3.05, d * 0.5 + 0.1),
				mat(awning_cols[town_rng.randi() % awning_cols.size()], 0.35))
		if town_rng.randf() < 0.35:
			box(house, Vector3(w * 0.7, 0.18, 1.1), Vector3(0, h * 0.55, d * 0.5 + 0.55), trim_mat)
			box(house, Vector3(w * 0.7, 0.55, 0.1), Vector3(0, h * 0.55 + 0.35, d * 0.5 + 1.05), frame_mat)
		# Hanging paper lantern by the front corner, on a string.
		cyl(house, 0.03, 0.8, Vector3(w * 0.5, h * 0.66, d * 0.5 + 0.55), frame_mat)
		sphere(house, 0.4, Vector3(w * 0.5, h * 0.66 - 0.75, d * 0.5 + 0.55),
			mat(Color(1.0, 0.55, 0.24), 1.15), 1.25)
	# Festival trees: dark teal canopies, a few blossom-pink.
	for i in 80:
		var ts := town_rng.randf() * track_len
		var tside := 1.0 if town_rng.randf() > 0.5 else -1.0
		var tp := pos_at(ts, tside * town_rng.randf_range(11.5, 36.0))
		if nearest_track_dist(tp) < 10.8:
			continue
		var tree := Node3D.new()
		tree.position = Vector3(tp.x, -1.4, tp.z)
		world.add_child(tree)
		blob_shadow(tree, 2.0, 2.0, 0.12)
		cyl(tree, 0.22, 2.6, Vector3(0, 1.3, 0), mat(Color(0.3, 0.2, 0.13)))
		var blossom := town_rng.randf() < 0.22
		var leaf := mat(Color(0.85, 0.55, 0.65)) if blossom else mat(Color(0.1, 0.38, 0.34))
		sphere(tree, town_rng.randf_range(1.5, 2.3), Vector3(0, 3.6, 0), leaf, 0.85)
		sphere(tree, town_rng.randf_range(1.0, 1.6), Vector3(1.1, 2.9, 0.4), leaf, 0.85)
		sphere(tree, town_rng.randf_range(0.9, 1.4), Vector3(-1.1, 3.1, -0.3), leaf, 0.85)
	# Market stalls, crates and barrels hugging the causeway edge.
	var stall_s := 18.0
	var stall_i := 0
	while stall_s < track_len:
		var side2 := 1.0 if stall_i % 2 == 0 else -1.0
		var sp := pos_at(stall_s, side2 * 11.9)
		if nearest_track_dist(sp) > 9.6:
			var st := tangent_at(stall_s)
			var stall := Node3D.new()
			stall.position = Vector3(sp.x, -0.35, sp.z)
			stall.rotation.y = atan2(st.x, st.z) + (PI / 2.0 if side2 > 0 else -PI / 2.0)
			world.add_child(stall)
			blob_shadow(stall, 2.4, 1.5, 0.08)
			box(stall, Vector3(3.4, 1.1, 1.6), Vector3(0, 0.55, 0), mat(Color(0.45, 0.3, 0.18)))
			box(stall, Vector3(3.2, 0.5, 1.3), Vector3(0, 1.35, 0),
				mat(awning_cols[stall_i % awning_cols.size()], 0.25))
			for px in [-1.55, 1.55]:
				cyl(stall, 0.07, 2.9, Vector3(px, 1.45, 0.65), frame_mat)
			var canopy := box(stall, Vector3(3.6, 0.14, 2.0), Vector3(0, 2.95, 0.1),
				mat(awning_cols[(stall_i + 1) % awning_cols.size()]))
			canopy.rotation.x = 0.3
			sphere(stall, 0.34, Vector3(1.55, 2.35, 0.85), mat(Color(1.0, 0.6, 0.26), 1.15), 1.25)
			box(stall, Vector3(0.85, 0.85, 0.85), Vector3(2.2, 0.42, 0.4), mat(Color(0.55, 0.4, 0.24)))
			cyl(stall, 0.42, 1.0, Vector3(-2.2, 0.5, 0.4), mat(Color(0.42, 0.28, 0.16)))
		stall_s += 46.0
		stall_i += 1
	# Bunting strings sagging across the road between festival poles.
	var flag_cols := [Color(0.85, 0.25, 0.18), Color(1.0, 0.7, 0.3), Color(0.2, 0.75, 0.75),
		Color(0.95, 0.5, 0.7), Color(0.5, 0.8, 0.45)]
	var bunt_s := 30.0
	var bunt_i := 0
	while bunt_s < track_len:
		var bp := pos_at(bunt_s)
		var bt := tangent_at(bunt_s)
		var byaw := atan2(bt.x, bt.z)
		var bbasis := Basis(Vector3.UP, byaw)
		for k in 13:
			var u := float(k) / 12.0
			var lx := lerpf(-ROAD_HALF - 1.2, ROAD_HALF + 1.2, u)
			var sag := 8.8 - 1.4 * sin(u * PI)
			var flag := box(world, Vector3(0.4, 0.54, 0.05),
				bp + bbasis * Vector3(lx, sag, 0),
				mat(flag_cols[(k + bunt_i) % flag_cols.size()], 0.3), byaw)
			flag.rotation.z = cos(u * PI) * 0.35
			if k < 12:
				var u2 := float(k + 1) / 12.0
				var lx2 := lerpf(-ROAD_HALF - 1.2, ROAD_HALF + 1.2, u2)
				var sag2 := 8.8 - 1.4 * sin(u2 * PI)
				var seg := box(world, Vector3(absf(lx2 - lx) + 0.1, 0.035, 0.035),
					bp + bbasis * Vector3((lx + lx2) * 0.5, (sag + sag2) * 0.5 + 0.34, 0),
					frame_mat, byaw)
				seg.rotation.z = atan2(sag2 - sag, lx2 - lx)
		bunt_s += 44.0
		bunt_i += 1
	# Wooden docks reaching into the canal with a lantern at the end.
	var dock_s := 12.0
	var dock_i := 0
	while dock_s < track_len:
		var dside := 1.0 if dock_i % 2 == 0 else -1.0
		var dp := pos_at(dock_s, dside * 11.8)
		var dt2 := tangent_at(dock_s)
		var dyaw := atan2(dt2.x, dt2.z)
		box(world, Vector3(6.5, 0.3, 2.4), Vector3(dp.x, -0.85, dp.z),
			mat(Color(0.42, 0.29, 0.17)), dyaw + PI / 2.0)
		var end_p := pos_at(dock_s, dside * 14.6)
		cyl(world, 0.1, 3.4, Vector3(end_p.x, 0.4, end_p.z), frame_mat)
		sphere(world, 0.4, Vector3(end_p.x, 2.35, end_p.z),
			mat(Color(1.0, 0.58, 0.25), 1.15), 1.25)
		dock_s += 58.0
		dock_i += 1
	# Lantern posts hugging the causeway + festival bunting poles.
	var post_mat := mat(Color(0.25, 0.16, 0.1))
	var lamp_mats := [mat(Color(1.0, 0.52, 0.2), 0.95), mat(Color(0.92, 0.34, 0.26), 0.95),
		mat(Color(1.0, 0.7, 0.3), 0.95), mat(Color(0.3, 0.8, 0.75), 0.85)]
	var step := 14.0
	var s := 0.0
	var li := 0
	while s < track_len:
		for side in [-1.0, 1.0]:
			var p := pos_at(s, side * (ROAD_HALF + 1.7))
			cyl(world, 0.14, 4.6, p + Vector3(0, 2.0, 0), post_mat)
			sphere(world, 0.4, p + Vector3(0, 4.5, 0), lamp_mats[(li + (1 if side > 0 else 0)) % 4], 1.25)
			cyl(world, 0.2, 0.12, p + Vector3(0, 5.05, 0), post_mat)
			sphere(world, 0.32, p + Vector3(0, 3.5, 0), lamp_mats[(li + 2) % 4], 1.25)
			cyl(world, 0.16, 0.1, p + Vector3(0, 3.95, 0), post_mat)
			var banner := box(world, Vector3(0.06, 1.7, 0.55), p + Vector3(0, 2.2, 0),
				mat(flag_cols[li % flag_cols.size()], 0.25))
			banner.rotation.y = atan2(tangent_at(s).x, tangent_at(s).z)
		s += step
		li += 1
	# Moored festival boats: hull, sail, lantern string, reflection.
	var sail_cols := [Color(0.94, 0.86, 0.68), Color(0.85, 0.35, 0.24),
		Color(0.3, 0.65, 0.68), Color(0.95, 0.65, 0.3)]
	var lamp_cols := [Color(1.0, 0.52, 0.2), Color(0.92, 0.34, 0.26),
		Color(1.0, 0.7, 0.3), Color(0.3, 0.8, 0.75)]
	for i in 40:
		var bs := town_rng.randf() * track_len
		var side := 1.0 if town_rng.randf() > 0.5 else -1.0
		var bp3 := pos_at(bs, side * town_rng.randf_range(15.0, 36.0))
		if nearest_track_dist(bp3) < 13.0:
			continue
		build_boat(bp3, town_rng.randf() * TAU, town_rng.randf_range(0.95, 1.3),
			sail_cols[i % sail_cols.size()], lamp_cols[i % lamp_cols.size()])
	# Hero boats moored close to the causeway at staged-pose fractions, so
	# a readable festival boat (hull + mast + sail + lanterns) is in frame
	# during race/drift instead of a distant speck.
	for spec in [[0.3, -1.0], [0.63, 1.0], [0.08, 1.0], [0.82, -1.0], [0.5, -1.0]]:
		var hs := track_len * float(spec[0])
		var hp := pos_at(hs, float(spec[1]) * 16.2)
		if nearest_track_dist(hp) > 12.5:
			var ht := tangent_at(hs)
			build_boat(hp, atan2(ht.x, ht.z) + float(spec[1]) * 0.35, 1.5,
				sail_cols[int(spec[0] * 10.0) % sail_cols.size()],
				lamp_cols[int(spec[0] * 10.0) % lamp_cols.size()])
	var glow_disc := StandardMaterial3D.new()
	glow_disc.albedo_color = Color(1.0, 0.55, 0.22, 0.32)
	glow_disc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_disc.emission_enabled = true
	glow_disc.emission = Color(1.0, 0.5, 0.2)
	glow_disc.emission_energy_multiplier = 0.7
	glow_disc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 170:
		var fs := town_rng.randf() * track_len
		var side := 1.0 if town_rng.randf() > 0.5 else -1.0
		var p := pos_at(fs, side * town_rng.randf_range(10.5, 42.0))
		if nearest_track_dist(p) < 10.2:
			continue
		sphere(world, town_rng.randf_range(0.3, 0.52), Vector3(p.x, -1.32, p.z),
			lamp_mats[i % 4], 0.8)
		cyl(world, town_rng.randf_range(0.9, 1.5), 0.05, Vector3(p.x, -1.52, p.z), glow_disc)

	# Canal edge: low wooden railing with vermilion top rail both banks,
	# striped mooring buoys and lantern reflection streaks on the water,
	# so the sea side never reads as an empty flat quadrant.
	var rail_mat := mat(Color(0.3, 0.19, 0.11))
	var rail_top := mat(Color(0.72, 0.2, 0.13), 0.25)
	var buoy_red := mat(Color(0.85, 0.22, 0.16), 0.3)
	var buoy_white := mat(Color(0.94, 0.92, 0.86))
	var refl_mat := StandardMaterial3D.new()
	refl_mat.albedo_color = Color(1.0, 0.58, 0.24, 0.52)
	refl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	refl_mat.emission_enabled = true
	refl_mat.emission = Color(1.0, 0.52, 0.2)
	refl_mat.emission_energy_multiplier = 0.95
	refl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rail_s := 0.0
	while rail_s < track_len:
		for rside in [-1.0, 1.0]:
			var ra := pos_at(rail_s, rside * (ROAD_HALF + 2.35))
			var rb := pos_at(rail_s + 6.0, rside * (ROAD_HALF + 2.35))
			var mid := (ra + rb) * 0.5
			var seg_len := Vector2(rb.x - ra.x, rb.z - ra.z).length()
			var seg_yaw := atan2(rb.x - ra.x, rb.z - ra.z)
			box(world, Vector3(0.16, 0.16, seg_len + 0.2), mid + Vector3(0, 0.78, 0), rail_top, seg_yaw)
			box(world, Vector3(0.12, 0.12, seg_len + 0.2), mid + Vector3(0, 0.38, 0), rail_mat, seg_yaw)
			cyl(world, 0.11, 1.5, ra + Vector3(0, 0.1, 0), rail_mat)
			var rp := pos_at(rail_s + 3.0, rside * (ROAD_HALF + 4.6))
			var streak_r := box(world, Vector3(0.85, 0.04, 5.6), Vector3(rp.x, -1.5, rp.z), refl_mat, seg_yaw)
			streak_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rail_s += 6.0
	var buoy_s := 9.0
	var buoy_i := 0
	while buoy_s < track_len:
		var bside := 1.0 if buoy_i % 2 == 0 else -1.0
		var bp2 := pos_at(buoy_s, bside * (ROAD_HALF + 6.5 + float(buoy_i % 3) * 2.2))
		if nearest_track_dist(bp2) > 11.0:
			sphere(world, 0.8, Vector3(bp2.x, -1.3, bp2.z), buoy_red, 0.85)
			cyl(world, 0.64, 0.34, Vector3(bp2.x, -1.28, bp2.z), buoy_white)
			cyl(world, 0.07, 1.1, Vector3(bp2.x, -0.55, bp2.z), rail_mat)
			sphere(world, 0.4, Vector3(bp2.x, 0.22, bp2.z), lamp_mats[buoy_i % 4], 1.25)
			cyl(world, 1.5, 0.05, Vector3(bp2.x, -1.52, bp2.z), glow_disc)
		buoy_s += 24.0
		buoy_i += 1
	# Far shore: every skyline block stands on its own island landmass
	# with a rock rim, pitched cap and a dense grid of lit windows — no
	# bare monoliths sticking out of open water.
	var shore_mat := mat(Color(0.17, 0.26, 0.27))
	var rock_mat := mat(Color(0.34, 0.32, 0.32))
	var sky_cols := [Color(0.24, 0.32, 0.48), Color(0.3, 0.36, 0.5),
		Color(0.36, 0.3, 0.42), Color(0.22, 0.38, 0.44)]
	for i in 46:
		var ang := TAU * float(i) / 46.0 + town_rng.randf_range(-0.04, 0.04)
		var rad := town_rng.randf_range(235.0, 285.0)
		var sp2 := Vector3(cos(ang) * rad, -1.5, sin(ang) * rad)
		var sh := town_rng.randf_range(8.0, 18.0)
		var bw := town_rng.randf_range(11.0, 18.0)
		var radial := Vector3(cos(ang), 0, sin(ang))
		var perp := Vector3(-sin(ang), 0, cos(ang))
		var rim := cyl(world, bw * 1.02, 1.6, sp2 + Vector3(0, -0.1, 0), rock_mat)
		rim.scale = Vector3(1.3, 1.0, 0.85)
		rim.rotation.y = -ang
		var isle := cyl(world, bw * 0.94, 3.0, sp2 + Vector3(0, 0.5, 0), shore_mat)
		isle.scale = Vector3(1.3, 1.0, 0.85)
		isle.rotation.y = -ang
		box(world, Vector3(bw, sh, 10.0), sp2 + Vector3(0, sh * 0.5 + 1.6, 0),
			mat(sky_cols[i % sky_cols.size()]), -ang)
		box(world, Vector3(bw + 1.6, 0.8, 11.6), sp2 + Vector3(0, sh + 1.9, 0),
			mat(roof_cols[i % roof_cols.size()]), -ang)
		box(world, Vector3(bw * 0.55, 1.6, 6.0), sp2 + Vector3(0, sh + 2.9, 0),
			mat(roof_cols[(i + 1) % roof_cols.size()]), -ang)
		for wy in range(3, int(sh), 3):
			for lx in [-0.34, -0.12, 0.12, 0.34]:
				if town_rng.randf() < 0.38:
					continue
				var wp3: Vector3 = sp2 - radial * 5.15 + perp * (lx * bw) + Vector3(0, float(wy) + 1.6, 0)
				box(world, Vector3(1.15, 1.5, 0.3), wp3,
					win_lit if town_rng.randf() < 0.65 else win_lit2, -ang)
		for px in [-0.4, 0.0, 0.4]:
			cyl(world, 0.4, 3.4, sp2 - radial * 7.5 + perp * (px * bw) + Vector3(0, 0.4, 0), rock_mat)
	# Lighthouses on rock islands with a keeper's house, dock and a warm
	# reflection streak running toward the causeway.
	for lh in [Vector3(-185, -1.5, 60), Vector3(175, -1.5, 130)]:
		var to_origin: Vector3 = (-lh).normalized()
		to_origin.y = 0.0
		var lh_yaw := atan2(to_origin.x, to_origin.z)
		sphere(world, 10.0, lh + Vector3(0, -0.8, 0), rock_mat, 0.3)
		sphere(world, 7.0, lh + to_origin * 6.0 + Vector3(0, -1.0, 0), rock_mat, 0.34)
		sphere(world, 5.5, lh - to_origin * 6.5 + Vector3(0, -1.1, 0), shore_mat, 0.36)
		var dock := box(world, Vector3(3.6, 0.6, 18.0),
			lh + to_origin * 13.0 + Vector3(0, 0.7, 0), mat(Color(0.42, 0.29, 0.17)), lh_yaw)
		dock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for dk in 4:
			cyl(world, 0.32, 3.2, lh + to_origin * (7.0 + float(dk) * 4.0) + Vector3(0, -0.6, 0), rail_mat)
		var keeper := Node3D.new()
		keeper.position = lh + Vector3(to_origin.z, 0, -to_origin.x) * 7.5 + Vector3(0, 1.4, 0)
		keeper.rotation.y = lh_yaw
		world.add_child(keeper)
		box(keeper, Vector3(6.5, 4.2, 5.5), Vector3(0, 2.1, 0), mat(Color(0.66, 0.5, 0.36)))
		box(keeper, Vector3(2.0, 1.8, 0.2), Vector3(0, 2.4, 2.85), win_lit)
		for rs in [-1.0, 1.0]:
			var kslab := box(keeper, Vector3(4.4, 0.3, 6.6), Vector3(rs * 1.8, 5.0, 0),
				mat(Color(0.52, 0.2, 0.14)))
			kslab.rotation.z = -rs * 0.44
		cyl(world, 3.4, 26.0, lh + Vector3(0, 14.2, 0), buoy_white)
		cyl(world, 3.55, 4.5, lh + Vector3(0, 9.2, 0), buoy_red)
		cyl(world, 3.55, 4.5, lh + Vector3(0, 19.2, 0), buoy_red)
		sphere(world, 2.6, lh + Vector3(0, 29.2, 0), mat(Color(1.0, 0.8, 0.42), 1.3))
		cyl(world, 3.3, 1.0, lh + Vector3(0, 27.0, 0), rail_top)
		sphere(world, 3.1, lh + Vector3(0, 31.6, 0), rail_top, 0.55)
		var lh_streak := box(world, Vector3(2.4, 0.05, 30.0),
			lh + to_origin * 22.0 + Vector3(0, -0.02, 0), refl_mat, lh_yaw)
		lh_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Distant pagoda on its island. (No moon disc: a plain white ball in
	# the sky read as an artefact in panel r8.)
	var pag := Node3D.new()
	pag.position = Vector3(-150, -1.5, -150)
	world.add_child(pag)
	var pag_isle := cyl(pag, 25.0, 3.4, Vector3(0, 0.4, 0), shore_mat)
	pag_isle.scale = Vector3(1.25, 1.0, 0.9)
	for tier in 5:
		var tw := 26.0 - float(tier) * 4.2
		box(pag, Vector3(tw, 7, tw), Vector3(0, 5.2 + float(tier) * 8.0, 0), mat(Color(0.2, 0.25, 0.38)))
		box(pag, Vector3(tw + 5, 1.2, tw + 5), Vector3(0, 9.1 + float(tier) * 8.0, 0), mat(Color(0.5, 0.18, 0.14)))
	for tier in 5:
		var tw2 := 26.0 - float(tier) * 4.2
		for wx in [-0.3, 0.0, 0.3]:
			box(pag, Vector3(1.6, 2.2, 0.2), Vector3(wx * tw2, 5.2 + float(tier) * 8.0, tw2 * 0.5 + 0.1), win_lit)
	for i in 90:
		var star_p := Vector3(town_rng.randf_range(-260, 260), town_rng.randf_range(55, 150),
			town_rng.randf_range(-260, 260))
		sphere(world, town_rng.randf_range(0.25, 0.6), star_p, mat(Color(0.9, 0.93, 1.0), 1.1))
	build_pickups()

func build_boat(p: Vector3, yaw: float, sc: float, sail_c: Color, lamp_c: Color) -> void:
	# Festival boat: tapered hull with vermilion gunwale, cabin with lit
	# windows, mast with two sails, lantern string to the bow, and a warm
	# reflection streak on the water under the hull.
	var boat := Node3D.new()
	boat.position = Vector3(p.x, -1.25, p.z)
	boat.rotation.y = yaw
	boat.scale = Vector3.ONE * sc
	world.add_child(boat)
	var hull_mat := mat(Color(0.42, 0.28, 0.16))
	var dark_mat := mat(Color(0.25, 0.16, 0.1))
	box(boat, Vector3(2.3, 0.85, 6.2), Vector3(0, 0, 0), hull_mat)
	box(boat, Vector3(2.55, 0.2, 6.45), Vector3(0, 0.48, 0), mat(Color(0.72, 0.2, 0.13), 0.2))
	for sx in [-1.0, 1.0]:
		var bow_side := box(boat, Vector3(0.3, 0.8, 2.6), Vector3(sx * 0.68, 0, 3.95), hull_mat)
		bow_side.rotation.y = -sx * 0.44
	box(boat, Vector3(0.5, 0.7, 1.4), Vector3(0, 0.1, 4.6), hull_mat)
	box(boat, Vector3(1.7, 1.0, 2.3), Vector3(0, 0.95, -0.9), mat(Color(0.62, 0.48, 0.34)))
	box(boat, Vector3(1.2, 0.55, 0.12), Vector3(0, 1.0, 0.28), mat(Color(1.0, 0.68, 0.32), 1.15))
	for sx in [-0.87, 0.87]:
		box(boat, Vector3(0.1, 0.5, 1.1), Vector3(sx, 1.0, -0.9), mat(Color(1.0, 0.82, 0.5), 1.0))
	for rs in [-1.0, 1.0]:
		var roof_slab := box(boat, Vector3(1.25, 0.14, 2.7), Vector3(rs * 0.52, 1.68, -0.9),
			mat(Color(0.52, 0.2, 0.14)))
		roof_slab.rotation.z = -rs * 0.42
	cyl(boat, 0.09, 5.4, Vector3(0, 3.0, 0.9), dark_mat)
	var sail_mat := mat(sail_c, 0.22)
	for sail_verts in [[Vector3(0, 5.5, 0.95), Vector3(0, 1.6, 0.95), Vector3(0, 1.75, 3.6)],
			[Vector3(0, 5.1, 0.82), Vector3(0, 1.8, 0.82), Vector3(0, 1.95, -2.0)]]:
		var sail := MeshInstance3D.new()
		var sm := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(sail_verts)
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(
			[Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT])
		sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		sm.surface_set_material(0, sail_mat)
		sail.mesh = sm
		boat.add_child(sail)
	var boom := cyl(boat, 0.05, 2.8, Vector3(0, 1.7, 2.25), dark_mat)
	boom.rotation.x = PI / 2.0
	sphere(boat, 0.4, Vector3(0, 5.85, 0.9), mat(lamp_c, 1.15), 1.25)
	for k in 5:
		var u := float(k + 1) / 6.0
		var lp := Vector3(0, 5.6, 0.9).lerp(Vector3(0, 1.1, 4.7), u)
		lp.y -= sin(u * PI) * 0.55
		sphere(boat, 0.21, lp, mat(lamp_c, 1.1), 1.25)
	box(boat, Vector3(0.8, 0.8, 0.8), Vector3(0.6, 0.85, -2.5), mat(Color(0.55, 0.4, 0.24)))
	cyl(boat, 0.4, 0.95, Vector3(-0.65, 0.9, -2.5), mat(Color(0.42, 0.28, 0.16)))
	var refl := StandardMaterial3D.new()
	refl.albedo_color = Color(1.0, 0.58, 0.24, 0.34)
	refl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	refl.emission_enabled = true
	refl.emission = Color(1.0, 0.52, 0.2)
	refl.emission_energy_multiplier = 0.8
	refl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var streak := box(boat, Vector3(1.7, 0.04, 8.2), Vector3(0, -0.27, 0.4), refl)
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func nearest_track_dist(p: Vector3) -> float:
	var best := 1e9
	for i in range(0, SAMPLES, 4):
		var d := Vector2(samples[i].x - p.x, samples[i].z - p.z).length()
		best = minf(best, d)
	return best

func build_gate(s: float, is_start: bool) -> void:
	var p := pos_at(s)
	var t := tangent_at(s)
	var yaw := atan2(t.x, t.z)
	var basis := Basis(Vector3.UP, yaw)
	var verm := mat(Color(0.78, 0.2, 0.13), 0.25)
	var dark := mat(Color(0.2, 0.12, 0.09))
	var h := 9.5 if is_start else 8.0
	for side in [-1.0, 1.0]:
		var local := Vector3(side * (ROAD_HALF + 1.4), h * 0.5 - 0.4, 0)
		cyl(world, 0.55, h, p + basis * local, verm)
		sphere(world, 0.58, p + basis * Vector3(side * (ROAD_HALF + 1.4), h - 0.2, 0),
			mat(Color(1.0, 0.58, 0.24), 1.15), 1.25)
		box(world, Vector3(0.9, 4.6, 0.1),
			p + basis * Vector3(side * (ROAD_HALF + 1.4), h - 3.4, 0.62),
			mat(Color(0.92, 0.82, 0.6), 0.3), yaw)
	var beam1 := box(world, Vector3(ROAD_HALF * 2.0 + 6.5, 0.85, 0.9),
		p + basis * Vector3(0, h + 0.35, 0), verm, yaw)
	beam1.rotation.z = 0.0
	box(world, Vector3(ROAD_HALF * 2.0 + 3.6, 0.6, 0.7),
		p + basis * Vector3(0, h - 1.7, 0), verm, yaw)
	box(world, Vector3(0.6, 2.2, 0.6), p + basis * Vector3(0, h - 0.7, 0), dark, yaw)
	if is_start:
		sphere(world, 0.85, p + basis * Vector3(0, h + 1.5, 0),
			mat(Color(1.0, 0.6, 0.24), 1.2), 1.2)
		cyl(world, 0.05, 0.9, p + basis * Vector3(0, h + 0.75, 0), dark)
	# Hanging lantern row under the beam, each on its own string.
	for i in 7:
		var lx := -ROAD_HALF + float(i) * (ROAD_HALF * 2.0 / 6.0)
		cyl(world, 0.03, 0.85, p + basis * Vector3(lx, h - 1.95, 0), dark)
		sphere(world, 0.42, p + basis * Vector3(lx, h - 2.75, 0),
			mat(Color(1.0, 0.56, 0.24), 1.15), 1.25)
		cyl(world, 0.17, 0.1, p + basis * Vector3(lx, h - 2.22, 0), dark)

func build_pickups() -> void:
	item_boxes.clear()
	coins.clear()
	var box_mat := mat(Color(0.2, 0.75, 0.85), 0.9, 0.3)
	var inner_mat := mat(Color(1.0, 0.75, 0.3), 1.2)
	for row in 8:
		var s := track_len * (0.06 + float(row) * 0.12)
		for lat in [-4.2, 0.0, 4.2]:
			var node := Node3D.new()
			node.position = pos_at(s, lat) + Vector3(0, 1.25, 0)
			world.add_child(node)
			var outer := box(node, Vector3(1.35, 1.35, 1.35), Vector3.ZERO, box_mat)
			outer.rotation = Vector3(0.6, 0.6, 0)
			sphere(node, 0.42, Vector3.ZERO, inner_mat, 1.25)
			var q := Label3D.new()
			q.text = "?"
			q.font_size = 128
			q.pixel_size = 0.008
			q.modulate = Color(1, 0.95, 0.8)
			q.outline_size = 16
			q.outline_modulate = Color(0.05, 0.25, 0.35)
			q.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			node.add_child(q)
			item_boxes.append({"node": node, "s": s, "lat": lat, "active": true, "respawn": 0.0})
	var coin_mat := mat(Color(0.95, 0.72, 0.2), 0.95, 0.3)
	var coin_face := mat(Color(1.0, 0.85, 0.4), 0.8, 0.3)
	for row in 22:
		var s := track_len * (float(row) / 22.0 + 0.02)
		var lat := sin(float(row) * 2.1) * 4.4
		for k in 4:
			var node := Node3D.new()
			node.position = pos_at(s + float(k) * 3.2, lat) + Vector3(0, 1.0, 0)
			world.add_child(node)
			var coin := cyl(node, 0.44, 0.13, Vector3.ZERO, coin_mat)
			coin.rotation.x = PI / 2.0
			var face := cyl(node, 0.3, 0.16, Vector3.ZERO, coin_face)
			face.rotation.x = PI / 2.0
			coins.append({"node": node, "s": s + float(k) * 3.2, "lat": lat, "active": true})

func build_kart(color: Color, captain: String, is_player: bool) -> Dictionary:
	var root := Node3D.new()
	var blob := blob_shadow(root, 1.62, 2.32)
	var body_mat := mat(color, 0.15, 0.4)
	var dark := mat(Color(0.12, 0.12, 0.16), 0.0, 0.6)
	# Hull like a little festival boat-kart: stepped tapered nose (three
	# shrinking, sloping sections read as a bevelled prow, not a slab),
	# angled side pods, wheel fenders, cockpit rim, spoiler on struts.
	box(root, Vector3(1.7, 0.55, 2.9), Vector3(0, 0.55, 0), body_mat)
	var nose1 := box(root, Vector3(1.48, 0.46, 0.95), Vector3(0, 0.52, 1.72), body_mat)
	nose1.rotation.x = -0.12
	var nose2 := box(root, Vector3(1.12, 0.36, 0.85), Vector3(0, 0.45, 2.32), body_mat)
	nose2.rotation.x = -0.24
	var nose3 := box(root, Vector3(0.74, 0.26, 0.6), Vector3(0, 0.38, 2.82),
		mat(color.darkened(0.18), 0.15, 0.4))
	nose3.rotation.x = -0.32
	box(root, Vector3(1.85, 0.22, 3.1), Vector3(0, 0.28, 0), mat(Color(0.45, 0.3, 0.16)))
	box(root, Vector3(0.34, 0.08, 2.3), Vector3(0, 0.86, 0.5), mat(Color(0.95, 0.9, 0.8), 0.25))
	box(root, Vector3(1.95, 0.09, 0.44), Vector3(0, 0.2, 2.95), dark)
	for sx in [-0.95, 0.95]:
		box(root, Vector3(0.08, 0.36, 0.52), Vector3(sx, 0.34, 2.95), body_mat)
	box(root, Vector3(1.3, 0.5, 1.15), Vector3(0, 0.95, -0.45), dark)
	box(root, Vector3(1.44, 0.14, 0.16), Vector3(0, 1.22, 0.16), mat(color.lightened(0.3), 0.2))
	for sx in [-0.92, 0.92]:
		var pod := box(root, Vector3(0.34, 0.44, 1.8), Vector3(sx, 0.58, -0.35),
			mat(color.darkened(0.3), 0.1, 0.45))
		pod.rotation.z = 0.26 if sx < 0.0 else -0.26
		for fz in [1.15, -1.15]:
			var fender := box(root, Vector3(0.46, 0.13, 1.2), Vector3(sx * 1.03, 1.0, fz), body_mat)
			fender.rotation.z = 0.14 if sx < 0.0 else -0.14
	var spoiler := box(root, Vector3(1.82, 0.12, 0.6), Vector3(0, 1.48, -1.64), body_mat)
	spoiler.rotation.x = 0.2
	for sx in [-0.88, 0.88]:
		var plate := box(root, Vector3(0.09, 0.54, 0.68), Vector3(sx, 1.44, -1.64), dark)
		plate.rotation.x = 0.2
	for sx in [-0.55, 0.55]:
		var strut := box(root, Vector3(0.13, 0.78, 0.13), Vector3(sx, 1.08, -1.5), dark)
		strut.rotation.x = -0.4
	box(root, Vector3(0.1, 0.44, 0.72), Vector3(0, 1.26, -1.46), mat(color.darkened(0.3)))
	for sx in [-0.45, 0.45]:
		var pipe := cyl(root, 0.11, 0.55, Vector3(sx, 0.48, -1.74),
			mat(Color(0.55, 0.58, 0.62), 0.0, 0.35))
		pipe.rotation.x = PI / 2.0
	# Driver: festival coat, helmet with visor + stripe, arms reaching
	# forward to a real steering-wheel ring.
	cyl(root, 0.34, 0.75, Vector3(0, 1.25, -0.45), mat(color.darkened(0.25)))
	sphere(root, 0.34, Vector3(0, 1.85, -0.45), mat(Color(0.96, 0.78, 0.62)))
	sphere(root, 0.39, Vector3(0, 1.96, -0.47), mat(color, 0.2, 0.35), 0.82)
	var stripe := box(root, Vector3(0.17, 0.1, 0.66), Vector3(0, 2.26, -0.47),
		mat(Color(0.95, 0.9, 0.8), 0.3))
	stripe.rotation.x = 0.12
	box(root, Vector3(0.54, 0.18, 0.13), Vector3(0, 1.9, -0.13),
		mat(Color(0.08, 0.28, 0.42), 0.55, 0.25))
	sphere(root, 0.16, Vector3(0, 2.44, -0.47), mat(Color(1.0, 0.55, 0.24), 1.1), 1.2)
	box(root, Vector3(0.62, 0.2, 0.62), Vector3(0, 1.58, -0.45),
		mat(color.lightened(0.35), 0.3))
	for sx in [-1.0, 1.0]:
		var arm := cyl(root, 0.09, 0.85, Vector3(sx * 0.34, 1.3, -0.08),
			mat(color.darkened(0.25)))
		arm.rotation.x = 1.05
		arm.rotation.z = sx * 0.32
		sphere(root, 0.1, Vector3(sx * 0.23, 1.26, 0.26), mat(Color(0.96, 0.78, 0.62)))
	var swheel := MeshInstance3D.new()
	var swm := TorusMesh.new()
	swm.inner_radius = 0.2
	swm.outer_radius = 0.31
	swm.rings = 20
	swm.ring_segments = 8
	swm.material = dark
	swheel.mesh = swm
	swheel.position = Vector3(0, 1.3, 0.3)
	swheel.rotation.x = 1.05
	root.add_child(swheel)
	var column := cyl(root, 0.05, 0.55, Vector3(0, 1.1, 0.44), dark)
	column.rotation.x = 0.7
	for sx in [-0.44, 0.44]:
		sphere(root, 0.14, Vector3(sx, 0.58, 2.66), mat(Color(1.0, 0.88, 0.55), 1.5))
	# Lantern mast astern to one side: ribbed paper lantern (the team beacon),
	# kept clear of the driver's silhouette and below blow-out.
	cyl(root, 0.055, 2.0, Vector3(0.8, 1.75, -1.6), dark)
	var lantern := sphere(root, 0.37, Vector3(0.8, 2.92, -1.6),
		mat(color, 0.95), 1.22)
	cyl(root, 0.17, 0.11, Vector3(0.8, 3.4, -1.6), dark)
	cyl(root, 0.17, 0.11, Vector3(0.8, 2.44, -1.6), dark)
	for ry in [2.72, 2.92, 3.12]:
		cyl(root, 0.375, 0.035, Vector3(0.8, ry, -1.6), mat(color.darkened(0.45)))
	# Wheels on pivots: tire, cream spokes, rim ring on the outer face,
	# proud hub cap — depth from every angle, and the spokes make the
	# spin visible. Each wheel gets its own dark contact disc.
	var wheels: Array[Node3D] = []
	for wx in [-0.95, 0.95]:
		for wz in [1.15, -1.15]:
			var pivot := Node3D.new()
			pivot.position = Vector3(wx, 0.48, wz)
			root.add_child(pivot)
			var tire := cyl(pivot, 0.48, 0.37, Vector3.ZERO, dark)
			tire.rotation.z = PI / 2.0
			for spoke_a in [0.0, PI / 3.0, 2.0 * PI / 3.0]:
				var spoke := box(pivot, Vector3(0.4, 0.74, 0.11), Vector3.ZERO,
					mat(Color(0.9, 0.85, 0.7), 0.35))
				spoke.rotation.x = spoke_a
			var rim := MeshInstance3D.new()
			var rim_mesh := TorusMesh.new()
			rim_mesh.inner_radius = 0.21
			rim_mesh.outer_radius = 0.32
			rim_mesh.rings = 20
			rim_mesh.ring_segments = 8
			rim_mesh.material = mat(Color(0.95, 0.78, 0.4), 0.45, 0.35)
			rim.mesh = rim_mesh
			rim.position = Vector3(signf(wx) * 0.19, 0, 0)
			rim.rotation.z = PI / 2.0
			pivot.add_child(rim)
			var hub := cyl(pivot, 0.13, 0.48, Vector3.ZERO, mat(Color(0.95, 0.78, 0.4), 0.45, 0.35))
			hub.rotation.z = PI / 2.0
			wheels.append(pivot)
			var wblob := blob_shadow(blob, 0.58, 0.66, 0.0)
			wblob.position = Vector3(wx, -0.015, wz)
	var tag: Label3D = null
	if is_player:
		# Festival identity, not a debug marker: twin gold pennants on the
		# lantern mast + gold spoiler trim mark the player's kart.
		box(root, Vector3(1.86, 0.07, 0.64), Vector3(0, 1.56, -1.66),
			mat(Color(1.0, 0.78, 0.28), 0.7, 0.35))
		for fy in [3.66, 3.34]:
			var pen := MeshInstance3D.new()
			var pm := ArrayMesh.new()
			var verts := PackedVector3Array([Vector3(0, 0.17, 0),
				Vector3(0, -0.17, 0), Vector3(1.05, 0.02, 0)])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var pmat := mat(Color(1.0, 0.72, 0.25), 0.65)
			pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			pm.surface_set_material(0, pmat)
			pen.mesh = pm
			pen.position = Vector3(0.84, fy, -1.6)
			pen.rotation.z = -0.1
			root.add_child(pen)
		cyl(root, 0.045, 1.15, Vector3(0.8, 3.55, -1.6), dark)
	else:
		tag = Label3D.new()
		tag.text = captain.split(" ")[0]
		tag.font_size = 44
		tag.pixel_size = 0.0042
		tag.modulate = Color(1, 1, 1, 0.92)
		tag.outline_size = 10
		tag.outline_modulate = Color(0.05, 0.1, 0.16, 0.9)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = Vector3(0, 3.35, -0.45)
		root.add_child(tag)
	# Star/shield aura shell + boost flame cone + drift sparks: power states
	# must read in a still frame, not only in HUD text.
	var aura_mat := StandardMaterial3D.new()
	aura_mat.albedo_color = Color(1.0, 0.8, 0.3, 0.11)
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.emission_enabled = true
	aura_mat.emission = Color(1.0, 0.75, 0.25)
	aura_mat.emission_energy_multiplier = 0.7
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var aura := sphere(root, 1.85, Vector3(0, 1.0, 0), aura_mat, 0.66)
	aura.material_override = aura_mat
	aura.visible = false
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Orbiting gold stars: invincibility must read in a single still frame.
	var star_ring := Node3D.new()
	star_ring.position = Vector3(0, 1.15, 0)
	star_ring.visible = false
	root.add_child(star_ring)
	for si in 6:
		var sa := TAU * float(si) / 6.0
		var gem := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.24
		gm.height = 0.72
		gm.radial_segments = 8
		gm.rings = 4
		gm.material = mat(Color(1.0, 0.82, 0.25), 1.15)
		gem.mesh = gm
		gem.position = Vector3(cos(sa) * 1.95, sin(sa * 2.0) * 0.35, sin(sa) * 1.95)
		gem.rotation = Vector3(0.5, sa, 0.35)
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star_ring.add_child(gem)
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(0.4, 0.9, 1.0, 0.17)
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.emission_enabled = true
	cone_mat.emission = Color(0.35, 0.85, 1.0)
	cone_mat.emission_energy_multiplier = 0.85
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cone := MeshInstance3D.new()
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.1
	cone_mesh.bottom_radius = 0.6
	cone_mesh.height = 2.7
	cone_mesh.radial_segments = 12
	cone_mesh.material = cone_mat
	cone.mesh = cone_mesh
	cone.position = Vector3(0, 0.55, -3.05)
	cone.rotation.x = -PI / 2.0
	cone.visible = false
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cone)
	var core := MeshInstance3D.new()
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.05
	core_mesh.bottom_radius = 0.3
	core_mesh.height = 2.2
	core_mesh.radial_segments = 10
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.92, 0.65, 0.34)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.8, 0.4)
	core_mat.emission_energy_multiplier = 1.1
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mesh.material = core_mat
	core.mesh = core_mesh
	core.position = Vector3(0, 0.55, -2.85)
	core.rotation.x = -PI / 2.0
	core.visible = false
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	# Directional streak VFX: elongated box particles aligned to their
	# velocity (spark lines + cyan flame streaks), never round bokeh
	# bubbles. Static speedline ribbons + an asphalt boost glow make the
	# boost read in a single still frame.
	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.07, 0.07, 1.5)
	var streak_mat := StandardMaterial3D.new()
	streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_mat.vertex_color_use_as_albedo = true
	streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_mesh.material = streak_mat
	var sparks := CPUParticles3D.new()
	sparks.mesh = streak_mesh
	sparks.amount = 70
	sparks.preprocess = 0.6
	sparks.lifetime = 0.45
	sparks.direction = Vector3(0, 0.32, -1)
	sparks.spread = 26.0
	sparks.initial_velocity_min = 6.0
	sparks.initial_velocity_max = 11.0
	sparks.gravity = Vector3(0, -7, 0)
	sparks.scale_amount_min = 0.35
	sparks.scale_amount_max = 0.7
	sparks.color = Color(1.0, 0.68, 0.22, 0.95)
	sparks.color_ramp = fade_ramp()
	sparks.local_coords = true
	sparks.position = Vector3(0, 0.32, -1.45)
	sparks.emitting = false
	root.add_child(sparks)
	var flame := CPUParticles3D.new()
	flame.mesh = streak_mesh
	flame.amount = 45
	flame.preprocess = 0.55
	flame.lifetime = 0.32
	flame.direction = Vector3(0, 0.12, -1)
	flame.spread = 13.0
	flame.initial_velocity_min = 9.0
	flame.initial_velocity_max = 14.0
	flame.scale_amount_min = 0.55
	flame.scale_amount_max = 0.95
	flame.color = Color(0.4, 0.88, 1.0, 0.6)
	flame.color_ramp = fade_ramp()
	flame.local_coords = true
	flame.position = Vector3(0, 0.5, -1.95)
	flame.emitting = false
	root.add_child(flame)
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.5
	puff_mesh.height = 1.0
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	var puff_mat := StandardMaterial3D.new()
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.vertex_color_use_as_albedo = true
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mesh.material = puff_mat
	var smoke := CPUParticles3D.new()
	smoke.mesh = puff_mesh
	smoke.amount = 26
	smoke.preprocess = 0.7
	smoke.lifetime = 0.7
	smoke.direction = Vector3(0, 0.5, -1)
	smoke.spread = 30.0
	smoke.initial_velocity_min = 2.5
	smoke.initial_velocity_max = 5.0
	smoke.gravity = Vector3(0, 1.0, 0)
	smoke.scale_amount_min = 0.18
	smoke.scale_amount_max = 0.34
	smoke.color = Color(0.72, 0.78, 0.9, 0.13)
	smoke.color_ramp = fade_ramp()
	smoke.position = Vector3(0, 0.3, -1.45)
	smoke.emitting = false
	root.add_child(smoke)
	var spray := CPUParticles3D.new()
	spray.mesh = streak_mesh
	spray.amount = 36
	spray.lifetime = 0.5
	spray.direction = Vector3(0, 1, -1)
	spray.spread = 30.0
	spray.initial_velocity_min = 4.0
	spray.initial_velocity_max = 8.0
	spray.gravity = Vector3(0, -9, 0)
	spray.scale_amount_min = 0.3
	spray.scale_amount_max = 0.6
	spray.color = Color(0.75, 0.92, 1.0, 0.6)
	spray.color_ramp = fade_ramp()
	spray.local_coords = true
	spray.position = Vector3(0, 0.25, -1.6)
	spray.emitting = false
	root.add_child(spray)
	var streaks := Node3D.new()
	streaks.visible = false
	root.add_child(streaks)
	var ribbon_cyan := StandardMaterial3D.new()
	ribbon_cyan.albedo_color = Color(0.45, 0.9, 1.0, 0.38)
	ribbon_cyan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ribbon_cyan.emission_enabled = true
	ribbon_cyan.emission = Color(0.35, 0.85, 1.0)
	ribbon_cyan.emission_energy_multiplier = 0.9
	ribbon_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ribbon_white := StandardMaterial3D.new()
	ribbon_white.albedo_color = Color(0.95, 0.97, 1.0, 0.25)
	ribbon_white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ribbon_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 10:
		var rside := -1.0 if i % 2 == 0 else 1.0
		var rx := rside * (1.6 + 0.38 * float(i % 3))
		var ry := 0.5 + 0.32 * float((i / 2) % 3)
		var rz := -3.3 - 0.65 * float(i % 4)
		var rlen := 1.8 + 0.4 * float(i % 3)
		var ribbon := box(streaks, Vector3(0.035, 0.035, rlen), Vector3(rx, ry, rz),
			ribbon_cyan if i % 3 != 0 else ribbon_white)
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var boost_glow := Node3D.new()
	boost_glow.visible = false
	root.add_child(boost_glow)
	var glow_cyan := StandardMaterial3D.new()
	glow_cyan.albedo_color = Color(0.35, 0.85, 1.0, 0.22)
	glow_cyan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_cyan.emission_enabled = true
	glow_cyan.emission = Color(0.3, 0.8, 1.0)
	glow_cyan.emission_energy_multiplier = 0.9
	glow_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var glow_disc2 := cyl(boost_glow, 1.0, 0.04, Vector3(0, 0.07, -2.1), glow_cyan)
	glow_disc2.scale = Vector3(1.35, 1.0, 2.2)
	glow_disc2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow_orange := StandardMaterial3D.new()
	glow_orange.albedo_color = Color(1.0, 0.6, 0.22, 0.3)
	glow_orange.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_orange.emission_enabled = true
	glow_orange.emission = Color(1.0, 0.55, 0.2)
	glow_orange.emission_energy_multiplier = 0.9
	glow_orange.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var glow_core := cyl(boost_glow, 1.0, 0.04, Vector3(0, 0.09, -2.4), glow_orange)
	glow_core.scale = Vector3(0.95, 1.0, 1.8)
	glow_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"node": root, "wheels": wheels, "lantern": lantern, "flame": flame, "spray": spray,
		"aura": aura, "cone": cone, "core": core, "star_ring": star_ring,
		"sparks": sparks, "smoke": smoke, "streaks": streaks, "tag": tag, "blob": blob,
		"boost_glow": boost_glow}

func reset_race() -> void:
	for r in racers:
		(r["node"] as Node).queue_free()
	racers.clear()
	slicks.clear()
	rockets.clear()
	player_coins = 0
	best_lap = -1.0
	lap_start = 0.0
	race_time = 0.0
	for b in item_boxes:
		b["active"] = true
		(b["node"] as Node3D).visible = true
	for c in coins:
		c["active"] = true
		(c["node"] as Node3D).visible = true
	for i in RACER_COUNT:
		var is_player := i == 0
		var built := build_kart(KART_COLORS[i], CAPTAINS[i], is_player)
		var node: Node3D = built["node"]
		world.add_child(node)
		# Grid: player starts 8th, two columns behind the line.
		var grid_pos := 7 if is_player else (i - 1 if i <= 7 else i)
		var row := grid_pos / 2
		var col := grid_pos % 2
		var s0 := -6.0 - float(row) * 5.2
		var lat0 := -3.1 if col == 0 else 3.1
		var p := pos_at(s0, lat0)
		node.position = p
		var t := tangent_at(s0)
		node.rotation.y = atan2(t.x, t.z)
		racers.append({
			"node": node, "wheels": built["wheels"], "flame": built["flame"],
			"spray": built["spray"], "aura": built["aura"], "cone": built["cone"], "core": built["core"],
			"star_ring": built["star_ring"], "blob": built["blob"],
			"sparks": built["sparks"], "smoke": built["smoke"], "streaks": built["streaks"], "tag": built["tag"],
			"boost_glow": built["boost_glow"],
			"name": CAPTAINS[i], "is_player": is_player,
			"s": s0, "lat": lat0, "speed": 0.0, "heading": atan2(t.x, t.z),
			"lap": 1, "checkpoint": 0, "item": -1, "boost_t": 0.0, "shield_t": 0.0,
			"spin_t": 0.0, "star_t": 0.0, "wings_t": 0.0, "slow_t": 0.0, "magnet_t": 0.0,
			"finished": false, "finish_time": 0.0, "coins": 0,
			"skill": rng.randf_range(0.94, 1.02), "lane": lat0,
			"lane_t": rng.randf_range(1.0, 3.0), "drift": 0.0, "drift_dir": 0.0,
			"item_cd": rng.randf_range(2.0, 6.0), "pos_rank": grid_pos + 1,
			"vy": 0.0, "air_y": 0.0,
		})
	update_ranks()

func progress_of(r: Dictionary) -> float:
	return float(r["s"]) + float(int(r["lap"]) - 1) * track_len

func update_ranks() -> void:
	var order: Array[int] = []
	for i in racers.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ra := racers[a]
		var rb := racers[b]
		if ra["finished"] and rb["finished"]:
			return float(ra["finish_time"]) < float(rb["finish_time"])
		if ra["finished"] != rb["finished"]:
			return bool(ra["finished"])
		return progress_of(ra) > progress_of(rb))
	for rank in order.size():
		racers[order[rank]]["pos_rank"] = rank + 1

func player() -> Dictionary:
	return racers[0]

func give_item(r: Dictionary) -> void:
	var rank := int(r["pos_rank"])
	var pool: Array[int]
	if rank <= 2:
		pool = [2, 1, 4, 6]
	elif rank <= 6:
		pool = [0, 2, 3, 4, 6, 8]
	else:
		pool = [0, 0, 3, 5, 7, 8, 3]
	r["item"] = pool[rng.randi() % pool.size()]
	if r["is_player"]:
		show_msg("Item: " + ITEM_NAMES[int(r["item"])] + "  [Space / E]")
		play_tone(880.0, 0.12, 0.25)

func use_item(r: Dictionary) -> void:
	var item := int(r["item"])
	if item < 0 or r["finished"]:
		return
	r["item"] = -1
	match item:
		0:
			r["boost_t"] = maxf(float(r["boost_t"]), 2.6)
		1:
			r["shield_t"] = 9.0
		2:
			spawn_slick(r)
		3:
			spawn_rocket(r)
		4:
			r["magnet_t"] = 8.0
		5:
			r["star_t"] = 7.0
			r["boost_t"] = maxf(float(r["boost_t"]), 7.0)
		6:
			spawn_bomb(r)
		7:
			r["wings_t"] = 6.0
			r["vy"] = 7.5
		8:
			for o in racers:
				if o != r and not o["finished"]:
					o["slow_t"] = 3.2
			if r["is_player"]:
				show_msg("Slow Bell rings over the canal!")
	if r["is_player"]:
		play_tone(660.0, 0.14, 0.25)

func spawn_slick(r: Dictionary) -> void:
	var node := cyl(world, 1.7, 0.12, (r["node"] as Node3D).position + Vector3(0, 0.1, 0),
		mat(Color(0.08, 0.08, 0.22), 0.5, 0.2))
	slicks.append({"node": node, "s": float(r["s"]), "lat": float(r["lat"]),
		"owner": r["name"], "ttl": 22.0})

func spawn_rocket(r: Dictionary) -> void:
	var node := Node3D.new()
	node.position = (r["node"] as Node3D).position + Vector3(0, 1.1, 0)
	world.add_child(node)
	sphere(node, 0.42, Vector3.ZERO, mat(Color(1.0, 0.45, 0.2), 3.0), 1.3)
	var trail := CPUParticles3D.new()
	trail.amount = 36
	trail.lifetime = 0.5
	trail.direction = Vector3(0, 0, -1)
	trail.spread = 20.0
	trail.initial_velocity_min = 4.0
	trail.initial_velocity_max = 7.0
	trail.scale_amount_min = 0.14
	trail.scale_amount_max = 0.3
	trail.color = Color(1.0, 0.75, 0.35, 0.9)
	node.add_child(trail)
	rockets.append({"node": node, "s": float(r["s"]) + 3.0, "lat": float(r["lat"]),
		"owner": r["name"], "ttl": 7.0})

func spawn_bomb(r: Dictionary) -> void:
	# Lantern bomb: arcs ahead and bursts, spinning nearby rivals.
	var target_s := float(r["s"]) + 26.0
	var p := pos_at(target_s, float(r["lat"]))
	var node := sphere(world, 0.8, p + Vector3(0, 2.2, 0), mat(Color(1.0, 0.5, 0.2), 2.8), 1.25)
	slicks.append({"node": node, "s": target_s, "lat": float(r["lat"]),
		"owner": r["name"], "ttl": 1.1, "bomb": true})

func hit_racer(r: Dictionary, source: String) -> void:
	if r["finished"] or float(r["spin_t"]) > 0.0:
		return
	if float(r["star_t"]) > 0.0:
		return
	if float(r["shield_t"]) > 0.0:
		r["shield_t"] = 0.0
		if r["is_player"]:
			show_msg("Paper Shield pops — saved!")
		return
	r["spin_t"] = 1.5
	r["speed"] = float(r["speed"]) * 0.25
	if r["is_player"]:
		shake = 0.55
		show_msg("Spun out by " + source + "!")
		play_tone(180.0, 0.3, 0.3)

func show_msg(text: String) -> void:
	lbl_msg.text = text
	msg_t = 2.6
	# Toast hugs its text: measure the string and centre a panel just wider
	# than it, instead of a fixed half-screen bar for a two-word message.
	var font := lbl_msg.get_theme_default_font()
	var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var w := clampf(text_w + 48.0, 200.0, 680.0)
	var x := (1280.0 - w) * 0.5
	var show := text != "" and not (finish_panel and finish_panel.visible)
	if msg_panel:
		msg_panel.position = Vector2(x, 594)
		msg_panel.size = Vector2(w, 44)
		msg_rim.position = Vector2(x - 1, 593)
		msg_rim.size = Vector2(w + 2, 46)
		msg_panel.visible = show
		msg_rim.visible = show
	lbl_msg.position = Vector2(x + 10, 602)
	lbl_msg.size = Vector2(w - 20, 36)
	lbl_msg.visible = show

func ordinal(n: int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
		_: return str(n) + "th"

func fmt_time(t: float) -> String:
	if t < 0.0:
		return "--:--.--"
	var m := int(t) / 60
	var sec := t - float(m * 60)
	return "%d:%05.2f" % [m, sec]

func curvature_ahead(s: float, dist: float) -> float:
	var a := tangent_at(s)
	var b := tangent_at(s + dist)
	return a.angle_to(b)

func ai_top_speed(r: Dictionary) -> float:
	var base: float = [27.5, 30.5, 33.5][difficulty]
	var top: float = base * float(r["skill"])
	# Gentle rubber-banding keeps the pack honest but beatable.
	var gap := progress_of(r) - progress_of(player())
	if gap > 90.0:
		top *= 0.92
	elif gap < -90.0:
		top *= 1.08
	if float(r["boost_t"]) > 0.0:
		top *= 1.42
	if float(r["slow_t"]) > 0.0:
		top *= 0.62
	return top

func update_ai(r: Dictionary, dt: float) -> void:
	var node: Node3D = r["node"]
	r["lane_t"] = float(r["lane_t"]) - dt
	if float(r["lane_t"]) <= 0.0:
		r["lane_t"] = rng.randf_range(1.6, 4.0)
		r["lane"] = rng.randf_range(-4.4, 4.4)
	# Avoid the kart directly ahead.
	for o in racers:
		if o == r:
			continue
		var ds := progress_of(o) - progress_of(r)
		if ds > 0.0 and ds < 7.0 and absf(float(o["lat"]) - float(r["lat"])) < 1.9:
			r["lane"] = clampf(float(r["lat"]) + (2.6 if float(r["lat"]) >= float(o["lat"]) else -2.6), -4.8, 4.8)
	var curve := curvature_ahead(float(r["s"]), 26.0)
	var target := ai_top_speed(r) * clampf(1.0 - curve * 0.55, 0.52, 1.0)
	if float(r["spin_t"]) > 0.0:
		target = 2.0
	var accel := 13.0 if float(r["speed"]) < target else 26.0
	r["speed"] = move_toward(float(r["speed"]), target, accel * dt)
	r["lat"] = move_toward(float(r["lat"]), float(r["lane"]), dt * 3.2)
	r["s"] = float(r["s"]) + float(r["speed"]) * dt
	place_on_track(r, dt)
	r["item_cd"] = float(r["item_cd"]) - dt
	if int(r["item"]) >= 0 and float(r["item_cd"]) <= 0.0:
		use_item(r)
		r["item_cd"] = rng.randf_range(3.0, 7.0)

func place_on_track(r: Dictionary, dt: float) -> void:
	var node: Node3D = r["node"]
	var p := pos_at(float(r["s"]), float(r["lat"]))
	var t := tangent_at(float(r["s"]))
	var spin := 0.0
	if float(r["spin_t"]) > 0.0:
		spin = float(r["spin_t"]) * 9.0
	node.position = p + Vector3(0, float(r["air_y"]), 0)
	node.rotation.y = atan2(t.x, t.z) + spin
	node.rotation.z = clampf((float(r["lane"]) - float(r["lat"])) * 0.03, -0.14, 0.14)
	spin_wheels(r, dt)

func spin_wheels(r: Dictionary, dt: float) -> void:
	# Contact shadow stays glued to the road and shrinks as the kart lifts.
	var blob := r["blob"] as Node3D
	var air := float(r["air_y"])
	blob.position.y = 0.06 - air
	var shrink := clampf(1.0 - air * 0.09, 0.55, 1.0)
	blob.scale = Vector3(shrink, 1.0, shrink)
	for w in r["wheels"]:
		(w as Node3D).rotate_object_local(Vector3.RIGHT, float(r["speed"]) * dt / 0.46)
	var boosting := float(r["boost_t"]) > 0.0 and not bool(r["finished"])
	(r["flame"] as CPUParticles3D).emitting = boosting
	(r["cone"] as MeshInstance3D).visible = false
	(r["core"] as MeshInstance3D).visible = false
	var sring := r["star_ring"] as Node3D
	sring.visible = float(r["star_t"]) > 0.0
	if sring.visible:
		sring.rotation.y += dt * 5.0
	var drifting_now := float(r["drift"]) > 0.05 and not bool(r["finished"])
	(r["sparks"] as CPUParticles3D).emitting = drifting_now
	(r["smoke"] as CPUParticles3D).emitting = drifting_now
	(r["streaks"] as Node3D).visible = boosting or drifting_now
	(r["boost_glow"] as Node3D).visible = boosting
	var aura := r["aura"] as MeshInstance3D
	if float(r["star_t"]) > 0.0:
		aura.visible = true
		(aura.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.8, 0.3, 0.11)
		(aura.material_override as StandardMaterial3D).emission = Color(1.0, 0.75, 0.25)
	elif float(r["shield_t"]) > 0.0:
		aura.visible = true
		(aura.material_override as StandardMaterial3D).albedo_color = Color(0.45, 0.8, 1.0, 0.15)
		(aura.material_override as StandardMaterial3D).emission = Color(0.4, 0.75, 1.0)
	else:
		aura.visible = false
	(r["spray"] as CPUParticles3D).emitting = float(r["speed"]) > 16.0 and absf(float(r["lat"])) > ROAD_HALF - 0.5

func spawn_skid(at: Vector3, yaw: float) -> void:
	if skid_mat == null or world == null:
		return
	var mark := box(world, Vector3(0.46, 0.03, 2.9), at + Vector3(0, 0.04, 0), skid_mat, yaw)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skid_marks.append(mark)
	if skid_marks.size() > 260:
		var old := skid_marks.pop_front() as MeshInstance3D
		if is_instance_valid(old):
			old.queue_free()

func update_player(dt: float) -> void:
	var r := player()
	var node: Node3D = r["node"]
	var throttle := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		throttle = 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		throttle = -0.55
	var steer := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer -= 1.0
	# Mouse steering: hold left button and lean toward the cursor side.
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var vp := get_viewport().get_visible_rect().size
		var mx := get_viewport().get_mouse_position().x / maxf(vp.x, 1.0)
		steer += clampf((0.5 - mx) * 2.4, -1.0, 1.0)
		throttle = maxf(throttle, 0.85)
	var drifting := (Input.is_key_pressed(KEY_SHIFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) \
		and absf(steer) > 0.25 and float(r["speed"]) > 15.0
	var top := 31.5
	if float(r["boost_t"]) > 0.0:
		top = 44.0
	if float(r["slow_t"]) > 0.0:
		top *= 0.62
	var offroad := absf(float(r["lat"])) > ROAD_HALF
	if offroad and float(r["wings_t"]) <= 0.0:
		top = minf(top, 15.0)
	if float(r["spin_t"]) > 0.0:
		throttle = 0.0
		steer = 0.0
	if throttle > 0.0:
		r["speed"] = move_toward(float(r["speed"]), top, 17.0 * dt)
	elif throttle < 0.0:
		r["speed"] = move_toward(float(r["speed"]), -9.0, 20.0 * dt)
	else:
		r["speed"] = move_toward(float(r["speed"]), 0.0, 7.0 * dt)
	# Slipstream: tuck in behind a rival for a tow.
	var slip := false
	for o in racers:
		if o == r:
			continue
		var ds := progress_of(o) - progress_of(r)
		if ds > 2.0 and ds < 13.0 and absf(float(o["lat"]) - float(r["lat"])) < 1.7:
			slip = true
	if slip and float(r["speed"]) > 18.0:
		r["speed"] = minf(float(r["speed"]) + 9.0 * dt, top + 5.0)
	# Drift: charge, then release for a boost.
	if drifting:
		if float(r["drift"]) == 0.0:
			r["drift_dir"] = signf(steer)
		r["drift"] = float(r["drift"]) + dt
		r["heading"] = float(r["heading"]) + steer * 1.85 * dt * clampf(float(r["speed"]) / 26.0, 0.3, 1.15)
	else:
		if float(r["drift"]) > 0.85:
			r["boost_t"] = maxf(float(r["boost_t"]), 1.5 + minf(float(r["drift"]), 2.2))
			show_msg("Drift boost!")
			play_tone(990.0, 0.16, 0.22)
		r["drift"] = 0.0
		r["heading"] = float(r["heading"]) + steer * 1.35 * dt * clampf(float(r["speed"]) / 26.0, 0.25, 1.1) \
			* (1.0 if float(r["speed"]) >= 0.0 else -1.0)
	var fwd := Vector3(sin(float(r["heading"])), 0, cos(float(r["heading"])))
	var p := node.position + fwd * float(r["speed"]) * dt
	# Keep the kart in the world; deep water respawns on the causeway.
	var s_new := nearest_s(p, float(r["s"]))
	var lat_new := lateral_of(p, s_new)
	if absf(lat_new) > 26.0:
		p = pos_at(s_new, clampf(lat_new, -4.0, 4.0))
		r["speed"] = float(r["speed"]) * 0.4
		show_msg("Fished out of the canal!")
		s_new = nearest_s(p, float(r["s"]))
		lat_new = lateral_of(p, s_new)
	r["s"] = s_new
	r["lat"] = lat_new
	var ground := pos_at(s_new, lat_new)
	r["air_y"] = maxf(float(r["air_y"]) + float(r["vy"]) * dt, 0.0)
	if float(r["air_y"]) > 0.0 or float(r["vy"]) > 0.0:
		r["vy"] = float(r["vy"]) - 22.0 * dt
		if float(r["air_y"]) <= 0.0:
			r["vy"] = 0.0
			r["air_y"] = 0.0
	node.position = Vector3(p.x, ground.y + float(r["air_y"]), p.z)
	var spin := float(r["spin_t"]) * 9.0 if float(r["spin_t"]) > 0.0 else 0.0
	var slip_angle := 0.0
	if drifting:
		slip_angle = float(r["drift_dir"]) * 0.42
		if frames % 3 == 0:
			var rb := Basis(Vector3.UP, float(r["heading"]))
			for wx in [-0.95, 0.95]:
				spawn_skid(node.position + rb * Vector3(wx, 0, -1.15), float(r["heading"]) + slip_angle)
	node.rotation.y = float(r["heading"]) + spin + slip_angle
	node.rotation.z = clampf(-steer * 0.09, -0.12, 0.12) + (0.1 if drifting else 0.0)
	spin_wheels(r, dt)
	var t := tangent_at(s_new)
	wrong_way = fwd.dot(t) < -0.35 and float(r["speed"]) > 4.0
	if Input.is_key_pressed(KEY_R):
		respawn_player()

func respawn_player() -> void:
	var r := player()
	var s := float(r["s"])
	(r["node"] as Node3D).position = pos_at(s, 0.0)
	var t := tangent_at(s)
	r["heading"] = atan2(t.x, t.z)
	r["speed"] = 6.0
	r["lat"] = 0.0
	show_msg("Back on the causeway")

func check_progress(r: Dictionary) -> void:
	# Checkpoints at quarters; crossing start with all four = a lap.
	var frac := fposmod(float(r["s"]), track_len) / track_len
	var cp := int(frac * 4.0) % 4
	if cp == (int(r["checkpoint"]) + 1) % 4:
		r["checkpoint"] = cp
		if cp == 0 and float(r["s"]) > track_len * 0.5:
			r["lap"] = int(r["lap"]) + 1
			r["s"] = float(r["s"]) - track_len
			if r["is_player"]:
				var lap_time := race_time - lap_start
				lap_start = race_time
				if best_lap < 0.0 or lap_time < best_lap:
					best_lap = lap_time
				if int(r["lap"]) <= TOTAL_LAPS:
					show_msg("Lap " + str(int(r["lap"])) + " / " + str(TOTAL_LAPS)
						+ "  —  " + fmt_time(lap_time))
					play_tone(1175.0, 0.18, 0.25)
			if int(r["lap"]) > TOTAL_LAPS and not r["finished"]:
				r["finished"] = true
				r["finish_time"] = race_time
				if r["is_player"]:
					finish_race()

func check_pickups(r: Dictionary) -> void:
	for b in item_boxes:
		if not b["active"] or int(r["item"]) >= 0:
			continue
		var ds := absf(fposmod(float(b["s"]) - float(r["s"]) + track_len * 0.5, track_len) - track_len * 0.5)
		if ds < 2.6 and absf(float(b["lat"]) - float(r["lat"])) < 2.4:
			b["active"] = false
			b["respawn"] = 6.0
			(b["node"] as Node3D).visible = false
			give_item(r)
	for c in coins:
		if not c["active"]:
			continue
		var ds := absf(fposmod(float(c["s"]) - float(r["s"]) + track_len * 0.5, track_len) - track_len * 0.5)
		var reach := 5.5 if float(r["magnet_t"]) > 0.0 else 2.2
		if ds < reach and absf(float(c["lat"]) - float(r["lat"])) < reach:
			c["active"] = false
			(c["node"] as Node3D).visible = false
			r["coins"] = int(r["coins"]) + 1
			if r["is_player"]:
				player_coins += 1
				play_tone(1568.0, 0.08, 0.16)

func update_hazards(dt: float) -> void:
	for i in range(slicks.size() - 1, -1, -1):
		var sl := slicks[i]
		sl["ttl"] = float(sl["ttl"]) - dt
		if sl.get("bomb", false) and float(sl["ttl"]) <= 0.0:
			for r in racers:
				if r["name"] == sl["owner"]:
					continue
				var ds := absf(progress_of(r) - (float(sl["s"]) + float(int(r["lap"]) - 1) * track_len))
				if ds < 9.0 and absf(float(r["lat"]) - float(sl["lat"])) < 6.0:
					hit_racer(r, "a Lantern Bomb")
			spawn_firework((sl["node"] as Node3D).position + Vector3(0, 3, 0))
		if float(sl["ttl"]) <= 0.0:
			(sl["node"] as Node).queue_free()
			slicks.remove_at(i)
			continue
		if not sl.get("bomb", false):
			for r in racers:
				if r["name"] == sl["owner"] and float(sl["ttl"]) > 20.0:
					continue
				var ds := absf(fposmod(float(sl["s"]) - float(r["s"]) + track_len * 0.5, track_len) - track_len * 0.5)
				if ds < 2.2 and absf(float(sl["lat"]) - float(r["lat"])) < 2.2:
					hit_racer(r, "Ink Slick")
	for i in range(rockets.size() - 1, -1, -1):
		var rk := rockets[i]
		rk["ttl"] = float(rk["ttl"]) - dt
		rk["s"] = float(rk["s"]) + 46.0 * dt
		# Home toward the nearest racer ahead of the owner.
		var best: Dictionary = {}
		var best_ds := 60.0
		for r in racers:
			if r["name"] == rk["owner"] or r["finished"]:
				continue
			var ds := fposmod(float(r["s"]) - float(rk["s"]) + track_len * 0.5, track_len) - track_len * 0.5
			if ds > -2.0 and ds < best_ds:
				best_ds = ds
				best = r
		if not best.is_empty():
			rk["lat"] = move_toward(float(rk["lat"]), float(best["lat"]), dt * 9.0)
			if best_ds < 2.4 and absf(float(best["lat"]) - float(rk["lat"])) < 2.4:
				hit_racer(best, "a Firework Rocket")
				spawn_firework((rk["node"] as Node3D).position)
				rk["ttl"] = 0.0
		var node: Node3D = rk["node"]
		node.position = pos_at(float(rk["s"]), float(rk["lat"])) + Vector3(0, 1.1, 0)
		var t := tangent_at(float(rk["s"]))
		node.rotation.y = atan2(t.x, t.z)
		if float(rk["ttl"]) <= 0.0:
			node.queue_free()
			rockets.remove_at(i)
	for b in item_boxes:
		if not b["active"]:
			b["respawn"] = float(b["respawn"]) - dt
			if float(b["respawn"]) <= 0.0:
				b["active"] = true
				(b["node"] as Node3D).visible = true
		else:
			(b["node"] as Node3D).rotate_y(dt * 2.4)
			(b["node"] as Node3D).position.y = pos_at(float(b["s"])).y + 1.25 + sin(race_time * 3.0 + float(b["s"])) * 0.22
	for c in coins:
		if c["active"]:
			(c["node"] as Node3D).rotate_y(dt * 3.0)

func kart_collisions() -> void:
	# Rival-vs-rival separation so the pack never stacks through itself.
	for i in racers.size():
		for j in range(i + 1, racers.size()):
			var a := racers[i]
			var b := racers[j]
			var ds := float(a["s"]) - float(b["s"])
			var dl := float(a["lat"]) - float(b["lat"])
			if absf(ds) < 2.6 and absf(dl) < 1.8 and absf(ds) + absf(dl) > 0.01:
				var push := 0.9 if dl >= 0.0 else -0.9
				a["lat"] = clampf(float(a["lat"]) + push * 0.016, -5.2, 5.2)
				b["lat"] = clampf(float(b["lat"]) - push * 0.016, -5.2, 5.2)
	var r := player()
	if float(r["star_t"]) > 0.0:
		for o in racers:
			if o == r:
				continue
			if (o["node"] as Node3D).position.distance_to((r["node"] as Node3D).position) < 2.6:
				hit_racer(o, "the Golden Star")
	for o in racers:
		if o == r:
			continue
		var d := (o["node"] as Node3D).position.distance_to((r["node"] as Node3D).position)
		if d < 2.3 and d > 0.001:
			var push := ((r["node"] as Node3D).position - (o["node"] as Node3D).position).normalized()
			(r["node"] as Node3D).position += push * (2.3 - d) * 0.6
			r["speed"] = float(r["speed"]) * 0.92
			o["speed"] = float(o["speed"]) * 0.96

func spawn_firework(at: Vector3) -> void:
	var cols := [Color(1, 0.55, 0.3), Color(1, 0.85, 0.4), Color(0.5, 0.9, 1), Color(0.95, 0.5, 0.85)]
	var p := CPUParticles3D.new()
	p.amount = 90
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = 1.5
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = 9.0
	p.initial_velocity_max = 16.0
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.14
	p.scale_amount_max = 0.3
	p.color = cols[rng.randi() % cols.size()]
	p.position = at
	world.add_child(p)
	p.emitting = true
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(p.queue_free)

func make_label(text: String, size: int, pos: Vector2, color := Color.WHITE,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.05, 0.1, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.position = pos
	l.horizontal_alignment = align
	hud.add_child(l)
	return l

func hud_panel(pos: Vector2, size: Vector2, alpha := 0.52) -> ColorRect:
	# Translucent backing: just enough contrast for the text (plus its drop
	# shadow) without walling off a third of the screen; hairline gold rim.
	var rim := ColorRect.new()
	rim.color = Color(1.0, 0.72, 0.35, 0.7)
	rim.position = pos - Vector2(1, 1)
	rim.size = size + Vector2(2, 2)
	hud.add_child(rim)
	hud_panels.append(rim)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.06, 0.12, alpha)
	bg.position = pos
	bg.size = size
	hud.add_child(bg)
	var strip := ColorRect.new()
	strip.color = Color(0.85, 0.3, 0.16, 0.9)
	strip.position = Vector2.ZERO
	strip.size = Vector2(size.x, 4)
	bg.add_child(strip)
	var strip2 := ColorRect.new()
	strip2.color = Color(1.0, 0.72, 0.35, 0.9)
	strip2.position = Vector2(0, 4)
	strip2.size = Vector2(size.x, 2)
	bg.add_child(strip2)
	hud_panels.append(bg)
	return bg

func build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	hud_panel(Vector2(14, 10), Vector2(298, 136), 0.55)
	lbl_pos = make_label("8th / 12", 52, Vector2(28, 12), Color(1, 0.85, 0.45))
	lbl_lap = make_label("LAP 1/3", 28, Vector2(30, 76))
	lbl_time = make_label("0:00.00", 24, Vector2(30, 110), Color(0.85, 0.93, 1))
	item_panel = hud_panel(Vector2(16, 642), Vector2(302, 64), 0.55)
	item_icon = ItemIcon.new()
	item_icon.position = Vector2(24, 648)
	item_icon.size = Vector2(52, 52)
	hud.add_child(item_icon)
	lbl_item = make_label("ITEM  —", 26, Vector2(88, 658), Color(0.6, 0.95, 1))
	hud_panel(Vector2(1112, 650), Vector2(152, 56), 0.55)
	lbl_speed = make_label("0 km/h", 30, Vector2(1128, 660), Color(1, 0.9, 0.7))
	# Cover key art: title block at the TOP over a dark scrim, so the text
	# never collides with the hero kart in the lower frame.
	cover_scrim = ColorRect.new()
	cover_scrim.color = Color(0.02, 0.05, 0.12, 0.48)
	cover_scrim.position = Vector2(0, 0)
	cover_scrim.size = Vector2(1280, 186)
	cover_scrim.visible = false
	hud.add_child(cover_scrim)
	cover_logo = LogoMark.new()
	cover_logo.position = Vector2(34, 18)
	cover_logo.size = Vector2(132, 132)
	cover_logo.visible = false
	hud.add_child(cover_logo)
	lbl_title = make_label("TIDAL LANTERN GP", 76, Vector2(184, 26), Color(1, 0.82, 0.45))
	lbl_title.add_theme_color_override("font_outline_color", Color(0.45, 0.14, 0.06))
	lbl_title.add_theme_constant_override("outline_size", 10)
	lbl_subtitle = make_label(
		"12 lantern karts · 4 canal tracks · 9 festival items · 3 laps · drift boost · slipstream",
		27, Vector2(188, 118), Color(0.92, 0.95, 1))
	cover_rule = ColorRect.new()
	cover_rule.color = Color(1.0, 0.72, 0.35, 0.85)
	cover_rule.position = Vector2(188, 160)
	cover_rule.size = Vector2(760, 4)
	cover_rule.visible = false
	hud.add_child(cover_rule)
	lbl_title.visible = false
	lbl_subtitle.visible = false
	tower_bg = hud_panel(Vector2(1068, 10), Vector2(198, 354), 0.55)
	lbl_tower = make_label("", 17, Vector2(1080, 16), Color(0.92, 0.95, 1))
	lbl_center = make_label("", 96, Vector2(440, 250), Color(1, 0.85, 0.45),
		HORIZONTAL_ALIGNMENT_CENTER)
	lbl_center.size = Vector2(400, 130)
	hud_panel(Vector2(460, 594), Vector2(360, 44), 0.45)
	msg_panel = hud_panels[hud_panels.size() - 1]
	msg_rim = hud_panels[hud_panels.size() - 2]
	msg_panel.visible = false
	msg_rim.visible = false
	lbl_msg = make_label("", 26, Vector2(470, 602), Color(1, 0.92, 0.75),
		HORIZONTAL_ALIGNMENT_CENTER)
	lbl_msg.size = Vector2(340, 36)
	minimap = Minimap.new()
	minimap.position = Vector2(20, 476)
	minimap.size = Vector2(150, 150)
	hud.add_child(minimap)
	build_finish_panel()
	build_menu()

func build_finish_panel() -> void:
	# Results / podium screen shown the moment the player crosses the line:
	# final position, total time, best lap (the same best_lap the HUD reads),
	# a three-step podium and the full 12-kart classification.
	finish_scrim = ColorRect.new()
	finish_scrim.color = Color(0.02, 0.04, 0.1, 0.3)
	finish_scrim.position = Vector2.ZERO
	finish_scrim.size = Vector2(1280, 720)
	finish_scrim.visible = false
	hud.add_child(finish_scrim)
	finish_panel = PanelContainer.new()
	finish_panel.position = Vector2(320, 70)
	finish_panel.size = Vector2(640, 452)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.08, 0.15, 0.9)
	style.border_color = Color(1.0, 0.72, 0.35, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(22)
	finish_panel.add_theme_stylebox_override("panel", style)
	finish_panel.visible = false
	hud.add_child(finish_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	finish_panel.add_child(vbox)
	var lantern_row := Label.new()
	lantern_row.text = "●   ●   ●   ●   ●   ●   ●"
	lantern_row.add_theme_font_size_override("font_size", 20)
	lantern_row.add_theme_color_override("font_color", Color(1.0, 0.62, 0.28))
	lantern_row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lantern_row)
	finish_title = Label.new()
	finish_title.add_theme_font_size_override("font_size", 42)
	finish_title.add_theme_color_override("font_color", Color(1, 0.82, 0.45))
	finish_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(finish_title)
	finish_subtitle = Label.new()
	finish_subtitle.add_theme_font_size_override("font_size", 23)
	finish_subtitle.add_theme_color_override("font_color", Color(0.9, 0.94, 1))
	finish_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(finish_subtitle)
	podium_view = PodiumView.new()
	podium_view.custom_minimum_size = Vector2(596, 172)
	vbox.add_child(podium_view)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 36)
	vbox.add_child(cols)
	finish_results_l = Label.new()
	finish_results_r = Label.new()
	for lbl in [finish_results_l, finish_results_r]:
		lbl.add_theme_font_size_override("font_size", 19)
		lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(lbl)
	var footer := Label.new()
	footer.text = "[Enter] Race this canal again    ·    [Esc] Menu — pick another canal"
	footer.add_theme_font_size_override("font_size", 17)
	footer.add_theme_color_override("font_color", Color(0.7, 0.82, 0.92))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(footer)

func set_race_hud_visible(v: bool) -> void:
	# The whole race HUD (position, lap/time, tower, minimap, item slot,
	# speedometer, toast) goes away while the finish panel is up, so the
	# results are never duplicated by the live HUD behind the modal.
	for panel in hud_panels:
		panel.visible = v
	if not v or lbl_msg.text == "":
		if msg_panel:
			msg_panel.visible = false
			msg_rim.visible = false
	for lbl in [lbl_pos, lbl_lap, lbl_time, lbl_item, lbl_speed, lbl_tower, lbl_center]:
		(lbl as Label).visible = v
	lbl_msg.visible = v and lbl_msg.text != ""
	item_icon.visible = v
	minimap.visible = v

func show_finish_panel() -> void:
	update_ranks()
	var order: Array[int] = []
	for i in racers.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return int(racers[a]["pos_rank"]) < int(racers[b]["pos_rank"]))
	var r := player()
	var rank := int(r["pos_rank"])
	var total := float(r["finish_time"]) if float(r["finish_time"]) > 0.0 else race_time
	finish_title.text = "FINISH — " + ordinal(rank) + " OF 12"
	finish_subtitle.text = track_name + " · total " + fmt_time(total) \
		+ " · best lap " + fmt_time(best_lap) + " · " + str(player_coins) + " coins"
	var pv := podium_view as PodiumView
	# Display order 2nd, 1st, 3rd, each kart in its captain's colour.
	pv.names = [SHORT_NAMES[order[1]], SHORT_NAMES[order[0]], SHORT_NAMES[order[2]]]
	pv.kart_colors = [KART_COLORS[order[1]], KART_COLORS[order[0]], KART_COLORS[order[2]]]
	pv.queue_redraw()
	var left: Array[String] = []
	var right: Array[String] = []
	for pos in order.size():
		var o := racers[order[pos]]
		var line: String = str(pos + 1) + ". " + SHORT_NAMES[order[pos]]
		if o["finished"]:
			line += "  " + fmt_time(float(o["finish_time"]))
		else:
			line += "  still racing"
		if o["is_player"]:
			line = "> " + line
		(left if pos < 6 else right).append(line)
	finish_results_l.text = "\n".join(left)
	finish_results_r.text = "\n".join(right)
	lbl_msg.text = ""
	set_race_hud_visible(false)
	finish_scrim.visible = true
	finish_panel.visible = true

func build_menu() -> void:
	menu_panel = PanelContainer.new()
	menu_panel.position = Vector2(300, 70)
	menu_panel.size = Vector2(680, 580)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.1, 0.17, 0.92)
	style.border_color = Color(1.0, 0.62, 0.28)
	style.set_border_width_all(3)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(28)
	menu_panel.add_theme_stylebox_override("panel", style)
	hud.add_child(menu_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	menu_panel.add_child(vbox)
	var title := Label.new()
	title.text = "TIDAL LANTERN GP"
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color(1, 0.82, 0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var sub := Label.new()
	sub.text = "12 lantern karts · 4 canal tracks · 9 festival items · 3 laps\nDrift the dockside corners, ride the slipstream, cross first."
	sub.add_theme_font_size_override("font_size", 21)
	sub.add_theme_color_override("font_color", Color(0.88, 0.93, 1))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)
	var defs := tracks()
	for i in defs.size():
		var b := Button.new()
		b.text = str(i + 1) + ".  " + defs[i]["name"] + " — " + defs[i]["sub"]
		b.add_theme_font_size_override("font_size", 25)
		b.pressed.connect(func() -> void: start_race(i))
		vbox.add_child(b)
	var diff := Button.new()
	diff.text = "Rivals: Festival  (click to change)"
	diff.add_theme_font_size_override("font_size", 23)
	diff.pressed.connect(func() -> void:
		difficulty = (difficulty + 1) % 3
		diff.text = "Rivals: " + ["Gentle", "Festival", "Monsoon"][difficulty] + "  (click to change)")
	vbox.add_child(diff)
	var help := Label.new()
	help.text = "W/Up drive · A D steer · Shift drift (release = boost) · Space/E item\nMouse: hold left to drive+steer, right to drift · R respawn · Esc menu"
	help.add_theme_font_size_override("font_size", 19)
	help.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(help)

func start_race(idx: int) -> void:
	track_index = idx
	build_world()
	reset_race()
	setup_minimap()
	menu_panel.visible = false
	finish_panel.visible = false
	finish_scrim.visible = false
	set_race_hud_visible(true)
	state = "countdown"
	countdown_t = 3.6
	countdown_beep = 4
	lbl_center.text = ""
	show_msg(track_name + " — 3 laps, 12 karts. Good luck, captain!")

func setup_minimap() -> void:
	var min_x := 1e9
	var max_x := -1e9
	var min_z := 1e9
	var max_z := -1e9
	for p in samples:
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_z = minf(min_z, p.z)
		max_z = maxf(max_z, p.z)
	var mm := minimap as Minimap
	mm.pts.clear()
	for i in range(0, SAMPLES, 6):
		var p := samples[i]
		mm.pts.append(Vector2(
			14.0 + (p.x - min_x) / maxf(max_x - min_x, 1.0) * 122.0,
			14.0 + (p.z - min_z) / maxf(max_z - min_z, 1.0) * 122.0))
	mm.set_meta("bounds", [min_x, max_x, min_z, max_z])

func update_hud() -> void:
	if racers.is_empty():
		return
	var r := player()
	lbl_pos.text = ordinal(int(r["pos_rank"])) + " / 12"
	lbl_lap.text = "LAP " + str(mini(int(r["lap"]), TOTAL_LAPS)) + "/" + str(TOTAL_LAPS) \
		+ "   coins " + str(player_coins)
	lbl_time.text = fmt_time(race_time) + ("   best " + fmt_time(best_lap) if best_lap > 0 else "")
	var item := int(r["item"])
	lbl_item.text = "ITEM  " + (ITEM_ICONS[item] if item >= 0 else "—") \
		+ ("   GUARDED" if float(r["shield_t"]) > 0 else "") \
		+ ("   INVINCIBLE!" if float(r["star_t"]) > 0 else "")
	var icon := item_icon as ItemIcon
	if icon.item != item:
		icon.item = item
		icon.queue_redraw()
	lbl_speed.text = str(int(absf(float(r["speed"])) * 3.6)) + " km/h"
	var lines: Array[String] = []
	var order: Array[int] = []
	for i in racers.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return int(racers[a]["pos_rank"]) < int(racers[b]["pos_rank"]))
	for i in order:
		var o := racers[i]
		var marker := ">" if o["is_player"] else " "
		lines.append(marker + str(int(o["pos_rank"])) + ". " + SHORT_NAMES[racers.find(o)])
	lbl_tower.text = "\n".join(lines)
	if wrong_way and state == "race":
		lbl_center.text = "WRONG WAY"
		lbl_center.add_theme_font_size_override("font_size", 54)
	elif state != "countdown" and state != "finished":
		lbl_center.text = ""
	# Rival name tags only near the player: no clutter at the horizon.
	var ppos: Vector3 = (r["node"] as Node3D).position
	for o in racers:
		if o["tag"] != null:
			(o["tag"] as Label3D).visible = shot_mode != "cover" and state != "finished" and \
				(o["node"] as Node3D).position.distance_to(ppos) < 40.0
	var mm := minimap as Minimap
	if mm.has_meta("bounds"):
		var b: Array = mm.get_meta("bounds")
		mm.dots.clear()
		for o in racers:
			var p: Vector3 = (o["node"] as Node3D).position
			mm.dots.append(Vector3(
				14.0 + (p.x - float(b[0])) / maxf(float(b[1]) - float(b[0]), 1.0) * 122.0,
				14.0 + (p.z - float(b[2])) / maxf(float(b[3]) - float(b[2]), 1.0) * 122.0,
				1.0 if o["is_player"] else 0.0))
		mm.queue_redraw()

func finish_race() -> void:
	state = "finished"
	update_ranks()
	var r := player()
	lbl_center.text = ""
	show_finish_panel()
	for i in 6:
		spawn_firework((r["node"] as Node3D).position + Vector3(rng.randf_range(-25, 25),
			rng.randf_range(18, 34), rng.randf_range(-25, 25)))
	play_tone(784.0, 0.4, 0.3)
	play_tone(1047.0, 0.5, 0.3)

func play_tone(freq: float, dur: float, vol: float) -> void:
	if shot_mode != "" or simtest:
		return
	var player_node := audio_players[audio_idx % audio_players.size()]
	audio_idx += 1
	var rate := 22050
	var frames_n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames_n)
	for i in frames_n:
		var t := float(i) / rate
		var env := 1.0 - float(i) / float(frames_n)
		var v := sin(TAU * freq * t) * 0.7 + sin(TAU * freq * 2.0 * t) * 0.3
		data[i] = int(clampf(128.0 + v * env * vol * 110.0, 0.0, 255.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = rate
	stream.data = data
	player_node.stream = stream
	player_node.play()

func _ready() -> void:
	rng.seed = 20261223
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot_mode = arg.trim_prefix("--shot=")
		elif arg.begins_with("--out="):
			shot_out = arg.trim_prefix("--out=")
		elif arg == "--simtest":
			simtest = true
	# Lighting: dusk sun + warm ambient so lanterns glow.
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.1, 0.16, 0.38)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.62, 0.85)
	e.ambient_light_energy = 0.78
	e.fog_enabled = true
	e.fog_light_color = Color(0.16, 0.24, 0.44)
	e.fog_density = 0.0035
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_strength = 0.85
	e.glow_bloom = 0.06
	e.tonemap_exposure = 1.04
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -32, 0)
	sun.light_color = Color(1.0, 0.82, 0.66)
	sun.light_energy = 1.02
	sun.shadow_enabled = true
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.far = 700.0
	add_child(cam)
	for i in 6:
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		audio_players.append(ap)
	build_world()
	reset_race()
	build_hud()
	setup_minimap()
	if simtest:
		run_simtest()
		return
	if shot_mode != "":
		pose_shot(shot_mode)

func pose_shot(mode: String) -> void:
	menu_panel.visible = false
	state = "race"
	var r := player()
	match mode:
		"cover":
			# Key art: player kart dominant in the foreground on the grid,
			# pack + vermilion gate + fireworks behind, title overlay only.
			race_time = 0.0
			lap_start = 0.0
			best_lap = -1.0
			player_coins = 0
			r["lap"] = 1
			for o in racers:
				o["speed"] = 0.0
			for lbl in [lbl_pos, lbl_lap, lbl_time, lbl_item, lbl_speed, lbl_tower, lbl_msg]:
				(lbl as Label).visible = false
			tower_bg.visible = false
			item_panel.visible = false
			item_icon.visible = false
			minimap.visible = false
			for panel in hud_panels:
				panel.visible = false
			cover_scrim.visible = true
			cover_logo.visible = true
			cover_rule.visible = true
			for o in racers:
				if o["tag"] != null:
					(o["tag"] as Label3D).visible = false
			lbl_title.visible = true
			lbl_subtitle.visible = true
			spawn_firework(pos_at(24, -14) + Vector3(0, 30, 0))
			spawn_firework(pos_at(40, 14) + Vector3(0, 36, 0))
			spawn_firework(pos_at(8, 4) + Vector3(0, 33, 0))
			# Hero staging: the player kart mid-drift in the foreground
			# (slip angle, boost streaks, skid trail) with the grid pack
			# and vermilion gate behind — action, not a traffic queue.
			for o in racers:
				if not o["is_player"]:
					var onode := o["node"] as Node3D
					var os := float(o["s"]) + 29.0
					onode.position = pos_at(os, float(o["lat"]))
					var ot := tangent_at(os)
					onode.rotation.y = atan2(ot.x, ot.z)
			r["boost_t"] = 2.0
			r["drift"] = 1.2
			r["drift_dir"] = 1.0
			var hero := r["node"] as Node3D
			hero.position = pos_at(-13.0, 0.5)
			var ht2 := tangent_at(-13.0)
			hero.rotation.y = atan2(ht2.x, ht2.z) + 0.42
			hero.rotation.z = 0.1
			for k in range(1, 15):
				var ss2 := -13.0 - float(k) * 1.55
				var tt2 := tangent_at(ss2)
				for wx in [-0.95, 0.95]:
					spawn_skid(pos_at(ss2, 0.5 + wx + float(k) * 0.08),
						atan2(tt2.x, tt2.z) + 0.3)
		"race":
			race_time = 57.90
			lap_start = SHOT_BEST_LAP
			best_lap = SHOT_BEST_LAP
			player_coins = 7
			rng.seed = 31337
			scatter_pack(0.34)
			r["item"] = 3
			show_msg("Firework Rocket ready — Space!")
		"drift":
			race_time = 66.15
			lap_start = SHOT_BEST_LAP
			best_lap = SHOT_BEST_LAP
			player_coins = 16
			rng.seed = 777
			scatter_pack(0.60)
			r["speed"] = 34.0
			r["boost_t"] = 2.0
			r["drift"] = 1.2
			r["drift_dir"] = 1.0
			r["item"] = 0
			# Slip angle + roll + skid marks trailing through the corner.
			var base := track_len * 0.60
			var node := r["node"] as Node3D
			node.rotation.y += 0.42
			node.rotation.z = 0.1
			for k in range(1, 18):
				var ss := base - float(k) * 1.55
				var tt := tangent_at(ss)
				var syaw := atan2(tt.x, tt.z) + 0.3
				for wx in [-0.95, 0.95]:
					spawn_skid(pos_at(ss, 0.8 + wx + float(k) * 0.11), syaw)
			show_msg("Drift boost!")
		"finish":
			# Just crossed the line 1st: laps 41.87 + 43.33 + 42.20 = 127.40,
			# best lap is the same SHOT_BEST_LAP the HUD showed all race, and
			# the results/podium panel is up over the finish gate.
			race_time = 127.40
			lap_start = 85.20
			best_lap = SHOT_BEST_LAP
			player_coins = 23
			rng.seed = 2026
			scatter_pack(0.985, true)
			r["lap"] = 3
			r["speed"] = 31.0
			r["item"] = 5
			r["star_t"] = 3.0
			r["boost_t"] = 1.5
			state = "finished"
			update_ranks()
			# Irregular gaps behind the winner, shaped like a real simtest
			# classification: a photo-finish pair at the front, a mid-pack
			# cluster separated by hundredths, then stragglers seconds back.
			var gaps := [0.0, 0.83, 1.07, 2.61, 3.18, 5.42, 5.79, 7.96,
				8.11, 10.37, 11.04, 14.68]
			for o in racers:
				o["finished"] = true
				o["finish_time"] = race_time + gaps[int(o["pos_rank"]) - 1]
			spawn_firework(pos_at(16, -12) + Vector3(0, 28, 0))
			spawn_firework(pos_at(30, 12) + Vector3(0, 34, 0))
			show_finish_panel()
	for o in racers:
		spin_wheels(o, 0.016)
	update_ranks()
	update_hud()

func scatter_pack(frac: float, player_leads := false) -> void:
	var base := track_len * frac
	# Rival order is shuffled per pose: the tower must not read as a script.
	var rivals: Array[int] = []
	for i in range(1, RACER_COUNT):
		rivals.append(i)
	rivals.shuffle()
	var ahead_slots := [21.0, 17.5, 14.0, 10.5, 7.0, 3.8]
	var behind_slots := [-14.0, -18.0, -22.0, -26.0, -30.0]
	if player_leads:
		# Final lap, player 1st: the whole pack is BEHIND, nearest rivals
		# flanking at the frame edges so the lead reads in the still.
		ahead_slots = []
		behind_slots = [-9.5, -10.6, -13.0, -15.0, -19.0, -23.0, -27.0,
			-31.0, -35.0, -39.0, -43.0]
	for idx in rivals.size():
		var o := racers[rivals[idx]]
		var ahead: float
		if idx < ahead_slots.size():
			ahead = ahead_slots[idx]
		else:
			ahead = behind_slots[idx - ahead_slots.size()]
		o["s"] = base + ahead
		o["lat"] = rng.randf_range(-4.0, 4.0)
		if ahead < 0.0 and absf(float(o["lat"])) < 2.6:
			o["lat"] = 3.6 if float(o["lat"]) >= 0.0 else -3.6
		if player_leads and idx < 2:
			o["lat"] = 5.6 if idx == 0 else -5.6
		o["speed"] = rng.randf_range(24.0, 30.0)
		o["lap"] = 3 if player_leads else 2
		place_on_track(o, 0.016)
	var r := player()
	r["s"] = base
	r["lat"] = 0.8
	r["speed"] = 29.0
	r["lap"] = 2
	var t := tangent_at(base)
	r["heading"] = atan2(t.x, t.z)
	place_on_track(r, 0.016)
	(r["node"] as Node3D).position = pos_at(base, 0.8)

func run_simtest() -> void:
	# CPU-vs-CPU: every kart AI-driven for a full race, fixed steps.
	state = "race"
	var dt := 1.0 / 30.0
	var steps := 0
	var item_uses := 0
	while steps < 30 * 420:
		race_time += dt
		steps += 1
		for r in racers:
			for k in ["boost_t", "shield_t", "spin_t", "star_t", "wings_t", "slow_t", "magnet_t"]:
				r[k] = maxf(float(r[k]) - dt, 0.0)
			if not r["finished"]:
				update_ai(r, dt)
				check_progress(r)
				check_pickups(r)
		update_hazards(dt)
		update_ranks()
		if racers.all(func(r: Dictionary) -> bool: return bool(r["finished"])):
			break
	var finished := 0
	for r in racers:
		if r["finished"]:
			finished += 1
	update_ranks()
	print("SIMTEST track=", track_name, " len=", int(track_len),
		" time=", snappedf(race_time, 0.1), " finished=", finished, "/", RACER_COUNT)
	for i in racers.size():
		var r := racers[i]
		print("SIMTEST ", int(r["pos_rank"]), ". ", r["name"],
			" finish=", snappedf(float(r["finish_time"]), 0.1), " coins=", int(r["coins"]))
	get_tree().quit(0 if finished >= 10 else 1)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_ESCAPE:
			state = "menu"
			menu_panel.visible = true
			finish_panel.visible = false
			finish_scrim.visible = false
			lbl_center.text = ""
		elif k == KEY_ENTER and state == "finished":
			start_race(track_index)
		elif (k == KEY_SPACE or k == KEY_E) and state == "race":
			use_item(player())
		elif k >= KEY_1 and k <= KEY_4 and state == "menu":
			start_race(k - KEY_1)

func _process(dt: float) -> void:
	frames += 1
	if water_mat:
		water_mat.uv1_offset.x = fposmod(water_mat.uv1_offset.x + dt * 0.008, 1.0)
		water_mat.uv1_offset.y = fposmod(water_mat.uv1_offset.y + dt * 0.005, 1.0)
	if shot_mode != "":
		# Let particles and one HUD frame settle, then save the render.
		update_camera(dt)
		if frames == 18:
			var img := get_viewport().get_texture().get_image()
			img.save_jpg(shot_out, 0.88)
			print("SHOT SAVED ", shot_out, " ", img.get_width(), "x", img.get_height())
			get_tree().quit()
		return
	if msg_t > 0.0:
		msg_t -= dt
		if msg_t <= 0.0:
			lbl_msg.text = ""
			lbl_msg.visible = false
			if msg_panel:
				msg_panel.visible = false
				msg_rim.visible = false
	fireworks_t -= dt
	if fireworks_t <= 0.0 and state != "menu":
		fireworks_t = rng.randf_range(2.5, 5.0)
		var r := player()
		spawn_firework((r["node"] as Node3D).position
			+ Vector3(rng.randf_range(-70, 70), rng.randf_range(34, 55), rng.randf_range(-70, 70)))
	match state:
		"menu":
			var t := Time.get_ticks_msec() / 1000.0
			var orbit_s := fposmod(t * 9.0, track_len)
			cam.position = pos_at(orbit_s, 26.0) + Vector3(0, 17, 0)
			cam.look_at(pos_at(orbit_s + 30.0), Vector3.UP)
			for b in item_boxes:
				if b["active"]:
					(b["node"] as Node3D).rotate_y(dt * 2.4)
		"countdown":
			countdown_t -= dt
			var n := int(ceil(countdown_t))
			if n != countdown_beep and n >= 0:
				countdown_beep = n
				play_tone(440.0 if n > 0 else 880.0, 0.22, 0.3)
			lbl_center.add_theme_font_size_override("font_size", 110)
			lbl_center.text = str(n) if n > 0 else "GO!"
			if countdown_t <= -0.7:
				state = "race"
				lbl_center.text = ""
				lap_start = 0.0
			update_camera(dt)
			update_hud()
		"race", "finished":
			race_time += dt
			for r in racers:
				for k in ["boost_t", "shield_t", "spin_t", "star_t", "wings_t", "slow_t", "magnet_t"]:
					r[k] = maxf(float(r[k]) - dt, 0.0)
				if r["finished"]:
					if not r["is_player"]:
						update_ai(r, dt)
					continue
				if r["is_player"] and state == "race":
					update_player(dt)
				else:
					update_ai(r, dt)
				check_progress(r)
				check_pickups(r)
			kart_collisions()
			update_hazards(dt)
			update_ranks()
			update_camera(dt)
			update_hud()

func update_camera(dt: float) -> void:
	if racers.is_empty():
		return
	var r := player()
	var node: Node3D = r["node"]
	if shot_mode == "cover":
		# Low over-the-shoulder hero shot: player kart large in the lower
		# frame, grid pack and vermilion gate ahead under the fireworks.
		cam.position = pos_at(-24.5, 4.6) + Vector3(0, 4.0, 0)
		cam.look_at(pos_at(-11.0, -0.5) + Vector3(0, 1.3, 0), Vector3.UP)
		cam.fov = 60.0
		return
	var heading := float(r["heading"])
	var back := Vector3(sin(heading), 0, cos(heading))
	var speed_k := clampf(absf(float(r["speed"])) / 44.0, 0.0, 1.0)
	var dist := 8.8 + speed_k * 2.4
	var target := node.position - back * dist + Vector3(0, 3.9 + speed_k * 0.5, 0)
	if shot_mode != "":
		cam.position = target
	else:
		cam.position = cam.position.lerp(target, clampf(dt * 5.5, 0.0, 1.0))
	if shake > 0.0:
		shake -= dt
		cam.position += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * shake * 0.7
	cam.look_at(node.position + back * 11.0 + Vector3(0, 1.5, 0), Vector3.UP)
	cam.fov = lerpf(cam.fov, 66.0 + speed_k * 8.0, clampf(dt * 4.0, 0.0, 1.0))
