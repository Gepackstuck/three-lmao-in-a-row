extends TestCase


func _fresh_state() -> RunState:
	var state := RunState.new()
	state.deck = [&"red_orb", &"blue_ice", &"green_growth"]
	return state


func _make_rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_reward_offer_safety_flags() -> void:
	var gold := RewardOffer.new()
	gold.type = RewardOffer.Type.GOLD
	assert_true(gold.is_safe())
	var heal := RewardOffer.new()
	heal.type = RewardOffer.Type.UPGRADE
	heal.id = RewardOffer.UPGRADE_HEAL_ID
	assert_true(heal.is_safe())
	var max_hp := RewardOffer.new()
	max_hp.type = RewardOffer.Type.UPGRADE
	max_hp.id = RewardOffer.UPGRADE_MAX_HP_ID
	assert_true(max_hp.is_safe())
	var charge := RewardOffer.new()
	charge.type = RewardOffer.Type.UPGRADE
	charge.id = RewardOffer.UPGRADE_GRAVITY_CHARGE_ID
	assert_false(charge.is_safe())
	var card := RewardOffer.new()
	card.type = RewardOffer.Type.CARD
	card.id = &"red_orb"
	assert_false(card.is_safe())
	var relic := RewardOffer.new()
	relic.type = RewardOffer.Type.RELIC
	relic.id = &"charge_core"
	assert_false(relic.is_safe())


func test_generate_options_always_returns_three_with_safe_and_unique_ids() -> void:
	var table := RewardTable.new()
	var floor_types: Array[FloorData.FloorType] = [
		FloorData.FloorType.NORMAL,
		FloorData.FloorType.ELITE,
		FloorData.FloorType.BOSS,
		FloorData.FloorType.SHOP,
		FloorData.FloorType.EVENT,
	]
	for floor_type in floor_types:
		for floor_number in range(1, 13):
			for seed_value in range(0, 25):
				var offers := table.generate_options(
					_make_rng(seed_value * 131 + floor_number),
					floor_number,
					floor_type,
					_fresh_state()
				)
				assert_equal(offers.size(), RewardTable.REWARD_OPTION_COUNT)
				var safe_count := 0
				var ids: Array[StringName] = []
				for offer in offers:
					if offer.is_safe():
						safe_count += 1
					assert_false(offer.id == &"")
					assert_false(ids.has(offer.id))
					ids.append(offer.id)
				assert_true(safe_count >= 1, "Reward options must include a safe option.")


func test_generate_options_is_deterministic() -> void:
	var table := RewardTable.new()
	var state_a := _fresh_state()
	var offers_a := table.generate_options(
		_make_rng(555),
		3,
		FloorData.FloorType.NORMAL,
		state_a
	)
	var offers_b := table.generate_options(
		_make_rng(555),
		3,
		FloorData.FloorType.NORMAL,
		_fresh_state()
	)
	for index in offers_a.size():
		assert_equal(offers_a[index].to_dict(), offers_b[index].to_dict())


func test_boss_table_guarantees_relic_offer_when_available() -> void:
	var table := RewardTable.new()
	for seed_value in range(0, 30):
		var offers := table.generate_options(
			_make_rng(seed_value),
			5,
			FloorData.FloorType.BOSS,
			_fresh_state()
		)
		var has_relic := false
		for offer in offers:
			if offer.type == RewardOffer.Type.RELIC:
				has_relic = true
		assert_true(has_relic, "Boss rewards should include a relic when available.")


func test_owned_relics_are_not_offered() -> void:
	var table := RewardTable.new()
	var state := _fresh_state()
	state.add_relic(&"free_lever")
	state.add_relic(&"charge_core")
	for seed_value in range(0, 80):
		var offers := table.generate_options(
			_make_rng(seed_value),
			10,
			FloorData.FloorType.BOSS,
			state
		)
		for offer in offers:
			if offer.type != RewardOffer.Type.RELIC:
				continue
			assert_false(offer.id == &"free_lever")
			assert_false(offer.id == &"charge_core")


