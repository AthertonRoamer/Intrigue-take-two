class_name Loan

##Coins a lord lent to one person for a plow, pick or cart. See Loans for the rules.

enum {LOOKING, PAYING, PAID, DEFAULTED, UNUSED} #LOOKING: the coins are there, but the equipment (or a merchant's first cargo) isn't bought yet

var lord : int
var borrower : int
var job : int #whose equipment it was asked for
var season : int #when it was given
var ended : int = 0 #the season it was paid off, given up or given back in
var state : int = LOOKING
var rate : float #interest for a season, the same until the end
var amount : float #what was borrowed, without what was given back unspent
var unspent : float #the part of it that still waits for equipment or cargo. It buys nothing else
var principal : float #the part of it that still has to be paid back
var interest : float = 0.0 #charged but not paid yet
var payment : float = 0.0 #what is due each season
var arrears : float = 0.0 #what was due before and wasn't paid
var missed : int = 0 #payments in a row that weren't paid in full
var has_tool : bool = true #whether the equipment they have, once they have it, is still the one it paid for
var paid : float = 0.0 #so far, interest included


func owed() -> float:
	return principal + interest


func is_running() -> bool:
	return state == LOOKING or state == PAYING
