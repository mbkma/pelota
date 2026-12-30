## Post-import script of the player animation sets (see export_player_assets.py in
## pelota-files/tools/blender): a rig retargeted to the Pelota skeleton profile (see
## game_rig_bone_map.tres) with its animations.
## Saves the animations listed in the set's AnimationSetImport (SPECS_DIR/<file name>_import.tres)
## with their names, loop modes and markers, as binary files: hundreds of text ones took a match ten
## seconds to load. The back of every one is one curve (see curve_back) and the shoes
## are stiff. The import keeps only the tracks of the profile's bones, so the saved animations play
## on every body.
@tool
extends EditorScenePostImport

const SPECS_DIR: String = "res://scenes/player/animations/"
## Mesh the exporter adds so the rig imports as a skeleton
const SKIN_PROXY: StringName = &"SkinProxy"
## Metadata of the saved gait cycles (see AnimationClipImport)
const CYCLE_TIME_META: StringName = &"cycle_time"
const TRAVEL_SPEED_META: StringName = &"travel_speed"
## The back from the pelvis to the chest, and the share of the turn between them each bone has
## taken: a back bends most at the loins and hardly between the ribs
const BACK_BONES: Array[StringName] = [
	&"Hips",
	&"Spine",
	&"LowerChest",
	&"Chest",
	&"UpperChest",
]
const BACK_SHARES: Array[float] = [0.0, 0.45, 0.75, 0.95, 1.0]
## Bones that stay in line with the foot: a shoe does not bend
const TOES_BONES: Array[StringName] = [&"LeftToes", &"RightToes"]


func _post_import(scene: Node) -> Object:
	var source: String = get_source_file()
	var spec_path: String = SPECS_DIR.path_join(source.get_file().get_basename() + "_import.tres")
	assert(ResourceLoader.exists(spec_path), "%s has no import spec %s" % [source, spec_path])
	var spec: AnimationSetImport = load(spec_path)
	var player: AnimationPlayer = scene.find_child("AnimationPlayer", true, false)
	var skeleton: Skeleton3D = scene.get_node("%GeneralSkeleton")
	for clip in spec.clips:
		assert(player.has_animation(clip.source), "%s has no animation %s" % [source, clip.source])
		var animation: Animation = player.get_animation(clip.source).duplicate(true)
		animation.resource_name = clip.name
		animation.loop_mode = Animation.LOOP_LINEAR if clip.loop else Animation.LOOP_NONE
		for marker in animation.get_marker_names():
			animation.remove_marker(marker)
		if clip.start_time > 0.0:
			cut_start(animation, clip.start_time)
		curve_back(animation, skeleton)
		stiffen_shoes(animation)
		for marker in clip.markers:
			var time: float = clip.markers[marker]
			assert(time <= animation.length, "%s: %s after the end" % [clip.name, marker])
			animation.add_marker(marker, time)
		if clip.cycle_time > 0.0:
			animation.set_meta(CYCLE_TIME_META, clip.cycle_time)
			animation.set_meta(TRAVEL_SPEED_META, clip.travel_speed)
		_check_tracks(animation, skeleton)
		var path: String = spec.output_dir.path_join(String(clip.name) + ".res")
		var error: Error = ResourceSaver.save(animation, path)
		assert(error == OK, "Could not save %s: %s" % [path, error_string(error)])
	scene.find_child(SKIN_PROXY, true, false).free()
	return scene


## Cuts the first `seconds` off `animation`.
static func cut_start(animation: Animation, seconds: float) -> void:
	for track in animation.get_track_count():
		var type: Animation.TrackType = animation.track_get_type(track)
		var first: Variant
		match type:
			Animation.TYPE_POSITION_3D:
				first = animation.position_track_interpolate(track, seconds)
			Animation.TYPE_ROTATION_3D:
				first = animation.rotation_track_interpolate(track, seconds)
			Animation.TYPE_SCALE_3D:
				first = animation.scale_track_interpolate(track, seconds)
		while animation.track_get_key_count(track) > 0:
			if animation.track_get_key_time(track, 0) > seconds:
				break
			animation.track_remove_key(track, 0)
		for key in animation.track_get_key_count(track):
			animation.track_set_key_time(
				track, key, animation.track_get_key_time(track, key) - seconds
			)
		animation.track_insert_key(track, 0.0, first)
	animation.length -= seconds


## Bends the back of `animation` in one curve from the pelvis to the chest (see BACK_SHARES), which
## both stay turned as they are. The joints of a captured back lie elsewhere than those of
## `skeleton`: taken over one by one they kink the lower back.
static func curve_back(animation: Animation, skeleton: Skeleton3D) -> void:
	var bones: Array[int] = []
	var tracks: Array[NodePath] = []
	var times: Dictionary[float, bool] = {}
	for bone_name in BACK_BONES:
		bones.append(skeleton.find_bone(bone_name))
		tracks.append(NodePath("%GeneralSkeleton:" + bone_name))
		var track: int = animation.find_track(tracks[-1], Animation.TYPE_ROTATION_3D)
		if track != -1:
			for key in animation.track_get_key_count(track):
				times[animation.track_get_key_time(track, key)] = true
	if times.is_empty():
		return

	var rests: Array[Quaternion] = []
	for bone in bones:
		rests.append(skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion())
	var curved: Array[Dictionary] = [{}, {}, {}, {}, {}]
	for time: float in times:
		var turns: Array[Quaternion] = []
		for i: int in [0, bones.size() - 1]:
			var pose: Transform3D = ClipPose.bone_pose(animation, skeleton, bones[i], time)
			turns.append(pose.basis.get_rotation_quaternion() * rests[i].inverse())
		var below: Quaternion = turns[0] * rests[0]
		for i in range(1, bones.size()):
			var rotation: Quaternion = turns[0].slerp(turns[1], BACK_SHARES[i]) * rests[i]
			curved[i][time] = below.inverse() * rotation
			below = rotation
	for i in range(1, bones.size()):
		var track: int = animation.find_track(tracks[i], Animation.TYPE_ROTATION_3D)
		if track != -1:
			animation.remove_track(track)
		track = animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, tracks[i])
		for time: float in curved[i]:
			animation.rotation_track_insert_key(track, time, curved[i][time])


## Keeps the toes in line with the foot. FootworkModifier puts the tip of the shoe on the ground.
static func stiffen_shoes(animation: Animation) -> void:
	for bone_name in TOES_BONES:
		var track: int = animation.find_track(
			NodePath("%GeneralSkeleton:" + bone_name), Animation.TYPE_ROTATION_3D
		)
		if track != -1:
			animation.remove_track(track)


## Every track has to drive a bone of the skeleton.
func _check_tracks(animation: Animation, skeleton: Skeleton3D) -> void:
	for track in animation.get_track_count():
		var bone: String = animation.track_get_path(track).get_concatenated_subnames()
		assert(skeleton.find_bone(bone) != -1, "%s animates %s" % [animation.resource_name, bone])