func test_upgrade_card_offer_targets_card_in_deck() -> void:
	var table := RewardTable.new()
	var state := _fresh_state()
	var found_upgrade := false
	for seed_value in range(0, 150):
		var offers := table.generate_options(
			_make_rng(seed_value),
			10,
			FloorData.FloorType.NORMAL,
			state
		)
		for offer in offers:
			if offer.type == RewardOffer.Type.UPGRADE and offer.id == RewardOffer.UPGRADE_CARD_ID:
				found_upgrade = true
				assert_equal(offer.payload["from"], &"red_orb")
				assert_equal(offer.payload["to"], &"red_laser")
				assert_true(offer.description.contains("Красный шар"))
	assert_true(found_upgrade, "Upgrade-card offer should appear when deck has an upgradeable card.")


func test_gold_value_scales_with_floor_and_boss_type() -> void:
	var table := RewardTable.new()
	var normal_low := _find_gold_offer(table, 1, FloorData.FloorType.NORMAL)
	var normal_high := _find_gold_offer(table, 4, FloorData.FloorType.NORMAL)
	var boss := _find_gold_offer(table, 5, FloorData.FloorType.BOSS)
	assert_true(normal_low != null and normal_high != null and boss != null)
	if normal_low != null and normal_high != null and boss != null:
		assert_true(normal_high.value > normal_low.value)
		assert_true(boss.value > normal_high.value)


func _find_gold_offer(
	table: RewardTable,
	floor_number: int,
	floor_type: FloorData.FloorType
) -> RewardOffer:
	for seed_value in range(0, 120):
		var offers := table.generate_options(
			_make_rng(seed_value),
			floor_number,
			floor_type,
			_fresh_state()
		)
		for offer in offers:
			if offer.type == RewardOffer.Type.GOLD:
				return offer
	return null


func test_shard_offer_is_never_safe() -> void:
	var offer := RewardOffer.new()
	offer.type = RewardOffer.Type.SHARD
	offer.id = &"shard_score_lens"
	assert_false(offer.is_safe())
	var table := RewardTable.new()
	var found_shard := false
	for seed_value in range(0, 60):
		var offers := table.generate_options(_make_rng(seed_value), 2, FloorData.FloorType.NORMAL, _fresh_state())
		for item in offers:
			if item.type == RewardOffer.Type.SHARD:
				found_shard = true
				assert_false(item.is_safe())
				assert_true(item.payload.has("shard_id"))
	assert_true(found_shard)


func test_unlocked_cards_filter_card_offers_when_set() -> void:
	var table := RewardTable.new()
	var state := _fresh_state()
	state.unlocked_cards = [&"red_orb", &"blue_ice", &"green_growth"]
	for seed_value in range(0, 80):
		var offers := table.generate_options(_make_rng(seed_value), 8, FloorData.FloorType.NORMAL, state)
		for offer in offers:
			if offer.type == RewardOffer.Type.CARD:
				assert_true(state.unlocked_cards.has(offer.id))


func test_shop_options_are_purchasable_and_prices_scale() -> void:
	var table := RewardTable.new()
	for seed_value in range(0, 20):
		var offers := table.generate_shop_options(_make_rng(seed_value), 3, _fresh_state())
		assert_equal(offers.size(), RewardTable.REWARD_OPTION_COUNT)
		var ids: Array[StringName] = []
		for offer in offers:
			assert_false(ids.has(offer.id))
			ids.append(offer.id)
			var is_card := offer.type == RewardOffer.Type.CARD
			var is_relic := offer.type == RewardOffer.Type.RELIC
			var is_upgrade := offer.type == RewardOffer.Type.UPGRADE and offer.id == RewardOffer.UPGRADE_CARD_ID
			assert_true(is_card or is_relic or is_upgrade)
			assert_true(RewardTable.offer_price(offer, 3) > 0)
	var cheap_card := RewardOffer.new()
	cheap_card.type = RewardOffer.Type.CARD
	cheap_card.rarity = RewardOffer.Rarity.COMMON
	var rare_card := RewardOffer.new()
	rare_card.type = RewardOffer.Type.CARD
	rare_card.rarity = RewardOffer.Rarity.RARE
	assert_true(RewardTable.offer_price(rare_card, 1) > RewardTable.offer_price(cheap_card, 1))
	assert_true(RewardTable.offer_price(cheap_card, 6) > RewardTable.offer_price(cheap_card, 1))
