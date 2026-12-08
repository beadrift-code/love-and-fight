"""Rebuild inventory equipment and its matching in-world art."""
if __package__:
    from .build_hunter_art import build_held, build_hunter
    from .pixel_art import equipment, finds
else:
    from build_hunter_art import build_held, build_hunter
    from pixel_art import equipment, finds


if __name__ == "__main__":
    build_hunter()
    build_held()
    equipment.build()
    finds.build()
