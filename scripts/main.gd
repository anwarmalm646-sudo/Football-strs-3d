extends Node3D

# Football Stars 3D — playable prototype.
# All pitch/player geometry is procedural so the project runs without external assets.

const FIELD_W := 58.0
const FIELD_L := 94.0
const BALL_R := 0.38
const PLAYER_SPEED := 7.2
const SPRINT_SPEED := 10.0
const GRAVITY := 18.0
const AI_PRESS_OFFSET := 0.9
const AI_COVER_OFFSET := 2.8

var players: Array[Dictionary] = []
var controlled := 0
var ball_pos := Vector3(0, BALL_R, 0)
var ball_vel := Vector3.ZERO
var score_home := 0
var score_away := 0
var match_seconds := 0.0
var shoot_cooldown := 0.0
var pass_cooldown := 0.0
var ai_action_cooldown := 0.0
var goalkeeper_save_cooldown := 0.0
var celebration_timer := 0.0
var celebration_team := -1
var ball_curve_strength := 0.0
var ball_curve_time := 0.0
var skill_cooldown := 0.0
var feint_cooldown := 0.0
var tackle_cooldown := 0.0
var skill_boost_timer := 0.0
var skill_direction := Vector3.FORWARD
var sprinting := false
var move_input := Vector2.ZERO
var action_text := "ابدأ المباراة"
var camera_pivot: Node3D
var camera: Camera3D
var ball_mesh: MeshInstance3D
var hud: Label
var score_label: Label
var help_label: Label
var joystick_center := Vector2(115, 600)
var joystick_active := false
var joystick_vector := Vector2.ZERO
var screen_size := Vector2(1280, 720)
var match_started := false
var match_paused := false
var home_team_name := "نجوم الأزرق"
var away_team_name := "نجوم الأبيض"
var home_formation := "4-4-2"
var away_formation := "4-4-2"
var selected_player_number := 10
var menu_panel: PanelContainer
var menu_status: Label
var home_team_option: OptionButton
var away_team_option: OptionButton
var home_formation_option: OptionButton
var away_formation_option: OptionButton
var player_option: OptionButton
var pause_button: Button

func _ready() -> void:
    _build_world()
    _build_pitch()
    _build_players()
    _build_ball()
    _build_camera()
    _build_hud()
    _build_match_menu()
    _refresh_hud()

func _build_world() -> void:
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR)
    environment.background_color = Color(0.18, 0.38, 0.62).ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.78, 0.86)
    environment.ambient_light_energy = 0.8
    env.environment = environment
    add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52, -28, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

func _mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    var shape := BoxMesh.new()
    shape.size = size
    mesh.mesh = shape
    mesh.position = pos
    mesh.material_override = _mat(color)
    parent.add_child(mesh)
    return mesh

func _build_pitch() -> void:
    _box(self, Vector3(0, -0.35, 0), Vector3(FIELD_W, 0.6, FIELD_L), Color(0.07, 0.34, 0.12))
    for i in range(10):
        var stripe_color = Color(0.10, 0.43, 0.16) if i % 2 == 0 else Color(0.08, 0.38, 0.13)
        _box(self, Vector3(0, -0.035, -FIELD_L/2 + (i + 0.5) * FIELD_L/10), Vector3(FIELD_W, 0.025, FIELD_L/10), stripe_color)
    var line_mat := _mat(Color(0.92, 0.94, 0.86))
    _line(Vector3(-FIELD_W/2, 0.02, -FIELD_L/2), Vector3(FIELD_W/2, 0.02, -FIELD_L/2), line_mat)
    _line(Vector3(-FIELD_W/2, 0.02, FIELD_L/2), Vector3(FIELD_W/2, 0.02, FIELD_L/2), line_mat)
    _line(Vector3(-FIELD_W/2, 0.02, -FIELD_L/2), Vector3(-FIELD_W/2, 0.02, FIELD_L/2), line_mat)
    _line(Vector3(FIELD_W/2, 0.02, -FIELD_L/2), Vector3(FIELD_W/2, 0.02, FIELD_L/2), line_mat)
    _line(Vector3(-FIELD_W/2, 0.02, 0), Vector3(FIELD_W/2, 0.02, 0), line_mat)
    _circle_line(Vector3(0, 0.025, 0), 9.15, line_mat)
    _box(self, Vector3(0, 0.04, -FIELD_L/2 + 16.5), Vector3(40.3, 0.025, 0.04), Color.WHITE)
    _box(self, Vector3(0, 0.04, FIELD_L/2 - 16.5), Vector3(40.3, 0.025, 0.04), Color.WHITE)
    _box(self, Vector3(0, 0.04, -FIELD_L/2 + 5.5), Vector3(18.3, 0.025, 0.04), Color.WHITE)
    _box(self, Vector3(0, 0.04, FIELD_L/2 - 5.5), Vector3(18.3, 0.025, 0.04), Color.WHITE)
    # Low-poly stands and goal frames
    for z in [-FIELD_L/2 - 5.0, FIELD_L/2 + 5.0]:
        _box(self, Vector3(0, 3.0, z), Vector3(FIELD_W + 12, 6, 2.2), Color(0.12, 0.16, 0.22))
        _box(self, Vector3(0, 6.2, z), Vector3(FIELD_W + 12, 0.35, 2.4), Color(0.72, 0.76, 0.82))
    _make_goal(-FIELD_L/2)
    _make_goal(FIELD_L/2)

