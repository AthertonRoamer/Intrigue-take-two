class_name Report

##The season report: what changed for one lord between two collections of Stats, most pressing first.

const SMALLEST_PRICE_CHANGE : float = 0.5 #in coins


static func write(world : World, lord : Lord, before : Dictionary, after : Dictionary) -> Array[String]:
	var was : Dictionary = before.lords[lord.id]
	var now : Dictionary = after.lords[lord.id]
	var lines : Array[String] = []
	for battle in world.battles:
		_write_battle(battle, lord.id, world, lines)
	lines.append("%d coins of tax came in." % roundi(now.tax_income))
	if now.tariff_income >= 0.5:
		lines.append("%d coins of tariffs came in." % roundi(now.tariff_income))
	if now.wages > 0.0:
		lines.append("You paid %d coins of wages." % roundi(now.wages))
	if lord.wage_lost > 0.0:
		lines.append("Your coffers can't pay %d soldiers a wage of %s any more. It fell to %s." % [lord.soldiers_wanted, lord.wage + lord.wage_lost, lord.wage])
	if now.soldiers != was.soldiers:
		lines.append("You have %d soldiers, %d %s than before." % [now.soldiers, absi(now.soldiers - was.soldiers), "more" if now.soldiers > was.soldiers else "fewer"])
	if now.loans_given > 0:
		lines.append("%s got a loan, at %d%% interest a season." % [_people(now.loans_given), roundi(now.loan_rate * 100.0)])
	if now.loans_defaulted > 0:
		lines.append("%s couldn't pay back their loan and lost the equipment to you." % _people(now.loans_defaulted))
	for good in Goods.FOR_LORDS:
		var stored : int = roundi(now.stockpile[good] - was.stockpile[good])
		if stored != 0:
			lines.append("You %s %d %s, and have %d in store." % ["bought" if stored > 0 else "sold", absi(stored), Goods.NAMES[good], roundi(now.stockpile[good])])
		if now.imports[good] >= 0.5:
			lines.append("%d %s was sold to your people from abroad." % [roundi(now.imports[good]), Goods.NAMES[good]])
	if now.hungry > 0:
		lines.append("%s went hungry." % _people(now.hungry))
	var mood : int = roundi((now.sentiment - was.sentiment) * 100.0)
	if mood != 0:
		lines.append("Sentiment %s to %d%%." % ["rose" if mood > 0 else "fell", roundi(now.sentiment * 100.0)])
	var new_fields : int = now.fields - was.fields
	if new_fields > 0:
		lines.append("%d new %s cleared." % [new_fields, "field was" if new_fields == 1 else "fields were"])
	for town in world.towns:
		if world.lord_of(town) == lord:
			_write_town(town, before.towns[town.id], after.towns[town.id], lines)
	return lines


##What a lord hears of a battle he was in, or of what happened to his region.
static func _write_battle(battle : Dictionary, lord_id : int, world : World, lines : Array[String]) -> void:
	var place : String = world.region_name(battle.region)
	var lost : int = 0
	var others : Array[String] = []
	var fought : bool = false
	for side : Dictionary in battle.sides:
		if side.lord == lord_id:
			fought = true
			lost = side.lost
		else:
			others.append("%s (%s, %d fell)" % [world.lords[side.lord].name, _soldiers(side.soldiers), side.lost])
	if not fought and battle.owner != lord_id:
		return
	var against : String = "" if others.is_empty() else " against " + " and ".join(others)
	var losses : String = " You lost %s." % _soldiers(lost) if lost > 0 else ""
	var winner : String = "Nobody" if battle.winner == World.NOBODY else "You" if battle.winner == lord_id else world.lords[battle.winner].name
	match battle.outcome:
		Armies.TOOK:
			lines.append("%s took %s%s.%s" % [winner, place, against if winner == "You" else "%s" % (" from you" if battle.owner == lord_id else ""), losses])
		Armies.RAIDED:
			lines.append("%s raided %s%s, and destroyed the property of %d.%s" % [winner, place, against if winner == "You" else "", battle.wrecked, losses])
		Armies.MOVED_OFF:
			lines.append("%s reached %s%s, but had too few soldiers left to take it.%s" % [winner, place, against if winner == "You" else "", losses])
		_:
			lines.append("%s won at %s%s.%s" % [winner, place, against, losses])


static func _soldiers(count : int) -> String:
	return "1 soldier" if count == 1 else "%d soldiers" % count


static func _write_town(town : Town, was : Dictionary, now : Dictionary, lines : Array[String]) -> void:
	for job in Jobs.ALL:
		var key : String = Jobs.NAMES[job] + "s"
		var change : int = now[key] - was[key]
		if change != 0:
			lines.append("%s: %d %s %s." % [town.name, absi(change), "more" if change > 0 else "fewer", key if absi(change) > 1 else Jobs.NAMES[job]])
	for good in Goods.FOR_LORDS:
		var change : float = now.price[good] - was.price[good]
		if absf(change) >= SMALLEST_PRICE_CHANGE:
			lines.append("%s: %s is %s %.1f coins, to %.1f." % [town.name, Goods.NAMES[good], "up" if change > 0.0 else "down", absf(change), now.price[good]])


static func _people(count : int) -> String:
	return "1 person" if count == 1 else "%d people" % count
