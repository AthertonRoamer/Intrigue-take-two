class_name Agent

##One of the people.

const NOWHERE : int = -1

var id : int
var town : int #where they live
var place : int #the town they are in: merchants travel, and others walk to their lord for a loan
var destination : int #the town they are going to
var rounds_left : int = 0 #markets until they arrive, or 0 if they aren't on the road
var job : int = Jobs.FARMER
var workplace : int = NOWHERE #a location point of the world
var post : int = NOWHERE #the region a soldier guards. He still shops and eats at home
var coins : float
var stock : Array[float] = Goods.none() #by good
var skill : Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0] #by job, 0 to 1
var tool_life : Array[int] = [0, 0, 0, 0, 0] #by job: what is left in the equipment, see Jobs.tool_life
var has_forged : bool = false #whether a smith had any iron to work since the season began
var cargo : Cargo = Cargo.new()
var missed_good : int = NOWHERE #what a merchant wanted to buy at the last market but got nothing of: he was too poor, or nobody sold
var loan : Loan = null #the one they have to pay back
var no_loan_before : int = 0 #the season from which a lord lends to them again
var sentiment : float = 1.0
var income : float = 0.0 #coins earned at the last market, after costs
var hunger : float = 0.0 #share of the last meal that was missing


##Goods a merchant carries to sell.
class Cargo:
	var good : int = Goods.GRAIN
	var amount : float = 0.0
	var unit_cost : float = 0.0 #what was paid for it
	var origin : int = NOWHERE #the town where it was bought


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
