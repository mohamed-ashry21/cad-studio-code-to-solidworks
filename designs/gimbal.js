// Two-axis gimbal with a reticle seeker head.
// Units: mm. Y is up (same as SolidWorks). Edit any number: the model follows.
project("Gimbal")

// ---------------- parameters ----------------
const MODULE = 2, GEAR_TEETH = 40, PINION_TEETH = 20, GEAR_W = 15   // gimbal gears
const BRG = { id: 20, od: 42, w: 12 }                              // 6004 bearings
const PIN_D = 8, SIDE_GAP = 2, ARM_T = 16, PLATFORM_T = 10, BASE_T = 10
const HOUSE = { x: 100, y: 80, z: 120 }, WALL = 3, LID_T = 3, TILT_CLEARANCE = 8
const LENS = { d: 25.4, t: 4 }, FOCAL = 40                         // objective lens
const RET = { d: 24, t: 0.6, spokes: 6 }                           // rising-sun reticle
const RBRG = { id: 25, od: 37, w: 7 }                              // 61805 reticle bearing
const RET_MODULE = 0.5, RET_TEETH = 60, RMOT_TEETH = 60, RGEAR_W = 5
const MOTOR = { sq: 20, l: 30, pilot: 15, shaft: 4, shaftL: 15, holes: 16 }  // NEMA 8
const BH_T = 8, PD_GAP = 1.5, PD_PCB = { w: 22, h: 44 }, PCB_T = 1.6
const MAIN_PCB = { w: 84, h: 64 }, HDR_H = 8.5, AXLE_BORE = 8

// ---------------- derived sizes ----------------
const CD = MODULE * (GEAR_TEETH + PINION_TEETH) / 2                // gear centre distance
const RA_P = MODULE * PINION_TEETH / 2 + MODULE
const BOSS_H = BRG.w + 2, PAN_GEAR_Y0 = BOSS_H + SIDE_GAP
const PIN_TOP = PAN_GEAR_Y0 + GEAR_W + 1, PLAT_Y0 = PIN_TOP + 1
const BASE_D = 2 * Math.max(CD + RA_P + 12, BRG.od / 2 + 60)
const ARM_IN = HOUSE.x / 2 + SIDE_GAP, ARM_OUT = ARM_IN + ARM_T, ARM_W = Math.max(60, BRG.od + 18)
const TY = PLAT_Y0 + PLATFORM_T + Math.hypot(HOUSE.y / 2 + LID_T, HOUSE.z / 2) + TILT_CLEARANCE   // tilt axis height
const TILT_PIN_Y = TY - CD, TILT_GEAR_X0 = ARM_OUT + SIDE_GAP
const ZIN_F = HOUSE.z / 2 - WALL, LENS_Z0 = ZIN_F - LENS.t
const Z_RET = ZIN_F - LENS.t / 2 - FOCAL                           // reticle at the focal plane
const BH0 = Z_RET - RET.t, CD_R = RET_MODULE * (RET_TEETH + RMOT_TEETH) / 2
const GEAR_Z0 = BH0 + BH_T + 1, MOT_FACE = BH0 + 3
const PD_FRONT = BH0 - PD_GAP, PD_Z1 = PD_FRONT - 3.2, MAIN_Z0 = -HOUSE.z / 2 + WALL + 3

// ---------------- design checks (stop Send if false) ----------------
const inX = HOUSE.x / 2 - WALL
check(ARM_T >= BRG.w + 3, "ARM_T must be at least the bearing width + 3")
check(CD_R + RET_MODULE * (RMOT_TEETH / 2 + 1) < inX - 0.5, "Reticle motor gear hits the house side wall")
check(CD_R - MOTOR.sq / 2 > PD_PCB.w / 2 + 0.5, "Reticle motor hits the photodiode board")
check(GEAR_Z0 + RGEAR_W + 2 < LENS_Z0, "FOCAL too short: the gears would hit the lens")
check(MOT_FACE - MOTOR.l > MAIN_Z0 + PCB_T + HDR_H + 11, "FOCAL too long: the reticle motor hits the main PCB")

// a deep-groove bearing as three rings (any axis)
function bearing(name, ax, at, a0, b, parent) {
  const t = (b.od - b.id) / 2
  return part(name, "#c8c8cc")
    .cyl(ax, at, a0, a0 + b.w, b.od, b.od - 0.6 * t)
    .cyl(ax, at, a0, a0 + b.w, b.id + 0.6 * t, b.id)
    .cyl(ax, at, a0 + 0.2 * b.w, a0 + 0.8 * b.w, b.od - 0.6 * t + 0.02, b.id + 0.6 * t - 0.02)
    .attach(parent)
}

