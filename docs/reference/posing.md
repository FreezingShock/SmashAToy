# Posing bodies and hits

Lessons for anyone animating a weapon. How attacks work: [attacks](attacks.md).

- R6 adds arm and elbow angles: keep a punch's elbow low at the hit.
- A joint turns the body about the hips, not the root part: solve positions from there, or an R15 body misses by a stud.
- Pose with angles about the body, not the joint: R6 joints are turned on their sides, and `Rig.luau` already converts. Film both bodies.
- Put a hit's burst a stud toward the camera and its number above, or it hides the hit.
