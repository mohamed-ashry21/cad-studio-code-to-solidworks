# Command reference

Designs are written in JavaScript or Python. Units are millimetres and Y is up, the same frame as SolidWorks. Variables, loops and functions all work, so every design is parametric.

## Parts and features

| Command | What it does |
|---|---|
| `project("Name")` | Folder and assembly name in SolidWorks (`Documents\Name`) |
| `part("name", "#hex", {ghost, hidden, opacity})` | Starts a part. Every feature below returns the part, so calls chain |
| `.box([x0,x1], [y0,y1], [z0,z1])` | Block between two corners |
| `.cyl(ax, [c1,c2], from, to, d, inner?)` | Cylinder along `"x"`, `"y"` or `"z"`; a tube when `inner` is given |
| `.poly(ax, from, to, [[c1,c2], …])` | Prism of any closed outline |
| `.gear(ax, [c1,c2], from, to, {teeth, module, bore, phase, pressure, backlash})` | Involute spur gear. Tooth 0 points towards +c1; `phase` turns it in degrees |
| `.cut.box(…)`, `.cut.cyl(…)`, `.cut.poly(…)` | Same shapes, removing material. Features apply in order, like the SolidWorks feature tree |

`[c1,c2]` is the position in the other two axes: x → (y, z), y → (x, z), z → (x, y).

## Assembly and motion

| Command | What it does | In SolidWorks |
|---|---|---|
| `.attach(parent)` | Fixed to the parent; moves with it | Three coincident plane mates |
| `.revolve(parent, "joint", ax, [c1,c2], {min, max, home, spin})` | Turns about an axis through `[c1,c2]`; gets a slider in the viewer | Concentric and coincident mates |
| `gearPair("jointA", "jointB", teethA, teethB)` | Couples two joints: B turns the other way, teethA/teethB times as far | Gear mate |
| `check(condition, "message")` | Shows the message and blocks the build when the condition is false | |

Parts without a parent are fixed in the assembly. Every part is modelled where it sits in the assembly, so no extra positioning is needed.

## Python

The same commands, with keyword arguments for options and `gear_pair` (or `gearPair`):

```python
arm = part("arm", "#d9a441", ghost=True).gear("z", [0, 60], 0, 5, teeth=30, module=1, bore=5)
arm.revolve(base, "hinge", "z", [0, 60], min=-45, max=120, home=0)
arm.cut.cyl("z", [0, 60], -1, 6, 5)
```

Lists, loops, functions and `import math` all work. Python runs in the page through Pyodide and takes a few seconds to load the first time.

## Command list (`design.txt`)

Both languages compile to this plain format, one command per line. It is what the SolidWorks macro reads, and it can also be written by hand. `cut` is 1 to remove material.

| Command | Meaning |
|---|---|
| `PROJECT name` | Folder and assembly name |
| `PART name r g b transparency` … `ENDPART` | A part; colour values 0 to 1 |
| `BOX cut x0 x1 y0 y1 z0 z1` | Block |
| `CYL cut ax c1 c2 from to d inner` | Cylinder or tube |
| `POLY cut ax from to n u1 v1 … un vn` | Prism of an outline |
| `GEAR ax c1 c2 from to teeth module bore phase pressure backlash` | Spur gear |
| `JOINT name ax c1 c2` | Joint axis, in both the child and the parent part |
| `ASM name` … `ENDASM` | Assembly block |
| `REVOLUTE child parent joint ax` | Revolute joint |
| `LOCK child parent` | Fixed joint |
| `GEARMATE partA jointA partB jointB teethA teethB` | Gear coupling |

`COMP` and `FIX` lines inside the assembly block are written automatically.
