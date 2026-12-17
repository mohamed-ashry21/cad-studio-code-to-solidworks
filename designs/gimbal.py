# Two-axis gimbal with a reticle seeker head.
# Units: mm. Y is up (same as SolidWorks). Edit any number: the model follows.
import math

project("Gimbal")

# ---------------- parameters ----------------
MODULE, GEAR_TEETH, PINION_TEETH, GEAR_W = 2, 40, 20, 15     # gimbal gears
BRG_ID, BRG_OD, BRG_W = 20, 42, 12                           # 6004 bearings
PIN_D, SIDE_GAP, ARM_T, PLATFORM_T, BASE_T = 8, 2, 16, 10, 10
HX, HY, HZ = 100, 80, 120                                     # house size
WALL, LID_T, TILT_CLEARANCE = 3, 3, 8
LENS_D, LENS_T, FOCAL = 25.4, 4, 40                           # objective lens
RET_D, RET_T, RET_SPOKES = 24, 0.6, 6                         # rising-sun reticle
RBRG_ID, RBRG_OD, RBRG_W = 25, 37, 7                          # 61805 reticle bearing
RET_MODULE, RET_TEETH, RMOT_TEETH, RGEAR_W = 0.5, 60, 60, 5
MOTOR_SQ, MOTOR_L, MOTOR_PILOT, MOTOR_SHAFT, MOTOR_SHAFT_L, MOTOR_HOLES = 20, 30, 15, 4, 15, 16  # NEMA 8
BH_T, PD_GAP, PD_W, PD_H, PCB_T = 8, 1.5, 22, 44, 1.6
MAIN_W, MAIN_H, HDR_H, AXLE_BORE = 84, 64, 8.5, 8

# ---------------- derived sizes ----------------
CD = MODULE * (GEAR_TEETH + PINION_TEETH) / 2                 # gear centre distance
RA_P = MODULE * PINION_TEETH / 2 + MODULE
BOSS_H = BRG_W + 2
PAN_GEAR_Y0 = BOSS_H + SIDE_GAP
PIN_TOP = PAN_GEAR_Y0 + GEAR_W + 1
PLAT_Y0 = PIN_TOP + 1
BASE_D = 2 * max(CD + RA_P + 12, BRG_OD / 2 + 60)
ARM_IN = HX / 2 + SIDE_GAP
ARM_OUT = ARM_IN + ARM_T
ARM_W = max(60, BRG_OD + 18)
TY = PLAT_Y0 + PLATFORM_T + math.hypot(HY / 2 + LID_T, HZ / 2) + TILT_CLEARANCE   # tilt axis height
TILT_PIN_Y = TY - CD
TILT_GEAR_X0 = ARM_OUT + SIDE_GAP
ZIN_F = HZ / 2 - WALL
LENS_Z0 = ZIN_F - LENS_T
Z_RET = ZIN_F - LENS_T / 2 - FOCAL                            # reticle at the focal plane
BH0 = Z_RET - RET_T
CD_R = RET_MODULE * (RET_TEETH + RMOT_TEETH) / 2
GEAR_Z0 = BH0 + BH_T + 1
MOT_FACE = BH0 + 3
PD_FRONT = BH0 - PD_GAP
PD_Z1 = PD_FRONT - 3.2
MAIN_Z0 = -HZ / 2 + WALL + 3

# ---------------- design checks (stop Send if false) ----------------
inX = HX / 2 - WALL
check(ARM_T >= BRG_W + 3, "ARM_T must be at least the bearing width + 3")
check(CD_R + RET_MODULE * (RMOT_TEETH / 2 + 1) < inX - 0.5, "Reticle motor gear hits the house side wall")
check(CD_R - MOTOR_SQ / 2 > PD_W / 2 + 0.5, "Reticle motor hits the photodiode board")
check(GEAR_Z0 + RGEAR_W + 2 < LENS_Z0, "FOCAL too short: the gears would hit the lens")
check(MOT_FACE - MOTOR_L > MAIN_Z0 + PCB_T + HDR_H + 11, "FOCAL too long: the reticle motor hits the main PCB")


def bearing(name, ax, at, a0, bid, bod, bw, parent):
    """A deep-groove bearing as three rings, along any axis."""
    t = (bod - bid) / 2
    return (part(name, "#c8c8cc")
            .cyl(ax, at, a0, a0 + bw, bod, bod - 0.6 * t)
            .cyl(ax, at, a0, a0 + bw, bid + 0.6 * t, bid)
            .cyl(ax, at, a0 + 0.2 * bw, a0 + 0.8 * bw, bod - 0.6 * t + 0.02, bid + 0.6 * t - 0.02)
            .attach(parent))


