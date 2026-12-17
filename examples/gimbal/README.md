# Example: two-axis gimbal with a reticle seeker head

A pan/tilt gimbal carrying an IR reticle seeker head, written for CAD Studio. Load it from the studio's **Load example** menu, or open `gimbal.js` or `gimbal.py`.

![Gimbal](gimbal_view.png)

| | |
|---|---|
| Size | 201 × 192 × 192 mm, 25 parts, 96 features |
| Joints | 6 joints (pan, tilt, reticle and their driving pinions), 3 gear pairs |
| Pan and tilt drives | Module 2, 20-tooth pinion → 40-tooth gear (2:1) on each axis, 6004 bearings |
| Seeker head | Ø25.4 mm objective lens; 6-spoke rising-sun reticle at the 40 mm focal plane, on a 61805 bearing |
| Reticle drive | NEMA 8 stepper through 60:60 gears (module 0.5) |
| Electronics | BPW34 photodiode and TIA op-amp on a detector board; main board with a Raspberry Pi Pico 2 and a TMC2209 stepper driver |

## Parametric design

All sizes are variables at the top of the file: gear module and teeth, bearing sizes, housing size and wall thickness, lens and focal length, reticle and motor sizes. The derived positions (gear centre distances, tilt-axis height, reticle position) are calculated from them, so changing one value moves everything that depends on it.

The design includes `check()` rules that stop a build when the parameters don't fit, for example when the reticle motor gear would hit the housing wall or the gears would collide with the lens.

## Files

| File | Contents |
|---|---|
| `gimbal.js` | Design in JavaScript |
| `gimbal.py` | The same design in Python |
| `design.txt` | The compiled command list (215 commands) that the SolidWorks macro reads |
| `gimbal_motion.gif`, `gimbal_view.png` | Renders from CAD Studio |

## SolidWorks build

Run through the macro in SolidWorks 2025, this design builds 25 parts and `Gimbal.SLDASM` with all joints mated, in `Documents\Gimbal`.
