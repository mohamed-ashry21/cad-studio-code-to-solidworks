# A simple L-bracket with a swinging arm on a hinge pin. Units: mm, Y is up.
project("Bracket")

W, T, H, L, HOLE, PIN, ARM = 40, 6, 60, 80, 6.5, 6, 60

bracket = (part("bracket", "#4a6fa5")
           .box([0, L], [0, T], [-W / 2, W / 2])                           # foot
           .box([0, T], [0, H], [-W / 2, W / 2])                           # upright
           .poly("z", -T / 2, T / 2, [[T, T], [T + 30, T], [T, T + 30]])   # gusset (outline in x, y)
           .cyl("z", [T / 2, H], -W / 2, W / 2 + T + 3, PIN))              # hinge pin along Z
for x in (25, 60):
    bracket.cut.cyl("y", [x, 0], -1, T + 1, HOLE)                          # screw holes

# the arm sits beside the bracket and turns about the pin
arm = (part("arm", "#d9a441")
       .box([T / 2 - ARM, T / 2], [H - 5, H + 5], [W / 2 + 1, W / 2 + 1 + T])
       .cyl("z", [T / 2, H], W / 2 + 1, W / 2 + 1 + T, 16)
       .revolve(bracket, "hinge", "z", [T / 2, H], min=-45, max=120, home=30))
arm.cut.cyl("z", [T / 2, H], W / 2, W / 2 + T + 2, PIN + 0.5)

check(L > 70, "Foot too short for the second screw hole")
