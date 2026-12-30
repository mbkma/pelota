## The graphics settings. A quality preset (low, medium, high or ultra) sets all of them at once,
## always to its own values; changing one on its own makes the preset custom. They are kept in the
## player config (see PlayerConfig) and applied to the renderer and every viewport, and to the
## lights, environments and crowds of the scenes as they enter the tree, so changes show at once,
## also during a match.
extends Node

enum Preset { LOW, MEDIUM, HIGH, ULTRA, CUSTOM }
enum Shadows { OFF, LOW, MEDIUM, HIGH, ULTRA }
enum AmbientOcclusion { OFF, LOW, MEDIUM, HIGH }

const SECTION: StringName = AppSettings.VIDEO_SECTION
const PRESET: StringName = &"GraphicsPreset"
const RENDER_SCALE: StringName = &"RenderScale"
const MSAA: StringName = &"Msaa"
const SCREEN_SPACE_AA: StringName = &"ScreenSpaceAa"
const SHADOWS: StringName = &"Shadows"
const AMBIENT_OCCLUSION: StringName = &"AmbientOcclusion"
const GLOW: StringName = &"Glow"
const NET_LIGHTS: StringName = &"NetLights"
const DEPTH_OF_FIELD: StringName = &"DepthOfField"
const MOTION_BLUR: StringName = &"MotionBlur"
const COLOR_GRADING: StringName = &"ColorGrading"
const REFLECTIONS: StringName = &"Reflections"
const MESH_DETAIL: StringName = &"MeshDetail"
const TEXTURE_FILTERING: StringName = &"TextureFiltering"
const CROWD_DETAIL: StringName = &"CrowdDetail"
const CROWD_COUNT: StringName = &"CrowdCount"
const MAX_FPS: StringName = &"MaxFps"

const DEFAULT_PRESET: Preset = Preset.MEDIUM
## Value of each setting per preset (low, medium, high, ultra)
const PRESET_VALUES: Dictionary[StringName, Array] = {
	RENDER_SCALE: [1.0, 1.0, 1.0, 1.0],
	# Without MSAA the far court lines (thinner than a pixel) break up, so all presets keep it.
	MSAA: [Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X],
	SCREEN_SPACE_AA:
	[
		Viewport.SCREEN_SPACE_AA_FXAA,
		Viewport.SCREEN_SPACE_AA_SMAA,
		Viewport.SCREEN_SPACE_AA_SMAA,
		Viewport.SCREEN_SPACE_AA_SMAA,
	],
	SHADOWS: [Shadows.LOW, Shadows.MEDIUM, Shadows.HIGH, Shadows.ULTRA],
	# The stadium's light is baked with its dark corners: what little it adds costs a quarter of the
	# frame at the high preset.
	AMBIENT_OCCLUSION:
	[
		AmbientOcclusion.OFF,
		AmbientOcclusion.OFF,
		AmbientOcclusion.OFF,
		AmbientOcclusion.HIGH,
	],
	GLOW: [false, true, true, true],
	# The light bars at the net posts: their area lights cost time on everything in view.
	NET_LIGHTS: [false, false, true, true],
	# The look of a TV broadcast: long lenses blur what is out of focus, the shutter what moves fast
	# (the ball and the racket), and the picture is graded.
	DEPTH_OF_FIELD: [false, true, true, true],
	MOTION_BLUR: [false, true, true, true],
	COLOR_GRADING: [false, true, true, true],
	# The stadium's reflection probe: rendered once, but it costs time on everything in it.
	REFLECTIONS: [false, false, true, true],
	MESH_DETAIL: [4.0, 2.0, 1.0, 0.5],
	TEXTURE_FILTERING:
	[
		Viewport.ANISOTROPY_4X,
		Viewport.ANISOTROPY_8X,
		Viewport.ANISOTROPY_16X,
		Viewport.ANISOTROPY_16X,
	],
	CROWD_DETAIL: [Crowd.Detail.LOW, Crowd.Detail.MEDIUM, Crowd.Detail.HIGH, Crowd.Detail.ULTRA],
	# Share of the spectators kept (a slider in steps of 0.05)
	CROWD_COUNT: [0.65, 0.9, 1.0, 1.0],
}
## Not part of the presets: frames per second at most (0: no limit)
const DEFAULT_MAX_FPS: int = 0

