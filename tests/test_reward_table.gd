extends TestCase


func _fresh_state() -> RunState:
	var state := RunState.new()
	state.deck = [&"red_orb", &"blue_ice", &"green_growth"]
	return state


func _make_rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_generate_options_returns_three_unique_build_choices() -> void:
	var table := RewardTable.new()
	for floor_type in [FloorData.FloorType.NORMAL, FloorData.FloorType.ELITE, FloorData.FloorType.BOSS]:
		for floor_number in range(1, 13):
			for seed_value in range(0, 20):
				var offers := table.generate_options(
					_make_rng(seed_value * 131 + floor_number),
					floor_number,
					floor_type,
					_fresh_state()
				)
				assert_equal(offers.size(), RewardTable.REWARD_OPTION_COUNT)
				var ids: Array[StringName] = []
				var has_build_choice := false
				for offer in offers:
					assert_false(offer.id == &"")
					assert_false(ids.has(offer.id))
					ids.append(offer.id)
					if offer.type == RewardOffer.Type.CARD or offer.type == RewardOffer.Type.UPGRADE:
						has_build_choice = true
					assert_true(
						offer.type == RewardOffer.Type.CARD
						or offer.type == RewardOffer.Type.RELIC
						or offer.type == RewardOffer.Type.UPGRADE
					)
				assert_true(has_build_choice, "Rewards must include a card or card upgrade.")
				var first := offers[0]
				assert_true(
					first.type == RewardOffer.Type.UPGRADE
					or (first.type == RewardOffer.Type.CARD
						and _card_color(first.id) in [GridManager.PieceType.RED, GridManager.PieceType.BLUE, GridManager.PieceType.GREEN])
				)


func _card_color(card_id: StringName) -> int:
	var card := CardCatalog.get_card(card_id)
	if card == null:
		return -1
	return card.color


func test_generate_options_is_deterministic() -> void:
	var table := RewardTable.new()
	var offers_a := table.generate_options(
		_make_rng(555),
		3,
		FloorData.FloorType.NORMAL,
		_fresh_state()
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
			4,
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
			12,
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
	for seed_value in range(0, 60):
		var offers := table.generate_options(
			_make_rng(seed_value),
			3,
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


func test_duplicate_cards_get_upgrade_offers_and_merge_paths() -> void:
	var table := RewardTable.new()
	var state := RunState.new()
	state.deck = [&"red_laser", &"red_laser", &"blue_ice", &"cursed_jackpot", &"cursed_jackpot"]
	var found_upgrade := false
	for seed_value in range(0, 120):
		for offer in table.generate_options(_make_rng(seed_value), 3, FloorData.FloorType.NORMAL, state):
			if offer.type != RewardOffer.Type.UPGRADE:
				continue
			found_upgrade = true
			assert_true(offer.payload.get("from", &"") == &"red_laser" or offer.payload.get("from", &"") == &"cursed_jackpot")
			assert_false(offer.payload.get("to", &"") == &"")
	assert_true(found_upgrade, "Duplicate advanced cards should appear in upgrade offers")
	assert_equal(RewardTable.upgraded_card_id(&"red_laser"), &"red_overload")
	assert_equal(RewardTable.upgraded_card_id(&"cursed_jackpot"), &"blessed_jackpot")


func test_full_deck_disables_new_cards_in_rewards_and_shop() -> void:
	var table := RewardTable.new()
	var state := RunState.new()
	for index in RunState.MAX_DECK_SIZE:
		state.add_card(&"red_orb")
	assert_true(state.is_deck_full())
	for floor_type in [FloorData.FloorType.NORMAL, FloorData.FloorType.ELITE, FloorData.FloorType.BOSS]:
		for seed_value in range(0, 20):
			var offers := table.generate_options(
				_make_rng(seed_value),
				5,
				floor_type,
				state
			)
			assert_equal(offers.size(), RewardTable.REWARD_OPTION_COUNT)
			var has_upgrade_or_relic := false
			for offer in offers:
				assert_false(offer.type == RewardOffer.Type.CARD)
				if offer.type == RewardOffer.Type.UPGRADE or offer.type == RewardOffer.Type.RELIC:
					has_upgrade_or_relic = true
			assert_true(has_upgrade_or_relic)
		var found_shop_card := false
		for seed_value in range(0, 20):
			var shop_offers := table.generate_shop_options(_make_rng(seed_value), 5, state)
			assert_equal(shop_offers.size(), RewardTable.REWARD_OPTION_COUNT)
			for offer in shop_offers:
				if offer.type == RewardOffer.Type.CARD:
					found_shop_card = true
				assert_true(
					offer.type == RewardOffer.Type.CARD
					or offer.type == RewardOffer.Type.RELIC
					or offer.type == RewardOffer.Type.UPGRADE
				)
		assert_true(found_shop_card, "Full deck still shows cards in the shop so the player can sell and replace")
	var normal_state := _fresh_state()
	var relic_offers := 0
	for seed_value in range(0, 120):
		var offers := table.generate_options(
			_make_rng(seed_value),
			5,
			FloorData.FloorType.NORMAL,
			normal_state
		)
		for offer in offers:
			if offer.type == RewardOffer.Type.RELIC:
				relic_offers += 1
	assert_true(relic_offers < 120, "Relics should stay a meaningful but uncommon reward.")
	for seed_value in range(0, 30):
		var elite_offers := table.generate_options(
			_make_rng(seed_value),
			5,
			FloorData.FloorType.ELITE,
			normal_state
		)
		var has_relic := false
		for offer in elite_offers:
			if offer.type == RewardOffer.Type.RELIC:
				has_relic = true
		assert_true(has_relic, "Elite rewards should guarantee a relic when available.")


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
	var relic_offer := RewardOffer.new()
	relic_offer.type = RewardOffer.Type.RELIC
	relic_offer.rarity = RewardOffer.Rarity.COMMON
	var relic_state := _fresh_state()
	var first_relic_price := RewardTable.offer_price(relic_offer, 6, relic_state)
	relic_state.add_relic(&"stone_heart")
	relic_state.add_relic(&"gold_magnet")
	assert_true(RewardTable.offer_price(relic_offer, 6, relic_state) > first_relic_price, "Relic prices rise with owned relics")


func test_compound_boss_offers_have_second_effect() -> void:
	var table := RewardTable.new()
	var found_cleanup := false
	var found_cursed_relic := false
	for seed_value in range(0, 80):
		var offers := table.generate_options(
			_make_rng(seed_value),
			4,
			FloorData.FloorType.BOSS,
			_fresh_state()
		)
		for offer in offers:
			if offer.type == RewardOffer.Type.UPGRADE and offer.payload.has("remove_card"):
				found_cleanup = true
				var remove_id := StringName(str(offer.payload.get("remove_card", "")))
				assert_true(remove_id != &"")
				assert_false(remove_id == StringName(str(offer.payload.get("from", ""))))
				assert_true(offer.description.contains("убрать"))
			if offer.type == RewardOffer.Type.RELIC and offer.payload.has("curse"):
				found_cursed_relic = true
				var curse_id := StringName(str(offer.payload.get("curse", "")))
				assert_true(curse_id == &"curse_turn" or str(curse_id).begins_with("bane_"))
				assert_true(offer.description.contains("ЦЕНА"))
	assert_true(found_cleanup, "boss rewards sometimes offer upgrade plus cleanup")
	assert_true(found_cursed_relic, "boss relics sometimes carry a curse price")
