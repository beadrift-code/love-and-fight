"""Rebuild the production art shared by the estate, mines and inventory."""
if __package__:
    from .build_hunter_art import build_held, build_hunter
    from .pixel_art import companions, merchants, bestiary, interiors, estate, equipment, finds, mineworks, interface, feedback, combat_motion, enemy_signals, strike_art
else:
    from build_hunter_art import build_held, build_hunter
    from pixel_art import companions, merchants, bestiary, interiors, estate, equipment, finds, mineworks, interface, feedback, combat_motion, enemy_signals, strike_art


def build():
    build_hunter()
    build_held()
    for group in (companions, merchants, bestiary, interiors, estate, equipment, finds, mineworks, interface, feedback, combat_motion, enemy_signals, strike_art):
        group.build()


if __name__ == "__main__":
    build()
