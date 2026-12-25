# The ceiling line

Toys waiting for the pad hang from a rail in claws. Nate chose it from films, and placed its parts: the next toy level with the middle of the pad so the arm goes straight out, and the hatch in the corner by the workers.

1. A won toy that has to wait joins the back of `data.stash`. `Conveyor.show` builds it with `Enters`.
2. The hatch opens, a lift brings it up, a claw takes it to the back of the line. Five hang. The TOY LINE sign (`PixelSign`, asked for by Nate), on the workers' side of the hatch so it never covers the cannon, says how many wait: `3 WAITING`, or `+2 WAITING` for those beyond the five.
3. An empty pad takes the first after `Config.Conveyor.Wait`: the arm carries it out and lets go, and it grows to full size as it falls (`ToyPad.deliver`, attributes `Arrive`, `Small`, `Carried`).
4. Standing on a yellow ring under a waiting toy sends it next (`ToyPad.sendNext`).

## Rules

- Positions are `MapLayout.queueLine`, times `Config.Conveyor`, and where everything is at a moment `QueueLine` (pure, `tests/queue_line`). Never put a number in the client.
- The server only sets `Place` on a waiting toy; `BeltQueue` moves toy and claw there on every screen.
- The pad toy's real parts stand full size on the pad from the start and cannot be hit until it lands (`session.risingUntil`). Only the drawing moves.
- Keep clear: the path from the first place to the pad's middle above y 14, and the biggest toy's 27-stud box.
- `BeltQueue.hold(true)` keeps your own just-won toy under the shut hatch. `hold(false)` opens it with the lift; `hold(false, "carried")` has a claw pull it straight up to the rail.
- Anything else that hangs a toy from the rail uses `LineClaw`.
- Streaming sends a model to a screen before its parts, and then `GetPivot` is the world's middle. A hung toy has an invisible `Root` as its PrimaryPart, and the client leaves a toy or a door alone until its PrimaryPart is there.
