"""Retarget sampled world landmarks to one fixed-length in-place skeleton."""
import numpy as np
from scipy.spatial.transform import Rotation, Slerp
from scipy.ndimage import gaussian_filter1d
from scipy.interpolate import CubicSpline, PchipInterpolator

from geometry import NAMES, PARENTS, blend, unit


def rotation(pitch=0., yaw=0., roll=0.):
    # Degrees. Rotate around local X, then Z, then vertical Y.
    angles = np.column_stack(np.broadcast_arrays(pitch, roll, yaw))
    return Rotation.from_euler("xzy", angles, degrees=True).as_matrix()


def arc(u, v):
    u, v = np.broadcast_arrays(unit(u), unit(v))
    q = np.column_stack((np.cross(u, v), 1 + (u * v).sum(1)))
    return Rotation.from_quat(q).as_matrix()


STRIDE_METRES = {"walk": .76, "run": 1.36}


def step(phase, run):
    # Plant the supporting foot against a constant forward pace. Recover the
    # entire stride during swing, delaying the running knee past the skirt.
    stride = STRIDE_METRES["run" if run else "walk"]
    if run:
        keys = [0, .14, .34, .49, .60, .75, .92, 1.]
        pitch = [-4, 0, 14, 43, 55, 30, -4, -4]
        height, reach, toe_off = .135, .198, .35
        recover = CubicSpline([.41, .49, .60, .75, .88, .968],
                              [0, .036, .176, .715, 1.235, stride], bc_type="clamped")
        travel = recover(phase.clip(.41, .968))
    else:
        keys = [0, .14, .43, .57, .69, .8, .94, 1.]
        pitch = [-7, 0, 0, 12, 27, 12, -5, -7]
        height, reach, toe_off = .05, .211, .57
        travel = stride * blend(.619, .962, phase)
    lift = height * np.sin(np.pi * np.clip((phase - toe_off) / (1 - toe_off), 0, 1)) ** 2
    toe = CubicSpline(keys, pitch, bc_type="periodic")(phase)

    def roll(deg):
        # Offset ankle translation by heel/toe rotation about the contact.
        angle = np.deg2rad(deg)
        return .1074 * np.sin(angle) + np.where(angle >= 0, .125, -.060) * (1 - np.cos(angle))

    forward = reach + travel - stride * phase + roll(toe) - roll(pitch[0])
    return forward, lift, toe


def plant(rest, side, pelvis, height, z, lift, pitch):
    # Solve sagittal two-link IK against boot heel/toe height. Keep target
    # bone lengths and compensate for the slight bend in the scanned stance.
    hip, knee, ankle = [rest[NAMES.index(name + side)] for name in ("Thigh_", "Knee_", "Foot_")]
    upper, lower = (knee - hip)[1:], (ankle - knee)[1:]
    a, b = np.linalg.norm(upper), np.linalg.norm(lower)
    offset = pelvis @ (hip - rest[NAMES.index("Hips")])
    angle = np.radians(pitch)
    sole = ankle[1] * np.cos(angle) + np.where(pitch >= 0, .12, -.06) * np.sin(angle)
    dy = height + offset[:, 1] - sole - lift
    dz = z - offset[:, 2] - rest[NAMES.index("Hips"), 2]
    distance = np.clip(np.hypot(dy, dz), abs(a - b) + 1e-4, a + b - .0008)
    bend = np.arccos(((distance ** 2 - a ** 2 - b ** 2) / (2 * a * b)).clip(-1, 1))
    thigh = np.arctan2(-dz, dy) - np.arctan2(b * np.sin(bend), a + b * np.cos(bend))
    return (np.degrees(thigh - np.arctan2(-upper[1], -upper[0])),
            np.degrees(thigh + bend - np.arctan2(-lower[1], -lower[0])))