## Directional shadows per Shadows level: the shadow map size (medium shadows look the same in
## 2048 as in 4096), how the view is split into cascades, and how soft the shadow edges are
## filtered
const SHADOW_ATLAS_SIZES: Array[int] = [0, 2048, 2048, 4096, 8192]
const SHADOW_MODES: Array[DirectionalLight3D.ShadowMode] = [
	DirectionalLight3D.SHADOW_ORTHOGONAL,
	DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
	DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
	DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
	DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
]
const SHADOW_FILTERS: Array[RenderingServer.ShadowQuality] = [
	RenderingServer.SHADOW_QUALITY_HARD,
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
]
## Shadows of the floodlights: the size of a viewport's atlas (a quarter of it for each light)
const FLOODLIGHT_ATLAS_SIZES: Array[int] = [0, 2048, 2048, 4096, 8192]
## Blur of what is out of focus, by Shadows level like the other soft edges
const DOF_BLUR_QUALITIES: Array[RenderingServer.DOFBlurQuality] = [
	RenderingServer.DOF_BLUR_QUALITY_LOW,
	RenderingServer.DOF_BLUR_QUALITY_LOW,
	RenderingServer.DOF_BLUR_QUALITY_LOW,
	RenderingServer.DOF_BLUR_QUALITY_MEDIUM,
	RenderingServer.DOF_BLUR_QUALITY_HIGH,
]
## Ambient occlusion per AmbientOcclusion level (OFF turns it off instead): its quality and
## whether it is computed at half resolution
const SSAO_QUALITIES: Array[RenderingServer.EnvironmentSSAOQuality] = [
	RenderingServer.ENV_SSAO_QUALITY_VERY_LOW,
	RenderingServer.ENV_SSAO_QUALITY_VERY_LOW,
	RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
	RenderingServer.ENV_SSAO_QUALITY_HIGH,
]
const SSAO_HALF_SIZE: Array[bool] = [true, true, true, false]
## Godot's defaults for the rest of the ambient occlusion settings
const SSAO_ADAPTIVE_TARGET: float = 0.5
const SSAO_BLUR_PASSES: int = 2
const SSAO_FADEOUT_FROM: float = 50.0
const SSAO_FADEOUT_TO: float = 300.0

## Metadata keeping what a scene was made with, so the settings can turn effects off and back on
## where the scene has them only
const DESIGNED_SHADOWS: StringName = &"graphics_designed_shadows"
const DESIGNED_SSAO: StringName = &"graphics_designed_ssao"
const DESIGNED_GLOW: StringName = &"graphics_designed_glow"
const DESIGNED_GRADING: StringName = &"graphics_designed_grading"
const DESIGNED_NEAR_BLUR: StringName = &"graphics_designed_near_blur"
const DESIGNED_FAR_BLUR: StringName = &"graphics_designed_far_blur"


## Custom settings that are a preset's (after the presets changed) are that preset.
func _ready() -> void:
	# Only what moves in the physics steps is drawn between them: the players, the ball and the ball
	# kids, whose scenes turn it on.
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().node_added.connect(_configure)
	if get_preset() == Preset.CUSTOM:
		PlayerConfig.set_config(SECTION, PRESET, _matching_preset())
	_apply()


## Current value of a setting (one of the keys of PRESET_VALUES, or MAX_FPS): the preset's while
## one is chosen, the saved one with the custom preset.
func get_value(key: StringName) -> Variant:
	var preset: Preset = get_preset()
	if preset != Preset.CUSTOM and PRESET_VALUES.has(key):
		return PRESET_VALUES[key][preset]
	return _saved_value(key)


func get_preset() -> Preset:
	return PlayerConfig.get_config(SECTION, PRESET, DEFAULT_PRESET)


## Chooses `preset` (not CUSTOM) and applies its settings.
func select_preset(preset: Preset) -> void:
	PlayerConfig.set_config(SECTION, PRESET, preset)
	_save_preset_values(preset)
	_apply()


## Sets one setting and applies it. The preset becomes the one all settings now match, or CUSTOM;
## the other settings stay those of the preset chosen before.
func set_value(key: StringName, value: Variant) -> void:
	if key != MAX_FPS and get_preset() != Preset.CUSTOM:
		_save_preset_values(get_preset())
	PlayerConfig.set_config(SECTION, key, value)
	if key != MAX_FPS:
		PlayerConfig.set_config(SECTION, PRESET, _matching_preset())
	_apply()


func _saved_value(key: StringName) -> Variant:
	var default: Variant = DEFAULT_MAX_FPS
	if key != MAX_FPS:
		default = PRESET_VALUES[key][DEFAULT_PRESET]
	return PlayerConfig.get_config(SECTION, key, default)


## Saves the settings of `preset` (not CUSTOM), which the custom preset starts from.
func _save_preset_values(preset: Preset) -> void:
	for key in PRESET_VALUES:
		PlayerConfig.set_config(SECTION, key, PRESET_VALUES[key][preset])


## The preset whose settings are all the saved ones, or CUSTOM.
func _matching_preset() -> Preset:
	for preset in [Preset.LOW, Preset.MEDIUM, Preset.HIGH, Preset.ULTRA]:
		var matches: bool = true
		for key in PRESET_VALUES:
			if not _is_same_value(_saved_value(key), PRESET_VALUES[key][preset]):
				matches = false
				break
		if matches:
			return preset
	return Preset.CUSTOM


## Whether two values of a setting are the same; a slider's values are only about the same.
static func _is_same_value(a: Variant, b: Variant) -> bool:
	if a is float or b is float:
		return is_equal_approx(float(a), float(b))
	return a == b


