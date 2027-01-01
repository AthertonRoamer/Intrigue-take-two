class_name Report

##The season report: what changed for one lord between two collections of Stats, most pressing first.

const SMALLEST_PRICE_CHANGE : float = 0.5 #in coins
const SMALLEST_AMOUNT : float = 0.05 #units worth a line


static func write(world : World, lord : Lord, before : Dictionary, after : Dictionary) -> Array[String]:
	var was : Dictionary = before.lords[lord.id]
	var now : Dictionary = after.lords[lord.id]
	var lines : Array[String] = []
	for battle in world.battles:
		_write_battle(battle, lord.id, world, lines)
	_write_bans(world, lord, before, after, lines)
	lines.append("%d coins of tax came in." % roundi(now.tax_income))
	if now.land_tax_income >= 0.5:
		lines.append("%d coins of property tax came in." % roundi(now.land_tax_income))
	if now.land_lost > 0:
		lines.append("%s couldn't pay the property tax and lost their land." % _people(now.land_lost))
	if now.tariff_income >= 0.5:
		lines.append("%d coins of tariffs came in." % roundi(now.tariff_income))
	if now.wages > 0.0:
		lines.append("You paid %d coins of wages." % roundi(now.wages))
	_write_investments(was, now, lord, lines)
	if lord.wage_lost > 0.0:
		lines.append("Your coffers can't pay %d soldiers a wage of %s any more. It fell to %s." % [lord.soldiers_wanted, lord.top_wage() + lord.wage_lost, lord.top_wage()])
	if now.soldiers != was.soldiers:
		lines.append("You have %d soldiers, %d %s than before." % [now.soldiers, absi(now.soldiers - was.soldiers), "more" if now.soldiers > was.soldiers else "fewer"])
	if lord.deserters > 0:
		lines.append("%s deserted, because they went hungry." % _soldiers(lord.deserters).capitalize())
	if now.loans_given > 0:
		lines.append("%s got a loan, at %d%% interest a season." % [_people(now.loans_given), roundi(now.loan_rate * 100.0)])
	if now.loans_defaulted > 0:
		lines.append("%s couldn't pay back their loan and lost the equipment to you." % _people(now.loans_defaulted))
	var used_up : Dictionary = {Goods.GRAIN: lord.fed_to_horses, Goods.IRON: 0.0, Goods.GEAR: 0.0, Goods.HORSE: lord.horses_died}
	for good in Goods.FOR_LORDS:
		var traded : float = lord.units_traded[good]
		var handed_out : float = was.stockpile[good] + traded - now.stockpile[good] - used_up[good] #(only war gear and horses are)
		var changes : Array[String] = []
		if absf(traded) >= SMALLEST_AMOUNT:
			changes.append("You %s %.1f %s." % ["bought" if traded > 0.0 else "sold", absf(traded), Goods.NAMES[good]])
		if used_up[good] >= SMALLEST_AMOUNT:
			changes.append("Your horses ate %.1f grain." % used_up[good] if good == Goods.GRAIN else "%d of your horses died." % roundi(used_up[good]))
		if handed_out >= SMALLEST_AMOUNT:
			changes.append("Your soldiers got %.1f %s from your store." % [handed_out, Goods.NAMES[good]])
		elif handed_out <= -SMALLEST_AMOUNT:
			changes.append("Soldiers who left gave back %.1f %s." % [-handed_out, Goods.NAMES[good]])
		if not changes.is_empty():
			lines.append("%s You have %.1f in store." % [" ".join(changes), now.stockpile[good]])
		if now.imports[good] >= 0.5:
			lines.append("%d %s %s sold to your people from abroad." % [roundi(now.imports[good]), Goods.NAMES[good], "were" if good == Goods.HORSE else "was"])
	if now.hungry > 0:
		lines.append("%s went hungry." % _people(now.hungry))
	var mood : int = roundi((now.sentiment - was.sentiment) * 100.0)
	if mood != 0:
		lines.append("Sentiment %s to %d%%." % ["rose" if mood > 0 else "fell", roundi(now.sentiment * 100.0)])
	var new_fields : int = now.fields - was.fields
	if new_fields > 0:
		lines.append("%d new %s cleared." % [new_fields, "field was" if new_fields == 1 else "fields were"])
	var new_mines : int = now.mines - was.mines
	if new_mines > 0:
		lines.append("%d new %s dug." % [new_mines, "mine was" if new_mines == 1 else "mines were"])
	for town in world.towns:
		if world.lord_of(town) == lord:
			_write_town(town, before.towns[town.id], after.towns[town.id], lines)
	return lines