def connect_guard(clip, times, matrices, idle):
    # Match the complete guard on entry and exit, including the tip of the
    # blade. Only hit needs a second breathing loop after its long recovery.
    idle_times, guard = idle
    cycle = np.zeros_like(times)
    if clip == "hit":
        cycle = np.mod(times - times[-1], idle_times[-1])
        cycle[times < .11] = times[times < .11]
        weights = 1 - blend(0, .11, times) + blend(.70, 1.73, times)
    elif clip == "attack":
        # Keep the key cut and counter in their source time slots. Wind up
        # from the low guard and let the wrist follow through after the lift.
        weights = 1 - blend(0, .225, times) + blend(.93, times[-1], times)
    else:
        weights = 1 - blend(0, .17, times)  # death has no recovery
    for k in range(1, len(NAMES)):
        loop = Slerp(idle_times, Rotation.from_matrix(guard[:, k]))(cycle)
        pose = Rotation.from_matrix(matrices[:, k])
        delta = (pose.inv() * loop).as_rotvec()
        matrices[:, k] = (pose * Rotation.from_rotvec(delta * weights[:, None])).as_matrix()


def clear_sleeves(clip, times, matrices, rest):
    if clip == "attack":
        # Ease both elbows around the waist after blending the guard. The
        # rotations are still in world space, so the wrist and blade keep
        # their orientations. Both pulses stop short of the cutting accents.
        t = times / times[-1]
        right = 7 * (blend(.02, .18, t) - blend(.18, .30, t))
        right += 13.5 * (blend(.43, .54, t) - blend(.54, .63, t))
        left = CubicSpline([0, .067, .19, .245, .35, .43, .50, .63, .81, .92, 1],
                           [0, 14, 3, 5, 21.5, 3, 10, 8.5, 13, 11, 0], bc_type="clamped")(t)
    elif clip == "death":
        # Open the elbows as the knees buckle, then release the free
        # sleeve again as the upper body tilts before landing.
        right = 2.5 * (blend(.03, .135, times) - blend(.22, .39, times))
        left = 7 * (blend(.03, .14, times) - blend(.165, .31, times))
        left += 6.5 * (blend(2.61, 2.715, times) - blend(2.75, 2.90, times))
    else:
        return
    lateral = matrices[:, NAMES.index("Chest"), :, 0]
    for side, sign, angle in (("R", -1, right), ("L", 1, left)):
        shoulder = NAMES.index("Arm_" + side)
        bone = rest[NAMES.index("Elbow_" + side)] - rest[shoulder]
        axis = matrices[:, shoulder] @ bone
        turn = unit(np.cross(axis, sign * lateral)) * np.radians(angle[:, None])
        matrices[:, shoulder] = Rotation.from_rotvec(turn).as_matrix() @ matrices[:, shoulder]