func _line(a: Vector3, b: Vector3, material: Material) -> void:
    var mi := MeshInstance3D.new()
    var im := ImmediateMesh.new()
    im.surface_begin(Mesh.PRIMITIVE_LINES, material)
    im.surface_add_vertex(a)
    im.surface_add_vertex(b)
    im.surface_end()
    mi.mesh = im
    add_child(mi)

func _circle_line(center: Vector3, radius: float, material: Material) -> void:
    var im := ImmediateMesh.new()
    im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, material)
    for i in range(49):
        var a := TAU * float(i) / 48.0
        im.surface_add_vertex(center + Vector3(cos(a) * radius, 0, sin(a) * radius))
    im.surface_end()
    var mi := MeshInstance3D.new()
    mi.mesh = im
    add_child(mi)

func _make_goal(z: float) -> void:
    var direction := -1.0 if z < 0 else 1.0
    var goal_color := Color(0.92, 0.94, 0.98)
    for x in [-3.7, 3.7]:
        _box(self, Vector3(x, 1.25, z), Vector3(0.18, 2.5, 0.18), goal_color)
    _box(self, Vector3(0, 2.5, z), Vector3(7.5, 0.18, 0.18), goal_color)
    _box(self, Vector3(0, 1.15, z + direction * 1.5), Vector3(7.3, 2.2, 0.08), Color(0.75, 0.82, 0.88, 0.22))

