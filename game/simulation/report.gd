class_name Report

##The season report: what changed for one lord between two collections of Stats, most pressing first.

const SMALLEST_PRICE_CHANGE : float = 0.5 #in coins


static func write(world : World, lord : Lord, before : Dictionary, after : Dictionary) -> Array[String]:
	var was : Dictionary = before.lords[lord.id]
	var now : Dictionary = after.lords[lord.id]
	var lines : Array[String] = []
	lines.append("%d coins of tax came in." % roundi(now.tax_income))
	if now.tariff_income >= 0.5:
		lines.append("%d coins of tariffs came in." % roundi(now.tariff_income))
	if now.loans_given > 0:
		lines.append("%s got a loan, at %d%% interest a season." % [_people(now.loans_given), roundi(now.loan_rate * 100.0)])
	if now.loans_defaulted > 0:
		lines.append("%s couldn't pay back their loan and lost the equipment to you." % _people(now.loans_defaulted))
	for good in Goods.ALL:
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


static func _write_town(town : Town, was : Dictionary, now : Dictionary, lines : Array[String]) -> void:
	for job in Jobs.ALL:
		var key : String = Jobs.NAMES[job] + "s"
		var change : int = now[key] - was[key]
		if change != 0:
			lines.append("%s: %d %s %s." % [town.name, absi(change), "more" if change > 0 else "fewer", key if absi(change) > 1 else Jobs.NAMES[job]])
	for good in Goods.ALL:
		var change : float = now.price[good] - was.price[good]
		if absf(change) >= SMALLEST_PRICE_CHANGE:
			lines.append("%s: %s is %s %.1f coins, to %.1f." % [town.name, Goods.NAMES[good], "up" if change > 0.0 else "down", absf(change), now.price[good]])


static func _people(count : int) -> String:
	return "1 person" if count == 1 else "%d people" % count