def retarget(clip, times, landmarks, rest, equipment=False):
    # Rest axes vary across the six FBX conversions. Use world-space segment
    # directions, never the local source quaternion as a target joint rotation.
    t = times / times[-1]
    loop = clip in ("idle", "walk", "run")
    p = gaussian_filter1d(landmarks, 1.1, axis=0, mode="nearest")
    if loop:
        p += (p[0] - p[-1])[None] * blend(.45, 1., t)[:, None, None]
    up = unit(p[:, 5] - p[:, 1])
    front = unit(np.cross(p[:, 9] - p[:, 14], up))
    yaw = np.degrees(np.arctan2(front[:, 0], front[:, 2]))
    pitch = np.degrees(np.arctan2(up[:, 2], up[:, 1]))
    roll = np.degrees(np.arcsin(-up[:, 0]))
    hurt = clip in ("hit", "death")
    collapse = clip == "death"
    zeros = np.zeros_like(t)
    fall = buckle = recoil = zeros
    if collapse:
        # Knees yield before the torso pivots. A short rebound after first
        # contact lets the shoulder, head and train settle at separate times.
        buckle = PchipInterpolator([0, .17, .36, .56, .65, .72, .785, 1],
                                  [0, .22, .12, .56, 1., .6, 0, 0])(t)
        fall = PchipInterpolator([0, .56, .63, .71, .765, .79, .819, .88, 1],
                                 [0, 0, .08, .43, .89, 1., .969, 1., 1.])(t)
    if clip == "hit":
        recoil = PchipInterpolator([0, .043, .105, .19, .28, .39, 1],
                                   [0, 1., .45, .55, .12, 0, 0])(t)
    # Both supplied reactions end prone and their pelvis stays at standing
    # height. Keep the recoil for hit, recover to guard and ground death.
    recover = blend(.12, .41, t) if clip == "hit" else blend(.53, .76, t) * collapse
    weight = 1 - recover
    swing = clip == "attack"
    gait = clip in ("walk", "run")
    run = clip == "run"
    idle = clip == "idle"
    # The two source cycles have different contact phases. Locate the left
    # forward plant in each, then drive alternate contacts half a cycle apart.
    phase = (t - t[np.argmax(p[:, 20, 2] - p[:, 25, 2])]) % 1
    stride = np.cos(2 * np.pi * phase)
    bounce = np.cos(4 * np.pi * phase)
    flight = .025 * np.sin(np.pi * blend(.70, 1, (phase * 2) % 1)) ** 2 if run else t * 0
    breath = np.sin(2 * np.pi * t)
    yaw *= (.68 if swing else .38 if run else .5) * weight
    pitch = np.clip(pitch, -30, 20) * (.54 if hurt else .67) * weight
    roll = np.clip(roll, -13, 13) * .48 * weight
    if hurt:
        pitch += 17 * buckle - 10 * recoil
        yaw -= 11 * buckle + 12 * recoil
        roll += 7 * buckle + 6 * recoil
    if idle:
        yaw = 9 + yaw * .48
        pitch += 1.45 * breath + 2
        roll += 2 + .55 * breath
    if gait:
        yaw = .43 * yaw + (11 if run else 6) * stride
        pitch += (5 if run else 2) + (2 if run else 1) * bounce
        roll = .3 * roll - 2 * np.sin(2 * np.pi * phase)
    if swing:
        # Two accents aligned to the supplied outward cut and rising return.
        strike = PchipInterpolator([0, .23, .405, .53, .65, .85, 1],
                                   [0, -.34, 1, .2, .74, 0, 0])(t)
        yaw += 13 * strike
        pitch += 8 * strike
        roll += 5 * strike
    basis = rotation(89 * fall, 7 * fall, -5 * fall)
    hip_twist = (-7 if run else -4) * stride if gait else .25 * yaw
    head_yaw = .32 * yaw if gait else .48 * yaw
    head_pitch = .29 * pitch if gait else .64 * pitch
    if idle:
        head_yaw -= 7
        head_pitch -= 2
    if swing:
        head_yaw = np.interp(t + .045, t, yaw) * .46
    if collapse:
        head_yaw -= 41 * blend(.67, .84, t)
        head_pitch += 18.5 * fall
    # The long back sheet must clear the retreating shoulder. Trail the
    # stride slightly and smooth the reversal between the two sword cuts.
    hair_pitch = .5 * pitch + 3.2 + 14 * fall + 8 * recoil
    hair_yaw = .45 * yaw - 10 * fall
    if clip == "hit":
        # The lower locks keep moving after the first shoulder recoil,
        # then settle behind the sword sleeve as the guard returns.
        drift = blend(.025, .096, t) - blend(.136, .245, t)
        hair_pitch += 5 * drift
        hair_yaw -= 4 * drift
    if collapse:
        # First clear the bracing arm, then fan across the back at impact.
        lift = blend(.544, .615, t) - blend(.615, .70, t)
        settle = blend(.63, .797, t)
        hair_pitch += 4 * (lift + settle)
        hair_yaw += 6 * settle
    if gait:
        hair_pitch += 20 + 3 * bounce if run else 4
        hair_yaw += (8 if run else 3) * np.cos(2 * np.pi * phase - .15)
    if swing:
        hair_pitch += PchipInterpolator([0, .11, .24, .38, .48, .76, 1],
                                        [0, 6, 15, 21, 19, 7, 0])(t)
        hair_yaw = gaussian_filter1d(yaw * .64, 3.1)
        # The rear locks trail the wind-up, then clear the raised left cuff.
        hair_yaw += PchipInterpolator([0, .14, .26, .41, .59, 1], [0, 0, -4, 3, 0, 0])(t)
    mat = {
        "Root": np.broadcast_to(np.eye(3), (len(t), 3, 3)),
        "Hips": basis @ rotation(.22 * pitch, hip_twist, .4 * roll),
        "Spine": basis @ rotation(.61 * pitch + 13.5 * fall, .56 * yaw, .63 * roll),
        "Chest": basis @ rotation(pitch + 23 * fall, yaw, roll),
        "Neck": basis @ rotation(.92 * pitch + 22 * fall, .72 * yaw - 24 * fall, roll),
        "Head": basis @ rotation(head_pitch, head_yaw, .65 * roll + 8 * fall),
        "Hair": basis @ rotation(hair_pitch, hair_yaw, .6 * roll),
    }
    mat["Crown"] = mat["Head"]

    def segment(i):
        return unit(p[:, i + 1] - p[:, i])

    trail_lift = np.zeros_like(t)
    for side, sign, arm in (("R", -1, 14), ("L", 1, 9)):
        upper = segment(arm)
        lower = segment(arm + 1)
        foot_phase = (phase + (.5 if side == "R" else 0)) % 1
        if gait:
            wave = np.cos(2 * np.pi * (foot_phase - .055))
            upper[:, 2] = .30 * upper[:, 2] - (.79 if run else .48) * wave
            lower[:, 2] = .27 * lower[:, 2] + (.61 if run else .32) - .41 * wave
        if idle and side == "R":
            upper[:, 2] -= .18
            lower[:, 2] += .37 + .055 * breath
        if swing and side == "R":
            upper[:, 2] += .87 * strike
            upper[:, 1] += .34 * strike
            lower[:, 2] += .38 * strike
            lower[:, 1] += .29 * strike
        if swing and side == "L":
            upper[:, 2] -= .88 * strike
            lower[:, 0] += .38 * strike
        shoulder, elbow, wrist = ("Arm_" + side, "Elbow_" + side, "Hand_" + side)
        for name, end, direction in ((shoulder, elbow, upper), (elbow, wrist, lower)):
            bone = rest[NAMES.index(end)] - rest[NAMES.index(name)]
            # Preserve the guard's negative space between the cuffs and gown.
            w = (.76 if swing else .65 if gait else .55) * weight
            d = unit(unit(bone) * (1 - w[:, None]) + direction * w[:, None])
            if idle or gait:
                # Allow the wide cuffs to pass the chains. Ease into the
                # limit instead of freezing the arm at maximum extension.
                minimum = .43 if name == shoulder else .22
                if idle:
                    minimum = (.38 if side == "L" else .32) if name == shoulder else .17
                if run:
                    minimum -= .09 * abs(wave)
                lateral = (sign * d[:, 0] - minimum) / .035
                d[:, 0] = sign * (minimum + .035 * np.logaddexp(0., lateral))
            elif name == shoulder:
                d[:, 0] = sign * np.maximum(.16 if swing else .24, sign * d[:, 0])
            else:
                d[:, 0] = sign * np.maximum(-.45 if swing else -.085, sign * d[:, 0])
            if collapse:
                # Brace the left palm away from the face. The sword arm
                # relaxes along the outside of the gown, clear of the knees.
                if side == "L":
                    brace = [.79, -.47, .14] if name == shoulder else [.43, .87, .25]
                    reach = blend(.60, .80, t)
                else:
                    brace = [-.64, -.79, .32] if name == shoulder else [-.48, -.89, .33]
                    reach = blend(.61, .83, t)
                d = unit(d * (1 - reach[:, None]) + np.array(brace) * reach[:, None])
            if clip == "hit":
                d[:, 0] += sign * .37 * recoil
                d[:, 2] += (.34 if name == elbow else -.25) * recoil
            mat[name] = basis @ arc(bone, d)
        mat[wrist] = mat[elbow]

        foot_angle = t * 0
        if gait:
            z, lift, foot_angle = step(foot_phase, run)
            trail_lift = np.maximum(trail_lift, blend(.085, .31, -z) + .34 * blend(.03, .13, lift))
            height = (.854 - .016 * bounce) if run else (.885 - .012 * bounce)
            hip, knee = plant(rest, side, mat["Hips"], height, z, lift, foot_angle)
        elif swing:
            advance = blend(.2, .4, t) - blend(.70, .89, t)
            z = .115 + .118 * advance if side == "R" else -.122
            lift = .038 * np.sin(advance * np.pi) if side == "R" else 0
            hip, knee = plant(rest, side, mat["Hips"], .877 - .049 * strike, z, lift, foot_angle)
        elif idle:
            hip, knee = plant(rest, side, mat["Hips"], .902 + .003 * breath, -.072 * sign, 0, foot_angle)
        else:
            flex = np.maximum(-pitch, 0)
            hip = -flex * .72 - buckle * 29 - (18.7 - .75 * sign) * fall - 6 * recoil
            knee = flex * .62 + buckle * 33 + (1 + 1.5 * sign) * fall + 6 * recoil
            foot_angle = np.maximum(knee, 0) * .58
        spread = sign * ((3 if swing else 0) + (4 + sign) * fall)
        mat["Thigh_" + side] = basis @ rotation(hip, 0, spread)
        mat["Knee_" + side] = basis @ rotation(knee, 0, spread * .45)
        mat["Foot_" + side] = basis @ rotation(foot_angle, sign * (7 if idle or swing else 2), .2 * spread)

    # Guide the tip around the right cuff and keep the whole weapon rigid.
    tip_axis = np.array([-.262, -.406, .181])
    if swing:
        reach = p[:, 16] - p[:, 14]
        target = np.column_stack((3.7 * reach[:, 0] - .20,
                                  2.8 * reach[:, 1] + .55, .89 + .16 * strike))
    elif gait:
        target = np.column_stack((t * 0 - .81, -.66 + .09 * stride, .38 + .38 * stride))
    else:
        target = np.column_stack((-.56 - fall * .21 - .74 * buckle, -.76 + .15 * segment(15)[:, 2] * weight,
                                  .46 - .70 * segment(15)[:, 2] * weight - .36 * fall - .61 * buckle))
        if equipment:
            # Reserve space for the optional longer blade by lifting the
            # guard slightly. On the ground, turn the edge off the floor.
            target[:, 1] += .095 * (1 - fall)
            target[:, 2] -= .018 * fall
    # Rotate the gloved hand with the hilt. Clamp wrist deviation so the
    # running arm and falling guard can't bend the grip through the fingers.
    hand = mat["Hand_R"]
    goal = (basis @ target[:, :, None])[:, :, 0]
    adjustment = Rotation.from_matrix(arc(hand @ tip_axis, goal)).as_rotvec()
    turn = np.linalg.norm(adjustment, axis=1, keepdims=True)
    adjustment *= np.minimum(1., np.deg2rad(34.) / np.maximum(1e-8, turn))
    mat["Sword"] = mat["Hand_R"] = Rotation.from_rotvec(adjustment).as_matrix() @ hand
    mat["Grip_L"] = mat["Hand_L"]
    legs = [Rotation.from_matrix(mat[k]).as_rotvec()[:, 0] for k in ("Thigh_R", "Thigh_L")]
    lead, trail = np.degrees(np.min(legs, axis=0)), np.degrees(np.max(legs, axis=0))
    hem_angle = np.minimum(lead, 0) * .75
    train_angle = np.maximum(trail, 0) * .61
    if gait:
        # Pull the train behind the heel during push-off. Choose either
        # kicking boot so the dress stays continuous as the legs pass.
        train_angle = (9 if run else 3) + (13 if run else 8) * trail_lift
        hem_angle = np.clip(hem_angle, -18 if run else -11, -6)
    if collapse:
        hem_angle = hem_angle * (1 - fall) - 1.6 * fall
        train_angle += 17 * buckle
    mat["Hem"] = basis @ rotation(hem_angle, .22 * yaw, .23 * roll)
    mat["Train"] = basis @ rotation(train_angle * (1 - fall) - 14 * fall, .16 * yaw, .1 * roll)
    return np.stack([mat[name] for name in NAMES], axis=1), flight