func _create_player(team: int, shirt: Color, number: int, pos: Vector3, keeper := false) -> Dictionary:
    var root := Node3D.new()
    root.position = pos
    add_child(root)

    # Load team-specific low-poly GLB body. Arms and legs remain procedural so
    # running, passing and shooting still animate even when the GLB has no clips.
    var model_path := "res://assets/goalkeeper.glb" if keeper else ("res://assets/player_home.glb" if team == 0 else "res://assets/player_away.glb")
    var model_instance: Node3D = null
    if ResourceLoader.exists(model_path):
        var model_resource: Resource = load(model_path)
        if model_resource is PackedScene:
            var instantiated: Node = (model_resource as PackedScene).instantiate()
            if instantiated is Node3D:
                model_instance = instantiated as Node3D
        if model_instance != null:
            model_instance.name = "GLB_Character"
            model_instance.scale = Vector3.ONE * 0.92
            root.add_child(model_instance)

    if model_instance == null:
        var body := MeshInstance3D.new()
        var capsule := CapsuleMesh.new()
        capsule.radius = 0.48 if not keeper else 0.52
        capsule.height = 1.65
        body.mesh = capsule
        body.position.y = 1.05
        body.material_override = _mat(shirt)
        root.add_child(body)
        var head := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 0.28
        head.mesh = sphere
        head.position = Vector3(0, 2.02, 0)
        head.material_override = _mat(Color(0.78, 0.57, 0.42))
        root.add_child(head)
        var shorts := MeshInstance3D.new()
        var short_mesh := BoxMesh.new()
        short_mesh.size = Vector3(0.78, 0.35, 0.48)
        shorts.mesh = short_mesh
        shorts.position.y = 0.52
        shorts.material_override = _mat(Color(0.06, 0.09, 0.16) if team == 0 else Color(0.92, 0.92, 0.92))
        root.add_child(shorts)

    # Lightweight procedural rig: pivot nodes let the limbs swing without a skeletal asset.
    var arms: Array[Node3D] = []
    var legs: Array[Node3D] = []
    var shorts_color := _mat(Color(0.06, 0.09, 0.16) if team == 0 else Color(0.92, 0.92, 0.92))
    for side in [-1.0, 1.0]:
        var arm_pivot := Node3D.new()
        arm_pivot.position = Vector3(side * 0.53, 1.43, 0)
        root.add_child(arm_pivot)
        var arm := MeshInstance3D.new()
        var arm_mesh := CapsuleMesh.new()
        arm_mesh.radius = 0.15
        arm_mesh.height = 0.86
        arm.mesh = arm_mesh
        arm.position.y = -0.39
        arm.material_override = _mat(shirt.darkened(0.08))
        arm_pivot.add_child(arm)
        arms.append(arm_pivot)

        var leg_pivot := Node3D.new()
        leg_pivot.position = Vector3(side * 0.22, 0.58, 0)
        root.add_child(leg_pivot)
        var leg := MeshInstance3D.new()
        var leg_mesh := CapsuleMesh.new()
        leg_mesh.radius = 0.19
        leg_mesh.height = 0.92
        leg.mesh = leg_mesh
        leg.position.y = -0.43
        leg.material_override = shorts_color
        leg_pivot.add_child(leg)
        legs.append(leg_pivot)

    var model_animator: AnimationPlayer = _find_animation_player(model_instance) if model_instance != null else null
    return {"node": root, "team": team, "number": number, "home": pos, "keeper": keeper,
        "velocity": Vector3.ZERO, "arms": arms, "legs": legs, "anim_phase": 0.0,
        "anim_speed": 0.0, "action_anim": "", "action_timer": 0.0,
        "model_animator": model_animator, "model_anim_name": "",
        "model_instance": model_instance, "save_direction": 0.0,
        "skill_profile": ("ronaldo" if number == 7 else ("messi" if number == 10 else "standard")),
        "spin_timer": 0.0, "spin_direction": 1.0}

func _build_players() -> void:
    players.clear()
    var home_color := Color(0.05, 0.18, 0.82)
    var away_color := Color(0.88, 0.88, 0.84)
    var home_positions = [
        Vector3(0,0,29), Vector3(-19,0,17), Vector3(-7,0,18), Vector3(7,0,18), Vector3(19,0,17),
        Vector3(-19,0,2), Vector3(-7,0,3), Vector3(7,0,3), Vector3(19,0,2),
        Vector3(-8,0,-13), Vector3(8,0,-13)
    ]
    var away_positions = [
        Vector3(0,0,-29), Vector3(-19,0,-17), Vector3(-7,0,-18), Vector3(7,0,-18), Vector3(19,0,-17),
        Vector3(-19,0,-2), Vector3(-7,0,-3), Vector3(7,0,-3), Vector3(19,0,-2),
        Vector3(-8,0,13), Vector3(8,0,13)
    ]
    for i in range(11):
        players.append(_create_player(0, home_color, i + 1, home_positions[i], i == 0))
    for i in range(11):
        players.append(_create_player(1, away_color, i + 1, away_positions[i], i == 0))
    controlled = 9

func _build_ball() -> void:
    ball_mesh = MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = BALL_R
    ball_mesh.mesh = sphere
    ball_mesh.material_override = _mat(Color(0.96, 0.96, 0.92), 0.45)
    add_child(ball_mesh)
    ball_mesh.position = ball_pos

