class_name Agent

##One of the people.

const NOWHERE : int = -1

var id : int
var town : int #where they live
var place : int #the market they are at: merchants travel, soldiers stand guard, and others walk to their lord for a loan
var destination : int #the market they are going to
var rounds_left : int = 0 #markets until they arrive, or 0 if they aren't on the road
var job : int = Jobs.FARMER
var workplace : int = NOWHERE #a location point of the world
var second_field : int = NOWHERE #the second place a farmer works with a horse, maybe on the same field
var is_mounted : bool = false #whether a soldier has one of his lord's horses
var has_lost_land : bool = false #last season, because they couldn't pay the property tax
var post : int = NOWHERE #the region a soldier guards
var coins : float
var stock : Array[float] = Goods.none() #by good
var skill : Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] #by job, 0 to 1, or more after research
var tool_life : Array[int] = [0, 0, 0, 0, 0, 0, 0, 0] #by job: what is left in the equipment, see Jobs.tool_life
var is_hired : bool = false #whether a builder or teacher had work last season
var teaches : int = Jobs.NONE #the trade, if they are a teacher
var taught_in : int = NOWHERE #the town where a teacher had a class last season. Those hired without one did research
var has_forged : bool = false #whether a smith had any iron to work since the season began
var cargo : Cargo = Cargo.new()
var missed_good : int = NOWHERE #what a merchant wanted most at the last market, if he got nothing at all: he was too poor, or nobody sold
var loan : Loan = null #the one they have to pay back
var no_loan_before : int = 0 #the season from which a lord lends to them again
var no_army_before : int = 0 #the season from which a lord takes them as a soldier again
var sentiment : float = 1.0
var income : float = 0.0 #coins earned at the last market, after costs
var hunger : float = 0.0 #share of the last meal that was missing


##Goods a merchant carries to sell, of as many kinds as he likes. Everything is by good.
class Cargo:
	var amount : Array[float] = Goods.none()
	var unit_cost : Array[float] = Goods.none() #what was paid for it
	var origin : Array[int] = [NOWHERE, NOWHERE, NOWHERE, NOWHERE, NOWHERE, NOWHERE] #the market where it was bought

	func size() -> float:
		return amount[Goods.GRAIN] + amount[Goods.IRON] + amount[Goods.GEAR] + amount[Goods.PLOW] + amount[Goods.PICK] + amount[Goods.HORSE]

	func is_empty() -> bool:
		return amount.max() <= Market.DUST

	func holds(good : int) -> bool:
		return amount[good] > Market.DUST


##Coins of their loan that aren't spent yet.
func borrowed() -> float:
	return loan.unspent if loan != null else 0.0


##Gives them equipment for their job, with this much life left.
func equip(life : int) -> void:
	tool_life[job] = life
	if loan != null and loan.state == Loan.PAYING and loan.job == job:
		loan.has_tool = false #this one they paid for themselves


func is_travelling() -> bool:
	return rounds_left > 0


##How hard somebody works, or how much of their tax they pay: full when happy, down to the given share when not.
func willingness(when_unhappy : float) -> float:
	return lerpf(when_unhappy, 1.0, sentiment)
