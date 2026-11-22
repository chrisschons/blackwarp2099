"""Writes rooms/sandbox/enemy_room.tscn: a room with one of each enemy, for T3. Run from the project root.
Only while the scene isn't open with unsaved changes in Godot."""
SOLIDS = [
    [(0, 1450), (3200, 1450), (3200, 1600), (0, 1600)],          # floor
    [(0, 0), (3200, 0), (3200, 80), (0, 80)],                    # ceiling
    [(0, 0), (80, 0), (80, 1600), (0, 1600)],                    # left wall
    [(3120, 0), (3200, 0), (3200, 1600), (3120, 1600)],          # right wall
    [(700, 1450), (820, 1250), (1000, 1250), (1120, 1450)],      # mound (crawler)
    [(1500, 900), (1900, 880), (1950, 1000), (1550, 1030)],      # floating rock
    [(2300, 1450), (2350, 1150), (2650, 1150), (2700, 1450)],    # plateau (hopper)
]
ENEMIES = [  # name, def, (x, y)
    ("Turret", "turret", (1700, 840)), ("Chaser", "chaser", (600, 1000)), ("Darter", "darter", (1300, 700)),
    ("Orbiter", "orbiter", (2000, 600)), ("HeavyDummy", "bigdummy", (400, 1380)),
    ("Hopper", "hopper", (2500, 1100)), ("Crawler", "crawler", (900, 1230)), ("Midboss", "midboss", (2700, 450)),
]
EXT = [("Script", "res://rooms/room.gd", "room"), ("Script", "res://game/player.gd", "player"),
       ("Script", "res://game/camera.gd", "camera"), ("Texture2D", "res://img/player.png", "tex"),
       ("Script", "res://game/combat.gd", "combat"), ("Script", "res://game/bullets.gd", "bullets"),
       ("Script", "res://game/fx.gd", "fx"), ("Script", "res://game/enemy.gd", "enemy"),
       ("Script", "res://game/primary_slot.gd", "slot"), ("Script", "res://game/special_slot.gd", "special_slot"),
       ("Script", "res://game/heavy_slot.gd", "heavy_slot"), ("Script", "res://ui/debug_hud.gd", "hud"),
       ("Resource", "res://content/weapons/crystals.tres", "crystals"),
       ("Resource", "res://content/weapons/bomb.tres", "bomb"), ("Resource", "res://content/heavies/punch.tres", "punch")]


def pts(p):
    return "PackedVector2Array(" + ", ".join(f"{x}, {y}" for x, y in p) + ")"


def node(name, type_, parent=None, extra="", **props):
    head = f'[node name="{name}" type="{type_}"' + (f' parent="{parent}"' if parent else "") + extra + "]"
    return "\n".join([head] + [f"{k} = {v}" for k, v in props.items()]) + "\n"


defs = sorted({d for _, d, _ in ENEMIES})
out = ["[gd_scene format=3]\n"]
out += [f'[ext_resource type="{t}" path="{p}" id="{i}"]' for t, p, i in EXT]
out += [f'[ext_resource type="Resource" path="res://content/enemies/{d}.tres" id="def_{d}"]' for d in defs]
out += ["", '[sub_resource type="CircleShape2D" id="player_shape"]', "radius = 6.0", ""]
out.append(node("EnemyRoom", "Node2D", script='ExtResource("room")', size="Vector2(3200, 1600)"))
out.append(node("Combat", "Node", ".", ' node_paths=PackedStringArray("player", "bullets", "fx")',
                script='ExtResource("combat")', player='NodePath("../Player")', bullets='NodePath("../Bullets")',
                fx='NodePath("../Fx")'))
out.append(node("Backdrop", "ColorRect", ".", z_index="-10", offset_right="3200.0", offset_bottom="1600.0",
                mouse_filter="2", color="Color(0.11, 0.1, 0.14, 1)"))
out.append(node("Solids", "Node2D", "."))
for i, p in enumerate(SOLIDS):
    out.append(node(f"Solid{i}", "StaticBody2D", "Solids"))
    out.append(node("Collision", "CollisionPolygon2D", f"Solids/Solid{i}", polygon=pts(p)))
    out.append(node("Look", "Polygon2D", f"Solids/Solid{i}", color="Color(0.36, 0.34, 0.31, 1)", polygon=pts(p)))
out.append(node("Enemies", "Node2D", "."))
for name, d, (x, y) in ENEMIES:
    out.append(node(name, "Node2D", "Enemies", position=f"Vector2({x}, {y})", script='ExtResource("enemy")',
                    **{"def": f'ExtResource("def_{d}")'}))
out.append(node("Player", "CharacterBody2D", ".", position="Vector2(250, 1000)", motion_mode="1",
                script='ExtResource("player")'))
out.append(node("Shape", "CollisionShape2D", "Player", shape='SubResource("player_shape")'))
out.append(node("Visual", "Node2D", "Player"))
out.append(node("Flame", "Polygon2D", "Player/Visual", visible="false", position="Vector2(-13.2, 0)",
                color="Color(0.941, 0.541, 0.235, 0.8)", polygon="PackedVector2Array(0, -3, -21, 0, 0, 3)"))
out.append(node("Sprite", "Sprite2D", "Player/Visual", scale="Vector2(0.721, 0.721)", texture='ExtResource("tex")',
                offset="Vector2(-6, 11.6)"))
out.append(node("PrimarySlot", "Node", "Player", script='ExtResource("slot")',
                weapons='Array[Resource]([ExtResource("crystals")])'))
out.append(node("SpecialSlot", "Node2D", "Player", script='ExtResource("special_slot")',
                weapons='Array[Resource]([ExtResource("bomb")])'))
out.append(node("HeavySlot", "Node2D", "Player", script='ExtResource("heavy_slot")', heavy='ExtResource("punch")'))
out.append(node("Bullets", "Node2D", ".", script='ExtResource("bullets")'))
out.append(node("Fx", "Node2D", ".", script='ExtResource("fx")'))
out.append(node("Camera", "Camera2D", ".", ' node_paths=PackedStringArray("target")', process_callback="0",
                script='ExtResource("camera")', target='NodePath("../Player")'))
out.append(node("Hud", "CanvasLayer", "."))
out.append(node("Debug", "Label", "Hud", anchors_preset="2", anchor_top="1.0", anchor_bottom="1.0",
                offset_left="12.0", offset_top="-140.0", offset_right="600.0", offset_bottom="-8.0",
                grow_vertical="0", script='ExtResource("hud")'))
open("rooms/sandbox/enemy_room.tscn", "w").write("\n".join(out))
