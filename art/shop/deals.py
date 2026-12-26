"""One picture for every pass, product and deal in src/shared/Store.luau, by the same id.

SQUARE pictures show one hero model. WIDE ones (bundles, first-time deals, hot deals) are little
scenes: a list of (model, x, y, size, turn), back to front, where the picture is 1 high, y runs
down and x = 0 is the middle. A model can be one from models.py or any icon.
A name that starts with _ only keeps its place on a sheet.
"""
# id: (hue, model)
SQUARE = {
    'double_coins': ('orange', 'double_coins'), 'vip': ('violet', 'vip'), 'titan_arms': ('blue', 'titan_arms'),
    'quick_fuse': ('pink', 'quick_fuse'), 'mega_magnet': ('violet', 'mega_magnet'),
    '_unlimited_bag': ('blue', 'unlimited_bag'), 'auto_smash': ('pink', 'auto_smash'), 'pocket_counter': ('blue', 'pocket_counter'),
    'twin_claw': ('orange', 'twin_claw'), 'lucky_star': ('violet', 'lucky_star'), 'crew_boss': ('teal', 'crew_boss'),
    'penthouse': ('blue', 'penthouse'), 'jukebox': ('teal', 'jukebox'), 'golden_tools': ('red', 'golden_tools'),
    'pet_pal': ('lime', 'pet_pal'), 'toy_lab': ('purple', 'toy_lab'),
    'coins_1': ('teal', 'coins_1'), 'coins_2': ('violet', 'coins_2'), 'coins_3': ('blue', 'coins_3'),
    'coins_4': ('purple', 'coins_4'), 'coins_5': ('red', 'coins_5'), 'coins_6': ('pink', 'coins_6'),
    'boost_double': ('yellow', 'boost_double'), 'boost_power': ('orange', 'boost_power'), '_boost_quick': ('pink', 'boost_quick'),
    '_boost_luck': ('violet', 'boost_luck'), 'boost_party': ('blue', 'boost_party'),
}
WIDE = {
    # bundles
    '_arcade_starter': ('teal', [('coins', -.52, .72, .5, 0), ('arcade_cabinet', -.12, .48, .95, 0), ('bat', .4, .44, .74, 8), ('boost_double', .12, .74, .44, 8), ('coin', .56, .8, .28, -12)]),
    'boom_box': ('violet', [('rocket', -.5, .32, .6, -24), ('dynamite', .5, .34, .56, 16), ('boombox', 0, .56, .92, 0), ('coins', .54, .82, .32, 0), ('coin', -.54, .82, .26, 12)]),
    '_gadget_crate': ('pink', [('zapper', -.5, .38, .56, -14), ('gadget_crate', .04, .5, .94, 0), ('boost_quick', .5, .74, .44, 6), ('saw', -.48, .78, .36, 10)]),
    '_boost_buffet': ('blue', [('boost_double', -.44, .5, .78, -10), ('boost_quick', .44, .54, .72, 8), ('boost_power', 0, .5, .92, 0)]),
    'big_bang': ('blue', [('blast', 0, .46, 1.02, 0), ('coins', -.52, .76, .46, 0), ('coin', .56, .82, .28, 14), ('nuke_big', .04, .58, .74, 0), ('boost_power', .48, .5, .5, 12)]),
    'arcade_mogul': ('purple', [('coins_4', -.46, .62, .64, 0), ('zapper', .32, .26, .46, 10), ('golden_claw_machine', -.02, .47, .96, 0), ('nuke', .5, .4, .46, 12), ('rocket', .34, .74, .46, 20), ('coin', .6, .84, .24, -10)]),
    # one per player
    # its place on the uploaded sheet; the kit holds something else now, so its picture is in LATER_WIDE
    '_first_smash': ('cyan', [('nunchucks', -.46, .42, .66, -14), ('gift_box', .06, .5, .94, 0), ('coins', -.42, .8, .38, 0), ('boost_double', .48, .62, .56, 10)]),
    'first_warmup': ('pink', [('boost_double', -.48, .46, .6, -12), ('boost_double', .5, .44, .6, 12), ('toaster', 0, .54, .92, 0)]),
    'first_boom': ('yellow', [('cannon', -.18, .54, .92, 0), ('dynamite', .4, .3, .54, 22), ('coins', .44, .78, .42, 0)]),
    # hot deals
    'hot_double': ('red', [('boost_double', -.5, .5, .62, -14), ('boost_double', .5, .5, .62, 14), ('boost_double', .3, .4, .56, 6), ('boost_double', -.3, .4, .56, -6), ('coin_popcorn', 0, .56, .84, 0)]),
    'hot_power': ('orange', [('boost_power', -.46, .44, .62, -10), ('boost_power', .46, .46, .62, 10), ('alarm_clock', 0, .52, .9, 0)]),
    '_hot_quick': ('violet', [('boost_quick', -.5, .3, .5, -8), ('boost_quick', .46, .3, .5, -4), ('boost_quick', -.36, .7, .56, -4), ('boost_quick', .2, .6, .8, -6)]),
    'hot_combo': ('yellow', [('boost_double', -.44, .46, .72, -8), ('burger', .08, .58, .8, 0), ('boost_power', .5, .5, .62, 10)]),
    'hot_party': ('purple', [('speaker', -.5, .54, .86, 0), ('speaker', .5, .54, .86, 0), ('boost_party', 0, .44, .8, 0), ('music', -.26, .8, .26, -12), ('music', .3, .82, .24, 12)]),
    'hot_bucket': ('blue', [('coin_bag', -.5, .66, .46, -8), ('coins_3', 0, .5, .94, 0), ('coins', .5, .74, .44, 0), ('coin', .5, .24, .24, 16), ('coin', -.48, .24, .22, -14)]),
    'hot_vault': ('teal', [('coins', -.54, .72, .46, 0), ('coins_5', 0, .49, .96, 0), ('gem', .52, .72, .36, 10), ('coin', .56, .28, .26, 14), ('coin', -.52, .28, .24, -14)]),
    'hot_boom_box': ('red', [('fire', -.42, .44, .82, 0), ('fire', .42, .44, .82, 0), ('fire', 0, .34, .84, 0), ('boombox', 0, .6, .86, 0), ('dynamite', -.52, .74, .4, -10), ('rocket', .52, .7, .44, 16)]),
    # the member price banner
    '_member': ('violet', [('coins_1', -.48, .56, .56, -8), ('boost_quick', .5, .56, .56, 8), ('plus_badge', 0, .5, .9, 0)]),
}
# Added after the first six sheets were uploaded. They get sheets of their own, so the uploaded ones stay right.
LATER_SQUARE = {
    'coins_0': ('teal', 'coins_0'), 'mini_nuke': ('orange', 'nuke_big'), 'frenzy_now': ('violet', [('fire', -.2, .36, .66, -8), ('fire', .2, .34, .66, 8), ('fire', 0, .3, .7, 0), ('frenzy_now', 0, .55, .84, 0)]),
    'confetti_pop': ('pink', [('confetti_smash', 0, .52, .74, 0)]), 'loose_change': ('teal', [('coin', -.2, .62, .5, -14), ('coin', .2, .6, .5, 12), ('coin', 0, .38, .54, 0)]),
    'fizz_sip': ('yellow', [('boost_double', 0, .52, .74, -14)]), 'pepper_bite': ('orange', [('boost_power', 0, .52, .74, 10)]),
    'smash_snack': ('blue', [('boost_double', -.2, .46, .74, -12), ('boost_power', .2, .56, .74, 8)]),
    'boom_combo': ('red', [('frenzy_now', .18, .4, .7, 12), ('nuke_big', -.16, .58, .72, -8)]),
    'frenzy_three': ('violet', [('frenzy_now', -.22, .36, .56, -10), ('frenzy_now', .24, .38, .56, 10), ('frenzy_now', 0, .62, .66, 0)]),
    'nuke_three': ('orange', [('nuke_big', -.24, .4, .58, -12), ('nuke_big', .24, .4, .58, 12), ('nuke_big', 0, .6, .68, 0)]),
    'confetti_smash': ('blue', 'confetti_smash'), 'rainbow_claw': ('purple', 'rainbow_claw'),
    'boost_luck': ('violet', 'lucky_potion'),
}
LATER_WIDE = {
    'first_smash': ('cyan', [('gift_box', .1, .5, .94, 0), ('drill', -.4, .4, .78, 58), ('coins', -.5, .82, .34, 0), ('boost_double', .54, .62, .54, 10)]),
    'boost_buffet': ('blue', [('boost_double', -.44, .5, .78, -10), ('lucky_potion', .44, .52, .8, 10), ('boost_power', 0, .5, .92, 0)]),
    'gadget_crate': ('pink', [('zapper', -.5, .38, .56, -14), ('gadget_crate', .04, .5, .94, 0), ('frenzy_now', .5, .3, .44, 10), ('boost_power', .52, .74, .44, 6), ('saw', -.48, .78, .36, 10)]),
    'hot_luck': ('violet', [('lucky_potion', -.34, .46, .8, -12), ('lucky_potion', .3, .54, .92, 8)]),
    'member': ('violet', [('coins_1', -.48, .56, .56, -8), ('boost_double', .5, .56, .56, 8), ('plus_badge', 0, .5, .9, 0)]),
    'arcade_starter': ('teal', [('coins', -.52, .72, .5, 0), ('blaster', -.5, .32, .5, -14), ('arcade_cabinet', -.1, .48, .95, 0), ('bat', .4, .44, .74, 8), ('boost_double', .16, .74, .44, 8), ('coin', .56, .8, .28, -12)]),
}
# since the backpacks of 2026-12-24, on sheet 10
# two arms of blocks run into the hole, smaller the closer they get; all inside the circle Roblox cuts a pass picture to
BAG_SQUARE = {'unlimited_bag': ('blue', [
    ('cube_lime', -0.399, 0.430, 0.36, -14), ('cube_red', -0.340, 0.262, 0.29, 18), ('cube_yellow', -0.225, 0.140, 0.225, -22), ('cube_cyan', -0.104, 0.083, 0.16, 12),
    ('cube_pink', 0.404, 0.429, 0.34, 20), ('cube_orange', 0.348, 0.265, 0.275, -12), ('cube_white', 0.238, 0.148, 0.215, 22), ('cube_blue', 0.111, 0.085, 0.155, -16),
    ('black_hole_bag', 0, .56, .88, 0)])}
# Sheets after those: append here.
LATEST_SQUARE = {'roll_anywhere': ('violet', 'roll_anywhere')}
# since Sell Instantly, on sheet 12: parts fly in, coins fly out, footprints walk up
LAST_SQUARE = {'sell_instantly': ('violet', [
    # mirrored about the middle so it sits centred in Roblox's circle: each cube answers a coin of the same visible size
    ('cube_cyan', -.347, .437, .36, -14), ('cube_orange', -.291, .217, .30, -20), ('cube_pink', -.33, .650, .31, 16),
    ('sell_stand', 0, .427, .77, 0), ('footprint', -.05, .806, .15, -8), ('footprint', .05, .852, .15, 10),
    ('coin', .347, .437, .19, 12), ('coin', .291, .217, .16, -14), ('coin', .33, .650, .17, -8)])}
HOT = 'hot_'  # these get embers in the background instead of confetti