# ---------------- base (fixed to the ground) ----------------
base = (part("base", "#5b6b7a")
        .cyl("y", [0, 0], -BASE_T, 0, BASE_D)
        .cyl("y", [0, 0], 0, BOSS_H, BRG_OD + 14)
        .cyl("y", [CD, 0], 0, PAN_GEAR_Y0, PIN_D + 8)        # motor pin collar
        .cyl("y", [CD, 0], 0, PIN_TOP, PIN_D))               # motor pin
base.cut.cyl("y", [0, 0], 2, BOSS_H + 1, BRG_OD)             # bearing seat
base.cut.cyl("y", [0, 0], -BASE_T - 1, 2.5, BRG_ID + 4)
for k in range(4):                                           # mounting holes
    a, r = math.radians(45 + 90 * k), BASE_D / 2 - 13
    base.cut.cyl("y", [r * math.cos(a), r * math.sin(a)], -BASE_T - 1, 1, 6.5)
bearing("bearing_pan", "y", [0, 0], 2, BRG_ID, BRG_OD, BRG_W, base)
(part("pinion_pan", "#a0522d")
    .gear("y", [CD, 0], PAN_GEAR_Y0, PAN_GEAR_Y0 + GEAR_W, teeth=PINION_TEETH, module=MODULE, bore=PIN_D, phase=180 / PINION_TEETH)
    .revolve(base, "panPin", "y", [CD, 0]))

# ---------------- yoke (pans about Y) ----------------
arm = [[PLAT_Y0 + PLATFORM_T - 0.01, ARM_W / 2], [PLAT_Y0 + PLATFORM_T - 0.01, -ARM_W / 2]]   # (y, z) outline
for i in range(25):
    a = -math.pi / 2 + math.pi * i / 24
    arm.append([TY + ARM_W / 2 * math.cos(a), ARM_W / 2 * math.sin(a)])
yoke = (part("yoke", "#4a6fa5")
        .cyl("y", [0, 0], 3, PLAT_Y0 + 0.01, BRG_ID)                     # shaft into the pan bearing
        .box([-ARM_OUT, ARM_OUT], [PLAT_Y0, PLAT_Y0 + PLATFORM_T], [-(ARM_W + 10) / 2, (ARM_W + 10) / 2])
        .poly("x", ARM_IN, ARM_OUT, arm)
        .poly("x", -ARM_OUT, -ARM_IN, arm)
        .cyl("x", [TILT_PIN_Y, 0], ARM_OUT - 0.01, TILT_GEAR_X0, PIN_D + 8)             # tilt motor pin collar
        .cyl("x", [TILT_PIN_Y, 0], ARM_OUT - 0.01, TILT_GEAR_X0 + GEAR_W + 1, PIN_D)    # tilt motor pin
        .revolve(base, "pan", "y", [0, 0], min=-180, max=180, home=25))
yoke.cut.cyl("x", [TY, 0], -ARM_OUT - 1, ARM_OUT + 1, BRG_ID + 4)
yoke.cut.cyl("x", [TY, 0], ARM_OUT - BRG_W, ARM_OUT + 1, BRG_OD)
yoke.cut.cyl("x", [TY, 0], -ARM_OUT - 1, -ARM_OUT + BRG_W, BRG_OD)
(part("gear_pan", "#3a3a3a")
    .gear("y", [0, 0], PAN_GEAR_Y0, PAN_GEAR_Y0 + GEAR_W, teeth=GEAR_TEETH, module=MODULE, bore=BRG_ID)
    .attach(yoke))
bearing("bearing_tilt_R", "x", [TY, 0], ARM_OUT - BRG_W, BRG_ID, BRG_OD, BRG_W, yoke)
bearing("bearing_tilt_L", "x", [TY, 0], -ARM_OUT, BRG_ID, BRG_OD, BRG_W, yoke)
(part("pinion_tilt", "#a0522d")
    .gear("x", [TILT_PIN_Y, 0], TILT_GEAR_X0, TILT_GEAR_X0 + GEAR_W, teeth=PINION_TEETH, module=MODULE, bore=PIN_D, phase=180 / PINION_TEETH)
    .revolve(yoke, "tiltPin", "x", [TILT_PIN_Y, 0]))

# ---------------- house (tilts about X) ----------------
house = (part("house", "#d9a441", ghost=True)
         .box([-HX / 2, HX / 2], [TY - HY / 2, TY + HY / 2], [-HZ / 2, HZ / 2])
         .cyl("x", [TY, 0], HX / 2 - 0.01, TILT_GEAR_X0 + GEAR_W + 1, BRG_ID)    # right axle
         .cyl("x", [TY, 0], -ARM_OUT, -HX / 2 + 0.01, BRG_ID)                    # left axle
         .revolve(yoke, "tilt", "x", [TY, 0], min=-90, max=90, home=15))
