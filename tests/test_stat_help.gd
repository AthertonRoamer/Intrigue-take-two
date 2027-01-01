extends TestCase

var _screen : Node


func _open_screen() -> World:
	var world : World = make_world_with_loans(["Ada", "Bo"])
	play(world, 24, 0.2)
	var home : int = world.towns[0].region
	Simulation.advance(world, {0: [Orders.march(home, world.region_lord.find(1), 5, false)]})
	_screen = load("res://game/ui/match_screen.tscn").instantiate()
	_screen.current_match = Match.new()
	add_child(_screen)
	var view : Dictionary = WorldView.for_lord(world, 0)
	view.map_editor = World.NOBODY
	_screen._show_view(view)
	return world


func test_every_column_is_explained() -> void:
	_open_screen()
	for table_name : String in ["%Economies", "%Lords", "%Towns", "%Resources", "%People", "%Merchants", "%Trade", "%Battles", "%Lenders", "%LoanList", "%History"]:
		var table : StatsTable = _screen.get_node(table_name)
		var details : DebugDetails = _screen.get_node("%Details")
		details.current_tab = details.get_tab_idx_from_control(table if table.get_parent() == details else table.get_parent())
		check(table.columns > 1, "%s is empty" % table_name)
		for column in table.columns:
			check(table.get_column_title_tooltip_text(column) != "", "%s doesn't explain %s" % [table_name, table.get_column_title(column)])
	_screen.current_match.free()


func test_every_named_stat_in_a_label_is_explained() -> void:
	var world : World = _open_screen()
	var details : DebugDetails = _screen.get_node("%Details")
	details.current_tab = details.get_tab_idx_from_control(_screen.get_node("%Economies").get_parent())
	for region in world.region_lord.size():
		details.show_region(region)
		_check_labels()
	_screen.current_match.free()


func _check_labels() -> void: #braces that are left mean a name without an explanation
	var labels : Array[Node] = _screen.find_children("*", "RichTextLabel", true, false).filter(func(node : Node) -> bool: return node is StatLabel)
	check_equal(labels.size(), 37, "labels")
	for label : StatLabel in labels:
		var shown : String = label.get_parsed_text()
		check(shown != "" and not shown.contains("{"), "%s shows '%s'" % [label.name, shown])


func test_explanations_use_the_real_settings() -> void:
	var settings : GameSettings = GameSettings.new()
	settings.mood_speed = 0.37
	check(StatHelp.explain("Sentiment", settings).contains("37%"), "the setting isn't in the text")
	check(StatHelp.explain("Iron stored").contains("stockpile of iron"), "the good isn't in the text")
	for stat : String in StatHelp._TEXTS:
		var text : String = StatHelp.explain(stat.replace("{good}", "Iron"))
		check(text != "" and not text.contains("{"), "%s: %s" % [stat, text])


##The sums the explanations promise, checked in a game where everything happens.
func test_explained_sums_are_true() -> void:
	var world : World = make_world_with_loans(["Ada", "Bo"])
	for i in 30:
		var before : Dictionary = Stats.collect(world)
		var sentiments : Array = world.agents.map(func(agent : Agent) -> float: return agent.sentiment)
		Simulation.advance(world, {0: [Orders.set_trade(Goods.IRON, 10.0, 15.0), Orders.set_tariff(Goods.IRON, 0.1), Orders.set_loans(50.0), Orders.set_improvements(Jobs.FARMER, 2), Orders.set_apprenticeships(Jobs.MINER, 3), Orders.set_research(Jobs.MINER, 1)], 1: [Orders.set_tax(0.5)]})
		for lord in world.lords:
			check_near(lord.coffers, before.lords[lord.id].coffers + lord.tax_income + lord.land_tax_income + lord.tariff_income + lord.trade_income + lord.loan_income - lord.invested - lord.wages_paid, "coffers", 0.01)
			var tax : float = 0.0
			var out_of_reach : float = 0.0 #of people it left without a coin, who may have owed more than they had
			for agent in world.agents:
				if world.lord_of(world.towns[agent.town]) == lord:
					var due : float = maxf(agent.income, 0.0) * lord.tax_rate * lerpf(world.settings.unhappy_pay, 1.0, sentiments[agent.id])
					tax += due
					out_of_reach += due if agent.coins <= 0.0 else 0.0
			check(lord.tax_income <= tax + 0.01 and lord.tax_income >= tax - out_of_reach - 0.01,
					"tax income is %s, not %s less at most %s" % [lord.tax_income, tax, out_of_reach])
		for agent in world.agents:
			var target : float = clampf(1.0 - world.lord_of(world.towns[agent.town]).tax_rate - agent.hunger, 0.0, 1.0)
			check_near(agent.sentiment, sentiments[agent.id] + (target - sentiments[agent.id]) * world.settings.mood_speed, "sentiment")


func test_names_with_braces_are_left_alone() -> void:
	var label : StatLabel = StatLabel.new()
	label.markup = "{Bo} has {Coffers|coins} [b]x[/b]"
	check_equal(label.get_parsed_text(), "{Bo} has coins [b]x[/b]", "text")
	label.free()