// ---------------- base (fixed to the ground) ----------------
const base = part("base", "#5b6b7a")
  .cyl("y", [0, 0], -BASE_T, 0, BASE_D)
  .cyl("y", [0, 0], 0, BOSS_H, BRG.od + 14)
  .cyl("y", [CD, 0], 0, PAN_GEAR_Y0, PIN_D + 8)                     // motor pin collar
  .cyl("y", [CD, 0], 0, PIN_TOP, PIN_D)                             // motor pin
base.cut.cyl("y", [0, 0], 2, BOSS_H + 1, BRG.od)                    // bearing seat
base.cut.cyl("y", [0, 0], -BASE_T - 1, 2.5, BRG.id + 4)
for (let k = 0; k < 4; k++) {                                       // mounting holes
  const a = (45 + 90 * k) * Math.PI / 180, r = BASE_D / 2 - 13
  base.cut.cyl("y", [r * Math.cos(a), r * Math.sin(a)], -BASE_T - 1, 1, 6.5)
}
bearing("bearing_pan", "y", [0, 0], 2, BRG, base)
const panPinion = part("pinion_pan", "#a0522d")
  .gear("y", [CD, 0], PAN_GEAR_Y0, PAN_GEAR_Y0 + GEAR_W, { teeth: PINION_TEETH, module: MODULE, bore: PIN_D, phase: 180 / PINION_TEETH })
  .revolve(base, "panPin", "y", [CD, 0])

// ---------------- yoke (pans about Y) ----------------
const armOutline = []                                               // rectangle with a round top, in (y, z)
armOutline.push([PLAT_Y0 + PLATFORM_T - 0.01, ARM_W / 2], [PLAT_Y0 + PLATFORM_T - 0.01, -ARM_W / 2])
for (let i = 0; i <= 24; i++) { const a = -Math.PI / 2 + Math.PI * i / 24; armOutline.push([TY + ARM_W / 2 * Math.cos(a), ARM_W / 2 * Math.sin(a)]) }
const yoke = part("yoke", "#4a6fa5")
  .cyl("y", [0, 0], 3, PLAT_Y0 + 0.01, BRG.id)                      // shaft into the pan bearing
  .box([-ARM_OUT, ARM_OUT], [PLAT_Y0, PLAT_Y0 + PLATFORM_T], [-(ARM_W + 10) / 2, (ARM_W + 10) / 2])
  .poly("x", ARM_IN, ARM_OUT, armOutline)
  .poly("x", -ARM_OUT, -ARM_IN, armOutline)
  .cyl("x", [TILT_PIN_Y, 0], ARM_OUT - 0.01, TILT_GEAR_X0, PIN_D + 8)            // tilt motor pin collar
  .cyl("x", [TILT_PIN_Y, 0], ARM_OUT - 0.01, TILT_GEAR_X0 + GEAR_W + 1, PIN_D)   // tilt motor pin
  .revolve(base, "pan", "y", [0, 0], { min: -180, max: 180, home: 25 })
yoke.cut.cyl("x", [TY, 0], -ARM_OUT - 1, ARM_OUT + 1, BRG.id + 4)
yoke.cut.cyl("x", [TY, 0], ARM_OUT - BRG.w, ARM_OUT + 1, BRG.od)
yoke.cut.cyl("x", [TY, 0], -ARM_OUT - 1, -ARM_OUT + BRG.w, BRG.od)
part("gear_pan", "#3a3a3a")
  .gear("y", [0, 0], PAN_GEAR_Y0, PAN_GEAR_Y0 + GEAR_W, { teeth: GEAR_TEETH, module: MODULE, bore: BRG.id })
  .attach(yoke)
bearing("bearing_tilt_R", "x", [TY, 0], ARM_OUT - BRG.w, BRG, yoke)
bearing("bearing_tilt_L", "x", [TY, 0], -ARM_OUT, BRG, yoke)
const tiltPinion = part("pinion_tilt", "#a0522d")
  .gear("x", [TILT_PIN_Y, 0], TILT_GEAR_X0, TILT_GEAR_X0 + GEAR_W, { teeth: PINION_TEETH, module: MODULE, bore: PIN_D, phase: 180 / PINION_TEETH })
  .revolve(yoke, "tiltPin", "x", [TILT_PIN_Y, 0])

// ---------------- house (tilts about X) ----------------
const H = HOUSE
const house = part("house", "#d9a441", { ghost: true })
  .box([-H.x / 2, H.x / 2], [TY - H.y / 2, TY + H.y / 2], [-H.z / 2, H.z / 2])
  .cyl("x", [TY, 0], H.x / 2 - 0.01, TILT_GEAR_X0 + GEAR_W + 1, BRG.id)     // right axle
  .cyl("x", [TY, 0], -ARM_OUT, -H.x / 2 + 0.01, BRG.id)                     // left axle
  .revolve(yoke, "tilt", "x", [TY, 0], { min: -90, max: 90, home: 15 })
