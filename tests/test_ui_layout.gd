extends SceneTree

var _failures: Array[String] = []
var _checks := 0
var _view: SubViewport
var _main: Main

func _initialize() -> void:
	_run.call_deferred()

func _settle() -> void:
	for frame in 8:
		await process_frame

func _check(value: bool, message: String) -> void:
	_checks += 1
	if not value:
		_failures.append(message)

func _find_button(node: Node, text: String) -> Button:
	if node is Button:
		var button: Button = node
		if button.text == text:
			return button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null

func _panel_fits(panel: Control, context: String) -> void:
	var rect := panel.get_global_rect()
	_check(rect.position.x >= -1 and rect.position.y >= -1 and rect.end.x <= _view.size.x + 1 and rect.end.y <= _view.size.y + 1, context + " bounds " + str(rect))


func _contains_label_text(node: Node, needle: String) -> bool:
	if node is Label:
		var label: Label = node
		if label.text.contains(needle):
			return true
	for child in node.get_children():
		if _contains_label_text(child, needle):
			return true
	return false

func _run() -> void:
	var pages: Array[Dictionary] = [{"title": "ПРОВЕРКА ОБУЧЕНИЯ", "body": "Правила игры. ".repeat(30), "hint": "НАЖМИ ДАЛЕЕ"}]
	var empty_entries: Array[Dictionary] = []
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://ui_layout_test.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	root.add_child(_view)
	_main = load("res://scenes/main.tscn").instantiate()
	_view.add_child(_main)
	await _settle()
	var settings: SettingsScreen = _main.get_node("SettingsScreen")
	settings.show_settings(meta)
	await _settle()
	var move_confirm_button := _find_button(settings, "ПОДТВЕРЖДЕНИЕ ХОДА: ВКЛ")
	_check(move_confirm_button != null, "settings show move confirmation toggle")
	if move_confirm_button != null:
		move_confirm_button.pressed.emit()
		_check(meta.get_setting("move_confirm") == 0, "move confirmation toggle saves disabled state")
		_check(move_confirm_button.text == "ПОДТВЕРЖДЕНИЕ ХОДА: ВЫКЛ", "move confirmation toggle updates its label")
		move_confirm_button.pressed.emit()
		_check(meta.get_setting("move_confirm") == 100, "move confirmation toggle saves enabled state")
	settings.hide_screen()
	var setup: NewRunScreen = _main.get_node("NewRunScreen")
	_main.get_node("MainMenuScreen").hide_screen()
	setup.show_setup(meta)
	await _settle()
	# Every deck/stake combination, including locked states, must keep identical geometry.
	await create_timer(.4).timeout
	var initial_rect := setup._panel.get_global_rect()
	for deck_index in setup._decks.size():
		setup._deck_index = deck_index
		for stake_index in setup._stakes.size():
			setup._stake_index = stake_index
			setup._render()
			await _settle()
			var rect := setup._panel.get_global_rect()
			_check(rect.position.distance_to(initial_rect.position) < 1 and rect.size.distance_to(initial_rect.size) < 1, "setup must not jump for deck %d stake %d: %s vs %s" % [deck_index, stake_index, str(rect), str(initial_rect)])
			_panel_fits(setup._panel, "setup %d/%d" % [deck_index, stake_index])
	meta.deck_progress["base"] = 2
	meta.deck_best_scores["base"] = 123456
	setup.show_setup(meta)
	_check(setup._stake_index == 3, "next uncompleted stake selected by default")
	setup._stake_index = 1
	setup._render()
	_check(setup._stake_badge_label.text == "ПРОЙДЕНО" and not setup._play_button.disabled, "completed stakes marked and replayable")
	_check(setup._stake_record_label.text.contains("123 456"), "deck record shown")
	setup._stake_index = 0
	setup._on_play_pressed()
	await _settle()
	# Fill all eight slots and make a real shop from the current run state.
	var run_state = root.get_node("RunManager").get_run_state()
	for id in CardCatalog.get_card_ids():
		if run_state.is_deck_full(): break
		run_state.add_card(id)
	_check(run_state.deck.size() == RunState.MAX_DECK_SIZE and not run_state.add_card(&"red_orb"), "card beyond limit rejected")
	_main._refresh_all_hud()
	var shop: ShopScreen = _main.get_node("ShopScreen")
	var offers: Array[Dictionary] = []
	for id in [&"red_orb", &"green_forest", &"blue_glacier"]:
		var card := CardCatalog.get_card(id)
		offers.append({"card_id": id, "kind": "КАРТА", "name": card.display_name, "description": card.description, "icon_color": card.color, "accent": UiStyle.COLOR_CYAN, "price": 12, "can_buy": false, "buy_text": "НЕТ МЕСТА"})
	offers.append({"card_id": &"stone_heart", "kind": "РЕЛИКВИЯ", "name": "Каменное сердце", "description": "Каждый матч на каскаде 2+ даёт +1 к множителю.", "accent": UiStyle.COLOR_CYAN, "price": 18, "can_buy": true, "buy_text": "КУПИТЬ 18"})
	var deck_entries: Array[Dictionary] = []
	for index in run_state.deck.size():
		var card := CardCatalog.get_card(run_state.deck[index])
		deck_entries.append({"index": index, "card_id": card.id, "name": card.display_name, "description": card.description, "color": card.color, "can_sell": true})
	setup.hide_screen()
	shop.show_shop(offers, 100, true, "КОЛОДА ПОЛНА: ПРОДАЙ КАРТУ", 5, [{"card_id": &"red_orb", "mergeable": true, "can_merge": false, "merge_price": 14}], deck_entries)
	await _settle()
	_check(_find_button(shop._deck_row.get_child(0), "СЛИТЬ 14") != null, "duplicate cards expose a merge action with its price")
	_check(_find_button(shop._deck_row.get_child(0), "СЛИТЬ 14").disabled, "merge action is disabled when gold is insufficient")
	_check(shop._deck_header_label.text == "КОЛОДА (6 / 6)", "shop deck header matches deck slots")
	_check(shop._free_slots_label.text.contains("СВОБОДНО СЛОТОВ: 0"), "full deck shows zero free slots")
	_check(shop._deck_row.get_child_count() == RunState.MAX_DECK_SIZE, "full deck renders every slot")
	_check(shop._hint_label.text.contains("СЛОТЫ КАРТ ЗАНЯТЫ"), "full shop explains cards cannot be bought")
	_check(shop._hint_label.text.contains("РЕЛИКВИИ"), "full shop explains relics remain available")
	var card_offer_view: CardView = shop._offers_row.get_child(0)
	var relic_offer_view: CardView = shop._offers_row.get_child(3)
	_check(_find_button(card_offer_view, "НЕТ МЕСТА") != null, "full deck keeps card offers visible with no-space label")
	_check(_find_button(card_offer_view, "НЕТ МЕСТА").disabled, "full deck blocks card purchase")
	_check(_find_button(relic_offer_view, "КУПИТЬ 18") != null and not _find_button(relic_offer_view, "КУПИТЬ 18").disabled, "full deck still allows buying a relic")
	_check(_find_button(card_offer_view, "ЗАКРЕПИТЬ") != null, "shop offers expose the pin button again")
	var card: CardView = shop._deck_row.get_child(0)
	_check(card._face.get_node("FlipCard").tooltip_text.is_empty(), "card face has no hover tooltip")
	_check(_find_button(card_offer_view, "ЗАКРЕПИТЬ").tooltip_text.is_empty(), "card action has no hover tooltip")
	var card_size := card.get_combined_minimum_size()
	_check(card_size.y <= 178.5, "shop deck card fits its slot height")
	_check(card_offer_view.get_combined_minimum_size().y <= 286.5, "shop offer card fits its height")
	card.flip()
	await create_timer(.4).timeout
	_check(card._flipped and card._back.visible and not card._front.visible, "card flips to description")
	_check(card.get_combined_minimum_size() == card_size, "flip preserves card dimensions")
	card.flip()
	await create_timer(.4).timeout
	_check(not card._flipped, "card flips back")
	var partial_entries: Array[Dictionary] = []
	for index in 5:
		partial_entries.append(deck_entries[index])
	shop.show_shop(offers, 100, true, "КОЛОДА", 5, [], partial_entries, RunState.MAX_DECK_SIZE, "МАГАЗИН", "СЛЕДУЮЩИЙ ЭТАЖ", 7650)
	await _settle()
	_check(shop._deck_header_label.text == "КОЛОДА (5 / 6)", "shop deck header counts occupied slots")
	_check(shop._free_slots_label.text.contains("СВОБОДНО СЛОТОВ: 1"), "shop shows the number of free slots")
	_check(shop._run_score_label.text.contains("7 650"), "shop shows the run score")
	_check(shop._deck_row.get_child_count() == RunState.MAX_DECK_SIZE, "shop renders cards and free slots together")
	var free_slot := shop._deck_row.get_child(5)
	_check(_contains_label_text(free_slot, "СЛОТ 6") and _contains_label_text(free_slot, "СВОБОДЕН"), "free shop slot is labeled with its number")
	shop.show_shop(offers, 100, true, "КОЛОДА ПОЛНА: ПРОДАЙ КАРТУ", 5, [{"card_id": &"red_orb", "mergeable": true, "can_merge": false, "merge_price": 14}], deck_entries)
	await _settle()
	for dimensions in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(3440, 1440), Vector2i(768, 1024)]:
		_view.size = dimensions
		var menu: MainMenuScreen = _main.get_node("MainMenuScreen")
		menu.show_menu(meta)
		await _settle()
		_panel_fits(menu._menu_panel, "main menu at " + str(dimensions))
		menu.hide_screen()
		if dimensions.x >= 960:
			var camera: Camera3D = _main.get_node("CameraRig").camera
			for y in 8:
				for x in 8:
					var screen_point := camera.unproject_position(BoardVisual.cell_to_world(Vector2i(x, y), GridManager.DEFAULT_SIZE))
					_check(HudLayout.board_rect(Vector2(dimensions)).has_point(screen_point), "board cell must be clear of HUD at %s: %s" % [str(dimensions), str(screen_point)])
		setup.show_setup(meta)
		await _settle()
		_panel_fits(setup._panel, "setup at " + str(dimensions))
		setup.hide_screen()
		await _settle()
		_panel_fits(shop._panel, "full shop at " + str(dimensions))
		shop.hide_screen()
		for screen_name in ["SettingsScreen", "CollectionScreen", "ProgressScreen", "LeaderboardScreen", "WorkshopScreen", "PuzzleScreen", "TutorialScreen", "DeathScreen", "EventScreen", "RuleJournal", "UpgradePickScreen", "RouteScreen", "RewardScreen"]:
			var screen = _main.get_node_or_null(screen_name)
			if screen == null: continue
			match screen_name:
				"SettingsScreen": screen.show_settings(meta)
				"CollectionScreen": screen.show_collection(meta)
				"ProgressScreen": screen.show_progress(meta)
				"LeaderboardScreen": screen.show_leaderboard(meta)
				"WorkshopScreen": screen.show_workshop(meta)
				"PuzzleScreen": screen.show_puzzles(PuzzleCatalog.all_puzzles())
				"RouteScreen": screen.show_options(RouteOption.generate_options(123, 7), 2, 6, 12)
				"RewardScreen":
					var rewards: Array[RewardOffer] = []
					for id in [&"red_orb", &"green_forest", &"blue_glacier"]:
						var resource := CardCatalog.get_card(id)
						var offer := RewardOffer.new()
						offer.id = id
						offer.type = RewardOffer.Type.CARD
						offer.display_name = resource.display_name
						offer.description = resource.description
						rewards.append(offer)
					screen.show_offers(rewards, "ВЫБЕРИ НАГРАДУ", run_state.deck)
				"DeathScreen": screen.show_result(RunResult.new(run_state, true))
				"RuleJournal": screen.show_journal(empty_entries, empty_entries, empty_entries)
				"UpgradePickScreen": screen.show_choices(_main._upgrade_entries(), 1)
				"TutorialScreen": screen.show_tutorial(pages)
				"EventScreen": screen.show_event("ДЛИННЫЙ ЗАГОЛОВОК СОБЫТИЯ", "Проверка длинного описания. ".repeat(25), Array(["ПЕРВЫЙ ВАРИАНТ", "ВТОРОЙ ВАРИАНТ", "ТРЕТИЙ ВАРИАНТ"], TYPE_STRING, "", null))
				_: screen.visible = true
			await _settle()
			for fit in screen.find_children("ViewportFit", "Node", true, false):
				_panel_fits(fit._panel, screen_name + " at " + str(dimensions))
			screen.visible = false
		shop.visible = true
	var event_screen: EventScreen = _main.get_node("EventScreen")
	var dilemma_choices: Array[Dictionary] = [
		{"title": "ВЗЯТЬ ЗОЛОТО", "description": "+20 ЗОЛОТА / -1 ХОД", "enabled": true, "effects": []},
		{"title": "ЗАПЛАТИТЬ", "description": "+1 ХОД", "enabled": false, "tooltip": "Мало золота", "effects": []},
		{"title": "ОТКАЗАТЬСЯ", "description": "+5 ЗОЛОТА", "enabled": true, "effects": []},
	]
	event_screen.show_dilemma("ТЕСТОВАЯ ДИЛЕММА", "Проверка длинного описания выбора между этажами. ".repeat(4), dilemma_choices)
	await _settle()
	_panel_fits(event_screen._panel, "dilemma event")
	_check(event_screen._choices_box.get_child_count() == 3, "dilemma renders all choices")
	event_screen.hide_screen()
	var route_screen: RouteScreen = _main.get_node("RouteScreen")
	var boss_options := RouteOption.generate_options(12345, 4, 12, 1.0, run_state)
	route_screen.show_options(boss_options, 1, 3, 12)
	await _settle()
	_panel_fits(route_screen._panel, "boss route")
	_check(boss_options[0].boss_description.contains("Цвет") or not boss_options[0].boss_description.is_empty(), "boss route shows threat text")
	route_screen.hide_screen()
	var drag_card := CardView.new().setup({"compact": true, "hover": false, "drag_index": 1, "drag_group": "test", "title": "DRAG"})
	_view.add_child(drag_card)
	var moved: Array = []
	drag_card.reorder_requested.connect(func(from_index: int, to_index: int) -> void: moved.append([from_index, to_index]))
	_check(drag_card._can_drop_data(Vector2.ZERO, {"card_index": 0, "card_group": "test"}), "same hand accepts reorder")
	_check(not drag_card._can_drop_data(Vector2.ZERO, {"card_index": 0, "card_group": "other"}), "shop offers cannot be dragged into owned deck")
	drag_card._drop_data(Vector2.ZERO, {"card_index": 0, "card_group": "test"})
	_check(moved == [[0, 1]], "drop requests exact position change")
	drag_card.queue_free()
	for resource in CardCatalog.all_cards():
		_check(ResourceLoader.exists("res://assets/cards/%s.svg" % resource.id), "illustration exists for " + str(resource.id))
	for state in ["menu", "floor", "boss", "tension"]:
		for variant in ["default", "lofi", "arcade"]:
			var track: AudioStream = load("res://assets/music/%s_%s.ogg" % [state, variant])
			_check(track.get_length() >= 120.0, "music arrangement lasts at least two minutes")
	# Full decks retain the ability to replace/merge, sell, then buy into a free slot.
	var order: Array = run_state.deck.duplicate()
	_check(run_state.move_card(0, RunState.MAX_DECK_SIZE - 1) and run_state.deck[RunState.MAX_DECK_SIZE - 1] == order[0], "reorder retains exact card instance")
	var removed: StringName = run_state.remove_card_at(RunState.MAX_DECK_SIZE - 1)
	_check(removed == order[0] and run_state.add_card(&"green_growth") and run_state.is_deck_full(), "sell frees exactly one slot")
	_main.queue_free()
	await _settle()
	_view.queue_free()
	if FileAccess.file_exists(meta.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	print("UI layout: %d checks, %d failures" % [_checks, _failures.size()])
	for failure in _failures: print("FAIL ", failure)
	quit(0 if _failures.is_empty() else 1)
