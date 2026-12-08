"""T-130 hand-authored jump poses on the existing Ronin leg solver.

Runtime owns airborne elevation. These clips shape the pose relative to that flight.
Takeoff and landing keep both foot balls planted while the hips compress.
"""
import dash

TAKEOFF = 0.08
AIR = 0.68
LAND = 0.14


def _upper(pitch, arms, scarf):
    pose = dash._upper(6.0, 3.0, dash._arms(*arms), dash._cloth(scarf, -4.0, 12.0))
    pose.update(dash._head_level(pitch + 9.0))
    return pose


def _keys(body):
    rest = body.rest_ball()
    neutral = dash._key(0.0, 0.0, (0.0, 0.0, 0.0), rest, rest,
                        _upper(0.0, (0.0, -12.0, 0.0, 0.0), 2.0))
    load = dash._key(0.0, -0.17, (24.0, 0.0, 0.0), rest, rest,
                     _upper(24.0, (22.0, -55.0, 0.0, 0.0), 8.0))
    push = dash._key(0.0, 0.0, (10.0, 0.0, 0.0),
                     (rest[0], 0.0, 48.0), (rest[0], 0.0, 48.0),
                     _upper(10.0, (-55.0, -75.0, 0.0, 2.0), 20.0))
    tuck = dash._key(0.0, 0.0, (8.0, 0.0, 0.0),
                     (rest[0] + 0.23, 0.26, 52.0), (rest[0] - 0.05, 0.16, 56.0),
                     _upper(8.0, (-22.0, -65.0, 0.0, 4.0), 27.0))
    reach = dash._key(0.0, 0.0, (8.0, 0.0, 0.0), rest, rest,
                      _upper(8.0, (-12.0, -35.0, 0.0, 2.0), 10.0))
    return neutral, load, push, tuck, reach


def _sampler(rig_module, kind):
    body = dash._Body(rig_module)
    neutral, load, push, tuck, reach = _keys(body)
    tracks = {
        "takeoff": [(0.0, neutral), (0.45, load), (1.0, push)],
        "air": [(0.0, push), (0.42, tuck), (1.0, reach)],
        "land": [(0.0, reach), (0.33, load), (1.0, neutral)],
    }[kind]

    def sample(t):
        root = dash._track(tracks, t, "root")
        hips = dash._track(tracks, t, "hips")
        feet = {s: dash._track(tracks, t, s) for s in ("R", "L")}
        upper = dash._track(tracks, dash._lagged(t, 0.04), "upper")
        return body.solve(root, hips, feet, upper, {"R": kind != "air", "L": kind != "air"})

    sample.native_root = True
    return sample


def make_takeoff(rig_module):
    return _sampler(rig_module, "takeoff")


def make_air(rig_module):
    return _sampler(rig_module, "air")


def make_land(rig_module):
    return _sampler(rig_module, "land")