house.cut.box([-HX / 2 + WALL, HX / 2 - WALL], [TY - HY / 2 + WALL, TY + HY / 2 + 1], [-HZ / 2 + WALL, HZ / 2 - WALL])
house.cut.cyl("z", [0, TY], HZ / 2 - WALL - 1, HZ / 2 + 1, LENS_D - 3)          # lens aperture
house.cut.cyl("x", [TY, 0], -ARM_OUT - 1, -HX / 2 + WALL + 1, AXLE_BORE)        # hollow left axle for wires
for sx in (-1, 1):
    for sy in (-1, 1):                                                          # main PCB standoffs
        house.cyl("z", [sx * (MAIN_W / 2 - 4), TY + sy * (MAIN_H / 2 - 4)], -HZ / 2 + WALL - 0.01, MAIN_Z0, 6)
part("lid", "#c8963a", ghost=True, hidden=True).box([-HX / 2, HX / 2], [TY + HY / 2, TY + HY / 2 + LID_T], [-HZ / 2, HZ / 2]).attach(house)
(part("gear_tilt", "#3a3a3a")
    .gear("x", [TY, 0], TILT_GEAR_X0, TILT_GEAR_X0 + GEAR_W, teeth=GEAR_TEETH, module=MODULE, bore=BRG_ID)
    .attach(house))

# ---------------- seeker head inside the house ----------------
part("objective_lens", "#9fd3ff", opacity=0.6).cyl("z", [0, TY], LENS_Z0, ZIN_F, LENS_D).attach(house)
bulk = (part("bulkhead", "#7d8a99")
        .box([-HX / 2 + WALL, HX / 2 - WALL], [TY - HY / 2 + WALL, TY + HY / 2 - 0.5], [BH0, BH0 + BH_T])
        .cyl("z", [0, TY + 18], PD_Z1, BH0 + 0.01, 4)
        .cyl("z", [0, TY - 18], PD_Z1, BH0 + 0.01, 4)
        .attach(house))
bulk.cut.cyl("z", [0, TY], BH0 + BH_T - RBRG_W - 0.5, BH0 + BH_T + 1, RBRG_OD)
bulk.cut.cyl("z", [0, TY], BH0 - 1, BH0 + BH_T + 1, RBRG_ID + 2)
bulk.cut.box([CD_R - MOTOR_SQ / 2 - 0.25, CD_R + MOTOR_SQ / 2 + 0.25], [TY - MOTOR_SQ / 2 - 0.25, TY + MOTOR_SQ / 2 + 0.25], [BH0 - 1, MOT_FACE])
bulk.cut.cyl("z", [CD_R, TY], BH0 - 1, BH0 + BH_T + 1, MOTOR_PILOT + 0.5)
for sx in (-1, 1):
    for sy in (-1, 1):
        bulk.cut.cyl("z", [CD_R + sx * MOTOR_HOLES / 2, TY + sy * MOTOR_HOLES / 2], BH0 - 1, BH0 + BH_T + 1, 2.4)
bearing("bearing_61805", "z", [0, TY], BH0 + BH_T - RBRG_W - 0.5, RBRG_ID, RBRG_OD, RBRG_W, house)

carrier = (part("reticle_carrier", "#4a6fa5")
           .cyl("z", [0, TY], BH0, GEAR_Z0 + 0.01, RBRG_ID, RET_D - 2)
           .gear("z", [0, TY], GEAR_Z0, GEAR_Z0 + RGEAR_W, teeth=RET_TEETH, module=RET_MODULE, bore=RET_D - 2)
           .revolve(house, "reticle", "z", [0, TY], min=0, max=360, home=0, spin=True))
carrier.cut.cyl("z", [0, TY], BH0 - 1, BH0 + RET_T, RET_D + 0.2)               # reticle seat
reticle = part("reticle", "#222222").cyl("z", [0, TY], BH0, Z_RET, RET_D).attach(carrier)
for k in range(RET_SPOKES):                                                    # rising-sun open sectors
    a0, a1, ro = math.pi * 2 * k / (2 * RET_SPOKES), math.pi * (2 * k + 1) / (2 * RET_SPOKES), RET_D / 2 - 1.5
    pts = [[2 * math.cos(a0), TY + 2 * math.sin(a0)], [2 * math.cos(a1), TY + 2 * math.sin(a1)]]
    for i in range(5):
        a = a1 - (a1 - a0) * i / 4
        pts.append([ro * math.cos(a), TY + ro * math.sin(a)])
    reticle.cut.poly("z", BH0 - 1, Z_RET + 1, pts)