## Applies the settings to the renderer and to everything in the tree.
func _apply() -> void:
	Engine.max_fps = get_value(MAX_FPS)
	var shadows: Shadows = get_value(SHADOWS)
	if shadows != Shadows.OFF:
		RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS_SIZES[shadows], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTERS[shadows])
	RenderingServer.positional_soft_shadow_filter_set_quality(SHADOW_FILTERS[shadows])
	RenderingServer.camera_attributes_set_dof_blur_quality(DOF_BLUR_QUALITIES[shadows], false)
	var ambient_occlusion: AmbientOcclusion = get_value(AMBIENT_OCCLUSION)
	RenderingServer.environment_set_ssao_quality(
		SSAO_QUALITIES[ambient_occlusion],
		SSAO_HALF_SIZE[ambient_occlusion],
		SSAO_ADAPTIVE_TARGET,
		SSAO_BLUR_PASSES,
		SSAO_FADEOUT_FROM,
		SSAO_FADEOUT_TO
	)
	_configure_tree(get_tree().root)


## Applies the settings to `node` after it got something they concern, e.g. another environment.
func apply_to(node: Node) -> void:
	_configure(node)


func _configure_tree(node: Node) -> void:
	_configure(node)
	for child in node.get_children(true):
		_configure_tree(child)


## Applies the settings that belong to `node`, if any.
func _configure(node: Node) -> void:
	if node is Viewport:
		_configure_viewport(node)
	elif node is DirectionalLight3D:
		_configure_light(node)
	elif node is SpotLight3D:
		_remember(node, DESIGNED_SHADOWS, node.shadow_enabled)
		node.shadow_enabled = node.get_meta(DESIGNED_SHADOWS) and get_value(SHADOWS) != Shadows.OFF
	elif node is Camera3D:
		_configure_camera((node as Camera3D).attributes as CameraAttributesPractical)
	elif node is MotionStreak:
		(node as MotionStreak).enabled = get_value(MOTION_BLUR)
	elif node is ReflectionProbe:
		(node as ReflectionProbe).visible = get_value(REFLECTIONS)
	elif node is WorldEnvironment:
		_configure_environment((node as WorldEnvironment).environment)
	elif node is NetLedBars:
		(node as NetLedBars).visible = get_value(NET_LIGHTS)
	elif node is Crowd:
		(node as Crowd).detail = get_value(CROWD_DETAIL)
		(node as Crowd).count = get_value(CROWD_COUNT)


func _configure_viewport(viewport: Viewport) -> void:
	var render_scale: float = get_value(RENDER_SCALE)
	viewport.scaling_3d_mode = (
		Viewport.SCALING_3D_MODE_FSR if render_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	)
	viewport.scaling_3d_scale = render_scale
	viewport.msaa_3d = get_value(MSAA)
	viewport.screen_space_aa = get_value(SCREEN_SPACE_AA)
	viewport.mesh_lod_threshold = get_value(MESH_DETAIL)
	viewport.anisotropic_filtering_level = get_value(TEXTURE_FILTERING)
	# The floodlights are too far away for the coarser depth.
	viewport.positional_shadow_atlas_16_bits = false
	viewport.positional_shadow_atlas_size = FLOODLIGHT_ATLAS_SIZES[get_value(SHADOWS)]
	for quadrant in 4:
		viewport.set_positional_shadow_atlas_quadrant_subdiv(
			quadrant, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
		)


## Cameras without attributes of their own keep everything sharp.
func _configure_camera(attributes: CameraAttributesPractical) -> void:
	if not attributes:
		return
	_remember(attributes, DESIGNED_NEAR_BLUR, attributes.dof_blur_near_enabled)
	_remember(attributes, DESIGNED_FAR_BLUR, attributes.dof_blur_far_enabled)
	var blurs: bool = get_value(DEPTH_OF_FIELD)
	attributes.dof_blur_near_enabled = blurs and attributes.get_meta(DESIGNED_NEAR_BLUR)
	attributes.dof_blur_far_enabled = blurs and attributes.get_meta(DESIGNED_FAR_BLUR)


## Keeps what `object` was made with (see DESIGNED_SHADOWS).
static func _remember(object: Object, key: StringName, value: Variant) -> void:
	if not object.has_meta(key):
		object.set_meta(key, value)


func _configure_light(light: DirectionalLight3D) -> void:
	_remember(light, DESIGNED_SHADOWS, light.shadow_enabled)
	var shadows: Shadows = get_value(SHADOWS)
	light.shadow_enabled = light.get_meta(DESIGNED_SHADOWS) and shadows != Shadows.OFF
	light.directional_shadow_mode = SHADOW_MODES[shadows]


func _configure_environment(environment: Environment) -> void:
	_remember(environment, DESIGNED_SSAO, environment.ssao_enabled)
	_remember(environment, DESIGNED_GLOW, environment.glow_enabled)
	_remember(environment, DESIGNED_GRADING, environment.adjustment_enabled)
	environment.ssao_enabled = (
		environment.get_meta(DESIGNED_SSAO) and get_value(AMBIENT_OCCLUSION) != AmbientOcclusion.OFF
	)
	environment.glow_enabled = environment.get_meta(DESIGNED_GLOW) and get_value(GLOW)
	environment.adjustment_enabled = (
		environment.get_meta(DESIGNED_GRADING) and get_value(COLOR_GRADING)
	)