func _build_camera() -> void:
    camera_pivot = Node3D.new()
    add_child(camera_pivot)
    camera = Camera3D.new()
    camera.position = Vector3(0, 27, 35)
    camera.rotation_degrees = Vector3(-34, 0, 0)
    camera.current = true
    camera.fov = 54
    camera_pivot.add_child(camera)
    camera_pivot.position = Vector3(0, 0, 0)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    score_label = Label.new()
    score_label.position = Vector2(24, 18)
    score_label.add_theme_font_size_override("font_size", 28)
    score_label.add_theme_color_override("font_color", Color.WHITE)
    score_label.add_theme_color_override("font_shadow_color", Color.BLACK)
    score_label.add_theme_constant_override("shadow_offset_x", 2)
    score_label.add_theme_constant_override("shadow_offset_y", 2)
    layer.add_child(score_label)
    hud = Label.new()
    hud.position = Vector2(24, 64)
    hud.add_theme_font_size_override("font_size", 18)
    hud.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(hud)
    help_label = Label.new()
    help_label.position = Vector2(20, 660)
    help_label.text = "تحريك WASD • تمرير K • تسديد J • مراوغة E • خدعة Q • افتكاك C • 360 R • مهارة T • مقوس L • بعيد U"
    help_label.add_theme_font_size_override("font_size", 16)
    help_label.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(help_label)
    _make_touch_button(layer, "تمرير", Vector2(1080, 565), KEY_K)
    _make_touch_button(layer, "تسديد", Vector2(1160, 475), KEY_J)
    _make_touch_button(layer, "تبديل", Vector2(970, 650), KEY_TAB)
    _make_touch_button(layer, "ركض", Vector2(1155, 650), KEY_SHIFT)
    _make_touch_button(layer, "360°", Vector2(850, 260), KEY_R)
    _make_touch_button(layer, "رونالدو/ميسي", Vector2(950, 260), KEY_T)
    _make_touch_button(layer, "مقوس", Vector2(1050, 260), KEY_L)
    _make_touch_button(layer, "بعيد", Vector2(1150, 260), KEY_U)
    _make_touch_button(layer, "احتفال", Vector2(850, 340), KEY_H)
    _make_touch_button(layer, "مراوغة", Vector2(1060, 385), KEY_E)
    _make_touch_button(layer, "خدعة", Vector2(950, 475), KEY_Q)
    _make_touch_button(layer, "افتكاك", Vector2(850, 565), KEY_C)
    _make_touch_button(layer, "إيقاف", Vector2(25, 110), KEY_P)

func _build_match_menu() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 5
    add_child(layer)
    menu_panel = PanelContainer.new()
    menu_panel.position = Vector2(350, 62)
    menu_panel.size = Vector2(580, 590)
    menu_panel.custom_minimum_size = Vector2(580, 590)
    layer.add_child(menu_panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    menu_panel.add_child(column)

    var title := Label.new()
    title.text = "FOOTBALL STARS 3D — إعداد المباراة"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 27)
    column.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "اختر الفريقين والتشكيلة واللاعب الذي ستتحكم به"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(subtitle)

    home_team_option = _add_menu_option(column, "فريقك", ["نجوم الأزرق", "نجوم الصقور", "نجوم المدينة"], 0)
    away_team_option = _add_menu_option(column, "الفريق المنافس", ["نجوم الأبيض", "نجوم الأسود", "نجوم الأطلس"], 0)
    home_formation_option = _add_menu_option(column, "تشكيلة فريقك", ["4-4-2", "4-3-3", "3-5-2"], 0)
    away_formation_option = _add_menu_option(column, "تشكيلة المنافس", ["4-4-2", "4-3-3", "3-5-2"], 0)
    player_option = _add_menu_option(column, "اللاعب الذي ستتحكم به", [
        "10 — صانع الألعاب (مهارة ميسي)",
        "7 — الجناح (مهارة رونالدو)",
        "9 — المهاجم",
        "8 — لاعب الوسط",
        "6 — محور الارتكاز",
        "2 — الظهير الأيمن",
        "3 — الظهير الأيسر"
    ], 0)
    var note := Label.new()
    note.text = "المباراة: 90 دقيقة افتراضية • تحكم لمس • كاميرا تلفزيونية"
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(note)
    menu_status = Label.new()
    menu_status.text = "اختر إعداداتك ثم اضغط بدء المباراة"
    menu_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(menu_status)
    var start := Button.new()
    start.text = "بدء المباراة"
    start.custom_minimum_size = Vector2(0, 58)
    start.add_theme_font_size_override("font_size", 24)
    start.pressed.connect(_start_match_from_menu)
    column.add_child(start)
    var tip := Label.new()
    tip.text = "المهارات: E مراوغة • R دوران • T مهارة خاصة • L مقوس • U بعيد"
    tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(tip)

func _add_menu_option(parent: VBoxContainer, caption: String, choices: Array, selected: int) -> OptionButton:
    var row := HBoxContainer.new()
    parent.add_child(row)
    var label := Label.new()
    label.text = caption
    label.custom_minimum_size = Vector2(205, 34)
    row.add_child(label)
    var option := OptionButton.new()
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for choice in choices:
        option.add_item(String(choice))
    option.select(selected)
    row.add_child(option)
    return option

