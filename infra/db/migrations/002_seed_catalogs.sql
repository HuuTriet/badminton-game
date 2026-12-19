-- 002_seed_catalogs.sql
-- Sunny Yuna (#11) is default lead starter hero for Badminton Mobile!

INSERT INTO catalog_outfits (id, display_name, rarity, price_coins, model_path, preview_texture, sort_order) VALUES
    ('blaze_red', 'Sunny Yuna', 'starter', 0, 'res://assets/models/characters/athlete_yuna.glb', 'res://assets/textures/portrait_sunny_yuna.jpg', 1),
    ('striker_blue', 'Striker Kai', 'starter', 0, 'res://assets/models/characters/athlete_kai.glb', 'res://assets/textures/portrait_striker_kai.jpg', 2),
    ('phantom_black', 'Phantom Hana', 'rare', 250, 'res://assets/models/characters/athlete_hana.glb', 'res://assets/textures/portrait_phantom_hana.jpg', 3),
    ('sakura_white', 'Iron Ren', 'epic', 400, 'res://assets/models/characters/athlete_ren.glb', 'res://assets/textures/portrait_iron_ren.jpg', 4)
ON CONFLICT (id) DO UPDATE SET
    display_name = EXCLUDED.display_name, rarity = EXCLUDED.rarity, price_coins = EXCLUDED.price_coins,
    model_path = EXCLUDED.model_path, preview_texture = EXCLUDED.preview_texture, sort_order = EXCLUDED.sort_order;

INSERT INTO catalog_rackets (id, display_name, rarity, price_coins, model_path, preview_texture, frame_color, accent_color, trail_color, sort_order) VALUES
    ('solar_flame', 'Solar Flame Pro', 'starter', 0, 'res://assets/models/rackets/racket_pro.glb', 'res://assets/textures/preview_racket_solar.png', '#f24a3a', '#ffd638', '#ff7828', 1),
    ('aero_swift', 'Aero Swift 100', 'starter', 0, 'res://assets/models/rackets/racket_pro.glb', 'res://assets/textures/preview_racket_aero.png', '#18aefc', '#f8fcff', '#28dcff', 2),
    ('phantom_carbon', 'Phantom Carbon X', 'rare', 200, 'res://assets/models/rackets/racket_pro.glb', 'res://assets/textures/preview_racket_phantom.png', '#202836', '#18ecc0', '#1ceec4', 3),
    ('dragon_gold', 'Dragon Gold 99', 'epic', 500, 'res://assets/models/rackets/racket_pro.glb', 'res://assets/textures/preview_racket_gold.png', '#f6bc22', '#fff4c0', '#ffd842', 4)
ON CONFLICT (id) DO UPDATE SET
    display_name = EXCLUDED.display_name, rarity = EXCLUDED.rarity, price_coins = EXCLUDED.price_coins,
    model_path = EXCLUDED.model_path, preview_texture = EXCLUDED.preview_texture,
    frame_color = EXCLUDED.frame_color, accent_color = EXCLUDED.accent_color, trail_color = EXCLUDED.trail_color, sort_order = EXCLUDED.sort_order;

INSERT INTO catalog_courts (id, display_name, rarity, price_coins, floor_material, net_material, preview_texture, surround_color, line_color, ambient_energy, sun_energy, sort_order) VALUES
    ('indoor_maple', 'BWF Maple Arena', 'starter', 0, 'res://assets/materials/mat_court_badminton.tres', 'res://assets/materials/mat_net_mesh.tres', 'res://assets/textures/court_badminton_green.png', '#d4a46a', '#ffffff', 0.44, 0.86, 1),
    ('sunset_beach', 'Sunset Beach Open', 'starter', 0, 'res://assets/materials/mat_court_beach.tres', 'res://assets/materials/mat_net_mesh.tres', 'res://assets/textures/court_beach_sand_albedo.png', '#c4944e', '#ffffff', 0.40, 0.78, 2),
    ('tokyo_night', 'Tokyo Neon Hall', 'rare', 300, 'res://assets/materials/mat_court_night.tres', 'res://assets/materials/mat_net_mesh.tres', 'res://assets/textures/court_tokyo_night_albedo.png', '#13223b', '#42f0ff', 0.36, 0.72, 3)
ON CONFLICT (id) DO UPDATE SET
    display_name = EXCLUDED.display_name, rarity = EXCLUDED.rarity, price_coins = EXCLUDED.price_coins,
    floor_material = EXCLUDED.floor_material, net_material = EXCLUDED.net_material,
    preview_texture = EXCLUDED.preview_texture, surround_color = EXCLUDED.surround_color,
    line_color = EXCLUDED.line_color, ambient_energy = EXCLUDED.ambient_energy, sun_energy = EXCLUDED.sun_energy, sort_order = EXCLUDED.sort_order;

INSERT INTO catalog_modes (id, display_name, players_per_team, court_half_length, court_half_width, points_to_win, win_by_margin, win_coins, win_xp, sort_order) VALUES
    ('1v1', '1v1 Đơn', 1, 6.7, 3.05, 11, 2, 65, 85, 1),
    ('2v2', '2v2 Đôi', 2, 6.7, 3.05, 11, 2, 95, 120, 2)
ON CONFLICT (id) DO UPDATE SET
    display_name = EXCLUDED.display_name, players_per_team = EXCLUDED.players_per_team,
    court_half_length = EXCLUDED.court_half_length, court_half_width = EXCLUDED.court_half_width,
    points_to_win = EXCLUDED.points_to_win, win_by_margin = EXCLUDED.win_by_margin,
    win_coins = EXCLUDED.win_coins, win_xp = EXCLUDED.win_xp, sort_order = EXCLUDED.sort_order;