(part("reticle_motor_gear", "#a0522d")
    .gear("z", [CD_R, TY], GEAR_Z0, GEAR_Z0 + RGEAR_W, teeth=RMOT_TEETH, module=RET_MODULE, bore=MOTOR_SHAFT, phase=180 / RMOT_TEETH)
    .revolve(house, "retMotor", "z", [CD_R, TY]))
q = MOTOR_SQ / 2
(part("nema8_reticle_motor", "#333a40")
    .box([CD_R - q, CD_R + q], [TY - q, TY + q], [MOT_FACE - MOTOR_L, MOT_FACE])
    .cyl("z", [CD_R, TY], MOT_FACE - 0.01, MOT_FACE + 1.5, MOTOR_PILOT)
    .cyl("z", [CD_R, TY], MOT_FACE + 1.49, MOT_FACE + MOTOR_SHAFT_L, MOTOR_SHAFT)
    .attach(house))

# photodiode board: BPW34 (5.4 x 4.3 x 3.2) facing the reticle, TIA op-amp (SOIC-8) behind it
pd = part("pd_pcb", "#2e7d32").box([-PD_W / 2, PD_W / 2], [TY - PD_H / 2, TY + PD_H / 2], [PD_Z1 - PCB_T, PD_Z1]).attach(house)
pd.cut.cyl("z", [0, TY + 18], PD_Z1 - 3, PD_Z1 + 1, 2.2)
pd.cut.cyl("z", [0, TY - 18], PD_Z1 - 3, PD_Z1 + 1, 2.2)
part("BPW34", "#e8e8ec").box([-2.7, 2.7], [TY - 2.15, TY + 2.15], [PD_Z1, PD_FRONT]).attach(house)
part("tia_opamp_soic8", "#111111").box([-1.95, 1.95], [TY - 12.45, TY - 7.55], [PD_Z1 - PCB_T - 1.75, PD_Z1 - PCB_T]).attach(house)

# main PCB with Raspberry Pi Pico 2 (51 x 21 x 1) and TMC2209 StepStick (15.24 x 20.32)
main = part("main_pcb", "#2e7d32").box([-MAIN_W / 2, MAIN_W / 2], [TY - MAIN_H / 2, TY + MAIN_H / 2], [MAIN_Z0, MAIN_Z0 + PCB_T]).attach(house)
for sx in (-1, 1):
    for sy in (-1, 1):
        main.cut.cyl("z", [sx * (MAIN_W / 2 - 4), TY + sy * (MAIN_H / 2 - 4)], MAIN_Z0 - 1, MAIN_Z0 + PCB_T + 1, 3.2)
ZB, YC = MAIN_Z0 + PCB_T + HDR_H, TY + 8
pico = (part("pico2", "#1b5e20")
        .box([-25.5, 25.5], [YC - 9.6, YC - 7.1], [ZB - HDR_H, ZB + 0.01])
        .box([-25.5, 25.5], [YC + 7.1, YC + 9.6], [ZB - HDR_H, ZB + 0.01])
        .box([-25.5, 25.5], [YC - 10.5, YC + 10.5], [ZB, ZB + 1])
        .box([-3.5, 3.5], [YC - 3.5, YC + 3.5], [ZB + 0.99, ZB + 1.9])
        .box([-26.8, -21], [YC - 4, YC + 4], [ZB + 0.99, ZB + 3.9])
        .attach(house))
for sx in (-1, 1):
    for sy in (-1, 1):
        pico.cut.cyl("z", [sx * 23.5, YC + sy * 5.7], ZB - 1, ZB + 2, 2.1)
TX, TYB = 8, TY - 28
(part("tmc2209", "#5e35b1")
    .box([TX + 0.3, TX + 2.8], [TYB, TYB + 20.32], [ZB - HDR_H, ZB + 0.01])
    .box([TX + 12.44, TX + 14.94], [TYB, TYB + 20.32], [ZB - HDR_H, ZB + 0.01])
    .box([TX, TX + 15.24], [TYB, TYB + 20.32], [ZB, ZB + 1.6])
    .box([TX + 3, TX + 12], [TYB + 5, TYB + 14], [ZB + 1.59, ZB + 9])
    .attach(house))
part("power_terminal", "#1565c0").box([-38, -20], [TY - 30, TY - 22], [MAIN_Z0 + PCB_T, MAIN_Z0 + PCB_T + 10]).attach(house)

# ---------------- gear trains (driven joint turns the other way) ----------------
gear_pair("pan", "panPin", GEAR_TEETH, PINION_TEETH)
gear_pair("tilt", "tiltPin", GEAR_TEETH, PINION_TEETH)
gear_pair("reticle", "retMotor", RET_TEETH, RMOT_TEETH)
