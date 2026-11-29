"""Travel coat fitted above the sash with overlapping wind-pulled skirt leaves."""

import math
from parts import SIDES, along_arm, arm_axes, mat
from shapes import loft, ring
from parts.mid_robe import gore
from fabric import grid

NAME, LAYER, PASS = "outer robe", 5, "D0"


def build(ctx):
    profile = [
        (1.45, 0.094, 0.079),
        (1.402, 0.184, 0.119),
        (1.32, 0.183, 0.135),
        (1.22, 0.163, 0.126),
        (1.10, 0.149, 0.115),
        (1.076, 0.153, 0.121),
        (1.055, 0.155, 0.122),
        (1.038, 0.149, 0.117),
        (1.018, 0.159, 0.12),
        (0.988, 0.151, 0.115),
    ]

    def folds(a):
        return 1 + 0.035 * math.sin(7 * a + 0.4) + 0.014 * math.cos(13 * a)

    out = [
        (
            loft(
                "Open coat",
                [
                    ring(
                        (0, 0, z),
                        rx,
                        ry,
                        gap=37,
                        shape=folds,
                        drop=lambda a, z=z: 0.021 * math.sin(2 * a + z * 13),
                    )
                    for z, rx, ry in reversed(profile)
                ],
                mat("outer_robe"),
                32,
                0.002,
            ),
            "body",
        )
    ]
    # Gathered fabric buckles on a diagonal as it disappears under the obi.
    for k in range(3):

        def crease(v, u):
            a = (u - 0.5) * 2.74 + 0.12 * k
            r = 0.153 + 0.004 * math.sin(math.pi * v) + 0.003 * k
            z = 1.036 + k * 0.024 + 0.047 * math.sin(a + 0.75 * k) + v * 0.028
            return (r * math.sin(a), -(0.122 + 0.006 * math.sin(math.pi * v)) * math.cos(a), z)

        out.append((grid(f"Coat gather {k}", crease, 4, 24, mat("outer_robe")), "body"))
    for i, (angle, drift, length, flare, width, color) in enumerate(
        [
            (-8, -44, 0.472, 0.066, 0.142, "pattern"),
            (23, 28, 0.426, 0.064, 0.137, "pattern"),
            (-58, -29, 0.63, 0.116, 0.191, "outer_robe"),
            (67, 36, 0.66, 0.163, 0.205, "outer_robe"),
            (-118, -17, 0.70, 0.082, 0.210, "mid_robe"),
            (115, 15, 0.65, 0.16, 0.215, "mid_robe"),
            (160, 12, 0.73, 0.07, 0.22, "outer_robe"),
            (-176, -16, 0.66, 0.07, 0.21, "scarf"),
        ]
    ):
        out.append(gore(f"Over robe {i + 1:02}", angle, drift, length, flare, width, color, 11 + i, True))
    for s, x in SIDES:
        along, _ = arm_axes(x)
        profile = [
            (-0.015, 0.064),
            (0.08, 0.081),
            (0.17, 0.080),
            (0.21, 0.086),
            (0.23, 0.078),
            (0.272, 0.089),
            (0.292, 0.061),
            (0.32, 0.057),
        ]
        rings = []
        for d, r in profile:

            def sleeve_fold(a, d=d):
                return 1 + 0.09 * math.cos(5 * a + 7 * d) + 0.042 * math.sin(3 * a - 15 * d)

            rings.append(
                ring(
                    along_arm(ctx.j, s, d),
                    r,
                    r * 0.96,
                    axis=along,
                    shape=sleeve_fold,
                    drop=lambda a, d=d: 0.015 * math.sin(2 * a + 9 * d),
                )
            )
        out.append((loft("Gathered sleeve " + s, rings, mat("outer_robe"), 28, 0.002), "body"))
    return out
