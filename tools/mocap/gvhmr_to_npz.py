# Converts a GVHMR result (hmr4d_results.pt, SMPL-X parameters in GVHMR's gravity-aligned y-up world)
# into a small, dependency-free .npz motion file that tools/blender/import_mocap_animation.py
# retargets onto the player rig.
#
# Run it with GVHMR's Python environment, from the GVHMR checkout (it needs the SMPL-X body model in
# inputs/checkpoints/body_models/smplx/SMPLX_NEUTRAL.npz):
#   cd ~/opt/GVHMR && .venv/bin/python <pelota>/tools/mocap/gvhmr_to_npz.py outputs/demo/serve/hmr4d_results.pt serve.npz
#
# The .npz holds, in Blender's z-up coordinates (SMPL +z forward becomes Blender -y):
#   rest_joints  (22, 3)     SMPL-X body joint positions of the subject's T-pose, feet on z=0
#   parents      (22,)       SMPL body joint parents (-1 for the pelvis)
#   global_rots  (F, 22, 3, 3) world rotation of every joint relative to its T-pose orientation
#   pelvis       (F, 3)      world position of the pelvis joint
#   fps          ()          real-time frame rate of the motion: GVHMR works on 30 fps video, so 30 times
#                            the slow motion factor of a slow motion video (--fps)

import argparse
import sys

import numpy as np
import torch

SMPL_PARENTS = np.array([-1, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 9, 12, 13, 14, 16, 17, 18, 19])
NUM_JOINTS = 22
# Rotation from GVHMR's y-up world to Blender's z-up world: (x, y, z) -> (x, -z, y).
Y_UP_TO_Z_UP = np.array([[1.0, 0.0, 0.0], [0.0, 0.0, -1.0], [0.0, 1.0, 0.0]])


def axis_angle_to_matrix(axis_angle):
    angle = np.linalg.norm(axis_angle, axis=-1, keepdims=True)
    axis = axis_angle / np.maximum(angle, 1e-12)
    x, y, z = axis[..., 0], axis[..., 1], axis[..., 2]
    zero = np.zeros_like(x)
    skew = np.stack([zero, -z, y, z, zero, -x, -y, x, zero], axis=-1).reshape(axis.shape[:-1] + (3, 3))
    angle = angle[..., None]
    return np.eye(3) + np.sin(angle) * skew + (1.0 - np.cos(angle)) * (skew @ skew)


def rest_joints(betas):
    sys.path.insert(0, ".")
    from hmr4d.utils.smplx_utils import make_smplx

    body_model = make_smplx("supermotion")
    output = body_model(betas=torch.from_numpy(betas[None]).float())
    joints = output.joints[0, :NUM_JOINTS].detach().numpy().astype(np.float64)
    sole_height = float(output.vertices[0, :, 1].min())
    return joints, sole_height


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("results", help="GVHMR hmr4d_results.pt")
    parser.add_argument("output", help="motion .npz to write")
    parser.add_argument("--fps", type=float, default=30.0, help="real-time frame rate of the motion")
    args = parser.parse_args()

    params = torch.load(args.results, map_location="cpu")["smpl_params_global"]
    global_orient = params["global_orient"].numpy().astype(np.float64)
    body_pose = params["body_pose"].numpy().astype(np.float64).reshape(-1, NUM_JOINTS - 1, 3)
    transl = params["transl"].numpy().astype(np.float64)
    betas = params["betas"].numpy().astype(np.float64).mean(axis=0)

    local_rots = axis_angle_to_matrix(np.concatenate([global_orient[:, None], body_pose], axis=1))
    rest, sole_height = rest_joints(betas)  # y-up, T-pose
    frames = local_rots.shape[0]

    # Forward kinematics (SMPL rotates every joint about its rest position).
    global_rots = np.empty_like(local_rots)
    positions = np.empty((frames, NUM_JOINTS, 3))
    global_rots[:, 0] = local_rots[:, 0]
    positions[:, 0] = rest[0] + transl
    for joint in range(1, NUM_JOINTS):
        parent = SMPL_PARENTS[joint]
        global_rots[:, joint] = global_rots[:, parent] @ local_rots[:, joint]
        positions[:, joint] = positions[:, parent] + np.einsum(
            "fij,j->fi", global_rots[:, parent], rest[joint] - rest[parent]
        )

    # To Blender's z-up world.
    convert = Y_UP_TO_Z_UP
    global_rots = convert @ global_rots @ convert.T
    positions = positions @ convert.T
    rest = rest @ convert.T

    # Floor: the lowest joint of the clip is as high above the floor as the lowest joint of the T-pose
    # is above its soles (the joints sit inside the feet).
    joint_above_sole = rest[:, 2].min() - sole_height
    positions[:, :, 2] -= positions[:, :, 2].min() - joint_above_sole
    rest[:, 2] -= sole_height
    # Start above the origin.
    positions[:, :, :2] -= positions[0, 0, :2]

    np.savez(
        args.output,
        rest_joints=rest,
        parents=SMPL_PARENTS,
        global_rots=global_rots,
        pelvis=positions[:, 0],
        fps=np.float64(args.fps),
    )
    print("wrote %s: %d frames" % (args.output, frames))


if __name__ == "__main__":
    main()