static func _write_investments(was : Dictionary, now : Dictionary, lord : Lord, lines : Array[String]) -> void:
	var made : Array[String] = []
	if now.roads_built > 0:
		made.append("built %s" % _count(now.roads_built, "road"))
	for job in Builders.JOBS:
		if now.improved[job] > 0:
			made.append("made %s better" % _count(now.improved[job], "field" if job == Jobs.FARMER else "mine"))
	var taught : int = now.taught.reduce(func(sum : int, people : int) -> int: return sum + people, 0)
	if taught > 0:
		made.append("had %s taught" % _count(taught, "apprentice"))
	var researched : int = now.researched.reduce(func(sum : int, teachers : int) -> int: return sum + teachers, 0)
	if researched > 0:
		made.append("paid %s for research" % _count(researched, "teacher"))
	if made.is_empty() and now.invested >= 0.5:
		made.append("kept builders at work on what isn't finished yet")
	if not made.is_empty():
		lines.append("You invested %d coins: you %s." % [roundi(now.invested), " and ".join(made)])
	if lord.builders_missing > 0:
		lines.append("You needed %s more, but none were left for the %s coins you offer." % [_count(lord.builders_missing, "builder"), String.num(lord.hire_limit, 1)])
	if lord.lessons_missing > 0:
		lines.append("No teacher came for %s you want taught." % _people(lord.lessons_missing))
	if lord.teachers_missing > 0:
		lines.append("You could have paid %s more for research, but none came." % _count(lord.teachers_missing, "teacher"))
	for trade in Teachers.TRADES:
		if now.best_skill[trade] > maxf(was.best_skill[trade], 1.0) + 0.005:
			lines.append("Your best at %s is now at %d%%, up from %d%%." % [Teachers.SUBJECTS[trade], roundi(now.best_skill[trade] * 100.0), roundi(was.best_skill[trade] * 100.0)])
	if lord.building_unpaid:
		lines.append("Your coffers couldn't pay for all you want built.")
	for job in Builders.JOBS:
		if now.improved_by_people[job] > 0:
			lines.append("Your people had %s made better." % _count(now.improved_by_people[job], "field" if job == Jobs.FARMER else "mine"))


static func _count(number : int, thing : String) -> String:
	return "%d %s%s" % [number, thing, "" if number == 1 else "s"]


static func _write_bans(world : World, lord : Lord, before : Dictionary, after : Dictionary, lines : Array[String]) -> void:
	for other in world.lords:
		for pair : Array in [[lord.id, other.id, "You", other.name], [other.id, lord.id, other.name, "you"]]:
			var was_banned : bool = before.lords[pair[0]].bans.has(pair[1])
			if after.lords[pair[0]].bans.has(pair[1]) != was_banned:
				lines.append("%s %s trade with %s%s." % [pair[2], "allowed" if was_banned else "banned", pair[3], " again" if was_banned else ""])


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
			lines.append("%s: %s %s %s %.1f coins, to %.1f." % [town.name, Goods.NAMES[good], "are" if good == Goods.HORSE else "is", "up" if change > 0.0 else "down", absf(change), now.price[good]])


static func _people(count : int) -> String:
	return "1 person" if count == 1 else "%d people" % count
