extends RefCounted
# РљРѕРЅСЃС‚Р°РЅС‚С‹ Р±Р°Р»Р°РЅСЃР°. РћРґРёРЅ СЃРјС‹СЃР» = РѕРґРЅРѕ РёРјСЏ.
# Р“СЂСѓРїРїС‹: РїРѕРёСЃРє, РЅСѓР¶РґС‹, РѕС†РµРЅРєР°, РѕС‚РґС‹С…, РµРґР°, РјСЏСЃРѕ, РєРѕСЃС‚С‘СЂ.

# РџРѕРёСЃРє Рё РґРІРёР¶РµРЅРёРµ
const WIDE_SEARCH_STEPS := 260
const NORMAL_SEARCH_STEPS := 130
const WIDE_SEARCH_URGENT := 20.0
const WIDE_SEARCH_RETURN_DIST_SQ := 6400.0
const FIRE_LOW := 0.45
const WOOD_LOW := 0.5
const WOOD_TARGET := 3.0

# РќСѓР¶РґС‹
const DISCOMFORT_THRESHOLD := 0.45
const INJURED_HEALTH := 45.0
const INJURED_DIST := 40.0
const INJURED_PENALTY := 8.0
const COLD_WARMTH := 25.0
const COLD_DIST := 30.0
const COLD_PENALTY := 6.0
const TIRED_ENERGY := 25.0
const TIRED_DIST := 40.0
const TIRED_PENALTY := 5.0
const REST_FREEZING_WARMTH := 15.0
const REST_FREEZING_MULT := 0.3
const REST_STARVING_FOOD := 15.0
const REST_STARVING_MULT := 0.35
const BOAR_DANGER_PENALTY := 10.0

# РћС†РµРЅРєР° РґРµР№СЃС‚РІРёСЏ
const MIN_MEANINGFUL_SCORE := 4.0
const SCORE_SCALE := 140.0
const DISTANCE_PENALTY := 0.45
const HABIT_LAST_BONUS := 3.0
const FRACTION_DRINK := 0.75
const FRACTION_EAT := 0.55
const FRACTION_WARM := 0.65

# РћС‚РґС‹С… Рё С…РёР¶РёРЅР°
const REST_ENERGY_TOP := 85.0
const REST_ENERGY_SPAN := 70.0
const REST_BENEFIT_MIN := 0.15
const HUT_SEARCH_RADIUS := 90.0
const HUT_STAND_OFFSET := 3.4
const HUT_BENEFIT_BOOST := 1.35
const HUT_SOCIAL_RADIUS := 12.0
const HUT_SOCIAL_FACTOR := 0.5

# Р•РґР° Рё РѕС…РѕС‚Р°
const CARRIED_FOOD_MIN := 0.2
const CARRIED_FOOD_SPAN := 2.0
const CARRIED_BENEFIT_MIN := 0.2
const PREY_MEAT_DIVISOR := 8.0
const HUNT_BENEFIT_MIN := 0.2
const HUNT_BENEFIT_SCALE := 0.55
const HUNT_HUNGRY := 75.0
const FISH_BENEFIT := 0.45

# РњСЏСЃРѕ
const MEAT_FOR_BUTCHER := 4.0
const CARCASS_SEARCH_RADIUS := 70.0
const CARCASS_MEAT_DIVISOR := 4.0
const BUTCHER_BENEFIT_MIN := 0.15
const MEAT_FOR_DRY := 0.8
const DRY_MEAT_CAP := 16.0
const FIRE_FOR_DRY := 0.05

# РљРѕСЃС‚С‘СЂ Рё РґСЂРѕРІР°
const WOOD_FOR_FUEL := 0.5
const FIRE_OUT := 0.15
const FIRE_TARGET_TOP := 0.85
const FIRE_FUEL_LIMIT := 0.95
const GATHER_FIRE_WEIGHT := 170.0
const GATHER_BENEFIT_WEIGHT := 30.0
const GATHER_CAP_HALF := 70.0
const GATHER_CAP_LOW := 120.0
const GATHER_EMERGENCY_SCORE := 100.0
const GATHER_STARVING_MULT := 0.5
const FOOD_STARVING := 15.0
const FUEL_BASE_WEIGHT := 110.0
const FUEL_URGENCY_WEIGHT := 60.0
# --- РћС…РѕС‚Р° ---
const HUNT_RADIUS := 140.0
const PREY_MIN_GROWTH := 0.6
const HUNT_MAX_TICKS := 700
const HUNT_MAX_DIST := 170.0
const HUNT_STRIKE_DIST := 1.8
const STRIKE_COOLDOWN := 5
const STRIKE_CHANCE_BASE := 0.55
const STRIKE_CHANCE_RABBIT := 0.45
const STRIKE_CHANCE_BOAR := 0.5
const BOAR_HIT_BACK_CHANCE := 0.45
const BOAR_HIT_DAMAGE_MIN := 5.0
const BOAR_HIT_DAMAGE_MAX := 11.0

# --- Р”РІРёР¶РµРЅРёРµ ---
const HURT_HEALTH := 40.0
const HURT_SPEED_MULT := 0.75
const STAND_TOLERANCE := 0.72
const SEEK_NEAR_DIST := 3.0

# --- Р•РґР° Рё РјСЏСЃРѕ ---
const MEAT_MIN := 0.05
const BUTCHER_BITE := 0.35
const FORCED_CARCASS_SEARCH := 240.0
const DRY_BITE := 0.15
const DRY_MEAT_LOSS := 0.5
const FISH_CAUGHT_FOOD := 16.0
const FISH_BASE_CHANCE := 0.12
const HUNT_FORCED_BENEFIT := 0.6

# --- РљРѕСЃС‚С‘СЂ Рё РґСЂРѕРІР° ---
const GATHER_WOOD_BITE := 0.3
const FIRE_FUEL_BURN := 0.25
const FIRE_FUEL_HEAT := 0.36
const FIRE_FULL := 1.0
const WOOD_FOR_FUEL_MIN := 0.25
const MEAT_FOR_DRY_MIN := 0.3