house.cut.box([-H.x / 2 + WALL, H.x / 2 - WALL], [TY - H.y / 2 + WALL, TY + H.y / 2 + 1], [-H.z / 2 + WALL, H.z / 2 - WALL])
house.cut.cyl("z", [0, TY], H.z / 2 - WALL - 1, H.z / 2 + 1, LENS.d - 3)    // lens aperture
house.cut.cyl("x", [TY, 0], -ARM_OUT - 1, -H.x / 2 + WALL + 1, AXLE_BORE)  // hollow left axle for wires
for (const sx of [-1, 1]) for (const sy of [-1, 1])                         // main PCB standoffs
  house.cyl("z", [sx * (MAIN_PCB.w / 2 - 4), TY + sy * (MAIN_PCB.h / 2 - 4)], -H.z / 2 + WALL - 0.01, MAIN_Z0, 6)
part("lid", "#c8963a", { ghost: true, hidden: true })
  .box([-H.x / 2, H.x / 2], [TY + H.y / 2, TY + H.y / 2 + LID_T], [-H.z / 2, H.z / 2]).attach(house)
part("gear_tilt", "#3a3a3a")
  .gear("x", [TY, 0], TILT_GEAR_X0, TILT_GEAR_X0 + GEAR_W, { teeth: GEAR_TEETH, module: MODULE, bore: BRG.id })
  .attach(house)

// ---------------- seeker head inside the house ----------------
part("objective_lens", "#9fd3ff", { opacity: 0.6 }).cyl("z", [0, TY], LENS_Z0, ZIN_F, LENS.d).attach(house)
const bulk = part("bulkhead", "#7d8a99")
  .box([-H.x / 2 + WALL, H.x / 2 - WALL], [TY - H.y / 2 + WALL, TY + H.y / 2 - 0.5], [BH0, BH0 + BH_T])
  .cyl("z", [0, TY + 18], PD_Z1, BH0 + 0.01, 4).cyl("z", [0, TY - 18], PD_Z1, BH0 + 0.01, 4)
  .attach(house)
bulk.cut.cyl("z", [0, TY], BH0 + BH_T - RBRG.w - 0.5, BH0 + BH_T + 1, RBRG.od)
bulk.cut.cyl("z", [0, TY], BH0 - 1, BH0 + BH_T + 1, RBRG.id + 2)
bulk.cut.box([CD_R - MOTOR.sq / 2 - 0.25, CD_R + MOTOR.sq / 2 + 0.25], [TY - MOTOR.sq / 2 - 0.25, TY + MOTOR.sq / 2 + 0.25], [BH0 - 1, MOT_FACE])
bulk.cut.cyl("z", [CD_R, TY], BH0 - 1, BH0 + BH_T + 1, MOTOR.pilot + 0.5)
for (const sx of [-1, 1]) for (const sy of [-1, 1])
  bulk.cut.cyl("z", [CD_R + sx * MOTOR.holes / 2, TY + sy * MOTOR.holes / 2], BH0 - 1, BH0 + BH_T + 1, 2.4)
bearing("bearing_61805", "z", [0, TY], BH0 + BH_T - RBRG.w - 0.5, RBRG, house)

const carrier = part("reticle_carrier", "#4a6fa5")
  .cyl("z", [0, TY], BH0, GEAR_Z0 + 0.01, RBRG.id, RET.d - 2)
  .gear("z", [0, TY], GEAR_Z0, GEAR_Z0 + RGEAR_W, { teeth: RET_TEETH, module: RET_MODULE, bore: RET.d - 2 })
  .revolve(house, "reticle", "z", [0, TY], { min: 0, max: 360, home: 0, spin: true })
carrier.cut.cyl("z", [0, TY], BH0 - 1, BH0 + RET.t, RET.d + 0.2)            // reticle seat
const reticle = part("reticle", "#222222").cyl("z", [0, TY], BH0, Z_RET, RET.d).attach(carrier)
for (let k = 0; k < RET.spokes; k++) {                                       // rising-sun open sectors
  const a0 = Math.PI * 2 * k / (2 * RET.spokes), a1 = Math.PI * (2 * k + 1) / (2 * RET.spokes), ro = RET.d / 2 - 1.5
  const pts = [[2 * Math.cos(a0), TY + 2 * Math.sin(a0)], [2 * Math.cos(a1), TY + 2 * Math.sin(a1)]]
  for (let i = 0; i <= 4; i++) { const a = a1 - (a1 - a0) * i / 4; pts.push([ro * Math.cos(a), TY + ro * Math.sin(a)]) }
  reticle.cut.poly("z", BH0 - 1, Z_RET + 1, pts)
}
part("reticle_motor_gear", "#a0522d")
  .gear("z", [CD_R, TY], GEAR_Z0, GEAR_Z0 + RGEAR_W, { teeth: RMOT_TEETH, module: RET_MODULE, bore: MOTOR.shaft, phase: 180 / RMOT_TEETH })
  .revolve(house, "retMotor", "z", [CD_R, TY])