def verify_stride(clip, times, matrices, bias, points, joints, weights, ground_y):
    # Measure the displacement of the same contact vertex over each pair
    # of keys. Sum absolute errors so opposing slides cannot cancel out.
    travel = STRIDE_METRES[clip] * np.diff(times) / times[-1]
    for side in ("L", "R"):
        foot = NAMES.index("Foot_" + side)
        sole = (joints[:, 0] == foot) & (weights[:, 0] > .9999) & (points[:, 1] < .05)
        path = points[sole] @ matrices[:, foot].transpose(0, 2, 1) + bias[:, foot, None]
        heights = path[:, :, 1] - ground_y[:, None]
        gaps = (heights[:-1] + heights[1:]) * .5
        contact = gaps.min(1) < .003
        index = (np.arange(len(travel)), gaps.argmin(1))
        error = np.diff(path[:, :, 2], axis=0)[index] + travel
        slip = np.abs(error[contact]).sum()
        print(f"  foot {side}: {contact.sum()} planted intervals, {slip * 1000:.2f} mm fore-aft slip")
        if contact.mean() < .30 or not np.isfinite(slip) or slip > .005:
            raise ValueError(f"Foot sliding in {clip}: {side}")


def ground(clip, times, matrices, flight, rest, points, joints, weights, blade, boots):
    # Analytic skin pass covers the full surface at every key, including the
    # last death pose. Translation is vertical only, leaving travel to the game.
    loc = np.zeros(matrices.shape[:2] + (3,))
    for k, parent in enumerate(PARENTS[1:], 1):
        loc[:, k] = loc[:, parent] + matrices[:, parent] @ (rest[k] - rest[parent])
    bias = loc - np.einsum("fkij,kj->fki", matrices, rest)
    shoe = np.full(len(matrices), np.inf)
    steel = np.full_like(shoe, np.inf)
    ground_y = np.full_like(shoe, np.inf)
    for lo in range(0, len(matrices), 12):
        s = slice(lo, lo + 12)
        y = np.zeros((len(matrices[s]), len(points)))
        for i, w in zip(joints.T, weights.T):
            active = w > 0
            m = matrices[s][:, i[active], 1, :]
            y[:, active] += (np.einsum("fij,ij->fi", m, points[active])
                             + bias[s][:, i[active], 1]) * w[active]
        ground_y[s] = y.min(1) - flight[s]
        steel[s] = y[:, blade].min(1)
        shoe[s] = y[:, boots].min(1)
    if not np.isfinite(ground_y).all():
        raise ValueError("Invalid pose")
    if clip in STRIDE_METRES:
        verify_stride(clip, times, matrices, bias, points, joints, weights, ground_y)
    if (steel - ground_y).min() < .03 or (clip != "death" and (shoe - ground_y - flight).max() > .001):
        raise ValueError(f"Loss of ground contact or blade clearance in {clip}")
    if clip == "death":
        # Keep both boot tips near the floor without propping up the rest of
        # the figure. Check left, right, lower dress and head separately.
        last = y[-1] - ground_y[-1]
        contact = [boots & (points[:, 0] < 0), boots & (points[:, 0] > 0),
                   ~boots & ~blade & (points[:, 1] < .65), points[:, 1] > 1.4]
        gaps = np.array([last[m].min() for m in contact])
        print("  end contact (R L dress head) m", gaps.round(4))
        if gaps.max() > .01 or (shoe - ground_y).max() > .025:
            raise ValueError("Contact lost during collapse")
    print(f"  floor y {ground_y.min():+.3f}..{ground_y.max():+.3f} m, "
          f"shoe gap {(shoe - ground_y).max():.3f} m, tip clearance {(steel - ground_y).min():.3f} m")
    return np.column_stack([ground_y * 0, -ground_y, ground_y * 0])
