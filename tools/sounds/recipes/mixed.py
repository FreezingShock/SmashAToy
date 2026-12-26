"""Scenes where several areas play at once. No recipes: only how everything sounds together."""
from recipes import approved, machines, menus, smash, world

RECIPES = {}


def after(t, events): return [(t + at, *rest) for at, *rest in events]


def steps(start, stop):
    """Walking and running about, over everything else."""
    return [(start + i * 0.31, "step", 1, 1) for i in range(int((stop - start) / 0.31))]


def everything():
    """The worst real moment: a frenzy, a neighbor's claw game, coins landing, a purchase and the news."""
    return (smash.frenzy() + after(1, machines.claw()) + after(2, menus.sale()) + after(5, [(0, "news_win", 1, 1), (0.6, "news_coins", 1, 1)])
            + steps(0, 9))


def evening():
    """A normal half minute: a fight, the sale, an upgrade built, a turn at the claw."""
    return approved.fight() + after(9.6, menus.build()) + after(14, machines.claw()) + steps(3, 14)


SCENES = {"normal_play": evening, "everything_at_once": everything}