const q = MOTOR.sq / 2
part("nema8_reticle_motor", "#333a40")
  .box([CD_R - q, CD_R + q], [TY - q, TY + q], [MOT_FACE - MOTOR.l, MOT_FACE])
  .cyl("z", [CD_R, TY], MOT_FACE - 0.01, MOT_FACE + 1.5, MOTOR.pilot)
  .cyl("z", [CD_R, TY], MOT_FACE + 1.49, MOT_FACE + MOTOR.shaftL, MOTOR.shaft)
  .attach(house)

// photodiode board: BPW34 (5.4 x 4.3 x 3.2) facing the reticle, TIA op-amp (SOIC-8) behind it
const pd = part("pd_pcb", "#2e7d32").box([-PD_PCB.w / 2, PD_PCB.w / 2], [TY - PD_PCB.h / 2, TY + PD_PCB.h / 2], [PD_Z1 - PCB_T, PD_Z1]).attach(house)
pd.cut.cyl("z", [0, TY + 18], PD_Z1 - 3, PD_Z1 + 1, 2.2); pd.cut.cyl("z", [0, TY - 18], PD_Z1 - 3, PD_Z1 + 1, 2.2)
part("BPW34", "#e8e8ec").box([-2.7, 2.7], [TY - 2.15, TY + 2.15], [PD_Z1, PD_FRONT]).attach(house)
part("tia_opamp_soic8", "#111111").box([-1.95, 1.95], [TY - 12.45, TY - 7.55], [PD_Z1 - PCB_T - 1.75, PD_Z1 - PCB_T]).attach(house)

// main PCB with Raspberry Pi Pico 2 (51 x 21 x 1) and TMC2209 StepStick (15.24 x 20.32)
const main = part("main_pcb", "#2e7d32").box([-MAIN_PCB.w / 2, MAIN_PCB.w / 2], [TY - MAIN_PCB.h / 2, TY + MAIN_PCB.h / 2], [MAIN_Z0, MAIN_Z0 + PCB_T]).attach(house)
for (const sx of [-1, 1]) for (const sy of [-1, 1])
  main.cut.cyl("z", [sx * (MAIN_PCB.w / 2 - 4), TY + sy * (MAIN_PCB.h / 2 - 4)], MAIN_Z0 - 1, MAIN_Z0 + PCB_T + 1, 3.2)
const ZB = MAIN_Z0 + PCB_T + HDR_H, YC = TY + 8
const pico = part("pico2", "#1b5e20")
  .box([-25.5, 25.5], [YC - 9.6, YC - 7.1], [ZB - HDR_H, ZB + 0.01]).box([-25.5, 25.5], [YC + 7.1, YC + 9.6], [ZB - HDR_H, ZB + 0.01])
  .box([-25.5, 25.5], [YC - 10.5, YC + 10.5], [ZB, ZB + 1]).box([-3.5, 3.5], [YC - 3.5, YC + 3.5], [ZB + 0.99, ZB + 1.9])
  .box([-26.8, -21], [YC - 4, YC + 4], [ZB + 0.99, ZB + 3.9]).attach(house)
for (const sx of [-1, 1]) for (const sy of [-1, 1]) pico.cut.cyl("z", [sx * 23.5, YC + sy * 5.7], ZB - 1, ZB + 2, 2.1)
const TX = 8, TYB = TY - 28
part("tmc2209", "#5e35b1")
  .box([TX + 0.3, TX + 2.8], [TYB, TYB + 20.32], [ZB - HDR_H, ZB + 0.01]).box([TX + 12.44, TX + 14.94], [TYB, TYB + 20.32], [ZB - HDR_H, ZB + 0.01])
  .box([TX, TX + 15.24], [TYB, TYB + 20.32], [ZB, ZB + 1.6]).box([TX + 3, TX + 12], [TYB + 5, TYB + 14], [ZB + 1.59, ZB + 9])
  .attach(house)
part("power_terminal", "#1565c0").box([-38, -20], [TY - 30, TY - 22], [MAIN_Z0 + PCB_T, MAIN_Z0 + PCB_T + 10]).attach(house)

// ---------------- gear trains (driven joint turns the other way) ----------------
gearPair("pan", "panPin", GEAR_TEETH, PINION_TEETH)
gearPair("tilt", "tiltPin", GEAR_TEETH, PINION_TEETH)
gearPair("reticle", "retMotor", RET_TEETH, RMOT_TEETH)