func _start_match_from_menu() -> void:
    home_team_name = home_team_option.get_item_text(home_team_option.selected)
    away_team_name = away_team_option.get_item_text(away_team_option.selected)
    home_formation = home_formation_option.get_item_text(home_formation_option.selected)
    away_formation = away_formation_option.get_item_text(away_formation_option.selected)
    var player_choice := player_option.selected
    var jersey_numbers := [10, 7, 9, 8, 6, 2, 3]
    selected_player_number = jersey_numbers[player_choice]
    _apply_formation(0, home_formation)
    _apply_formation(1, away_formation)
    controlled = selected_player_number - 1
    match_started = true
    match_paused = false
    menu_panel.visible = false
    action_text = "انطلقت المباراة — بالتوفيق!"
    _refresh_hud()

func _apply_formation(team: int, formation: String) -> void:
    var sign_z := 1.0 if team == 0 else -1.0
    var positions: Array[Vector3] = [Vector3(0, 0, 29 * sign_z)]
    var defenders: Array[float] = []
    var midfielders: Array[float] = []
    var forwards: Array[float] = []
    if formation == "4-3-3":
        defenders = [-19.0, -7.0, 7.0, 19.0]
        midfielders = [-12.0, 0.0, 12.0]
        forwards = [-17.0, 0.0, 17.0]
    elif formation == "3-5-2":
        defenders = [-14.0, 0.0, 14.0]
        midfielders = [-21.0, -10.0, 0.0, 10.0, 21.0]
        forwards = [-8.0, 8.0]
    else:
        defenders = [-19.0, -7.0, 7.0, 19.0]
        midfielders = [-19.0, -7.0, 7.0, 19.0]
        forwards = [-8.0, 8.0]
    for x in defenders:
        positions.append(Vector3(x, 0, 17 * sign_z))
    for x in midfielders:
        positions.append(Vector3(x, 0, 3 * sign_z))
    for x in forwards:
        positions.append(Vector3(x, 0, -13 * sign_z))
    while positions.size() < 11:
        positions.append(Vector3(0, 0, -8 * sign_z))
    for i in range(11):
        var index := team * 11 + i
        var player: Dictionary = players[index]
        player.home = positions[i]
        var node: Node3D = player.node
        node.position = positions[i]
        players[index] = player

func _make_touch_button(layer: CanvasLayer, caption: String, pos: Vector2, keycode: Key) -> void:
    var b := Button.new()
    b.text = caption
    b.position = pos
    b.size = Vector2(92, 68)
    b.add_theme_font_size_override("font_size", 20)
    b.modulate = Color(0.9, 0.95, 1, 0.88)
    b.pressed.connect(func(): _perform_action(keycode))
    layer.add_child(b)

func _refresh_hud() -> void:
    score_label.text = "%s  %d - %d  %s     %02d:%02d" % [home_team_name, score_home, score_away, away_team_name, int(match_seconds) / 60, int(match_seconds) % 60]
    hud.text = "تشكيلتك %s  |  المنافس %s  |  " % [home_formation, away_formation] + action_text

func _physics_process(delta: float) -> void:
    if not match_started or match_paused:
        return
    match_seconds += delta
    shoot_cooldown = maxf(0.0, shoot_cooldown - delta)
    pass_cooldown = maxf(0.0, pass_cooldown - delta)
    ai_action_cooldown = maxf(0.0, ai_action_cooldown - delta)
    goalkeeper_save_cooldown = maxf(0.0, goalkeeper_save_cooldown - delta)
    celebration_timer = maxf(0.0, celebration_timer - delta)
    ball_curve_time = maxf(0.0, ball_curve_time - delta)
    skill_cooldown = maxf(0.0, skill_cooldown - delta)
    feint_cooldown = maxf(0.0, feint_cooldown - delta)
    tackle_cooldown = maxf(0.0, tackle_cooldown - delta)
    skill_boost_timer = maxf(0.0, skill_boost_timer - delta)
    _read_movement()
    _update_players(delta)
    _update_ball(delta)
    _update_camera(delta)
    _refresh_hud()

func _read_movement() -> void:
    var x := Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left")
    var y := Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    if joystick_active:
        x = joystick_vector.x
        y = joystick_vector.y
    move_input = Vec
