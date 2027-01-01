class_name Lord

var id : int
var name : String
var city : int #the town the lord is in. Whoever deals with him has to be there
var tax_rate : float
var miners : int #his people in the mines, while everybody chooses their work
var soldiers : int #the same for his soldiers
var diggers : int #those digging new ones
var last_tax_rate : float #what people paid last, and what they go by before they hear of a new one
var land_tax : float = 0.0 #the property tax: share of what a square is worth that those who work it pay each season
var last_land_tax : float = 0.0 #the same as last_tax_rate
var tariff : Array[float] = Goods.none() #by good: share of the sale that merchants pay on goods from another lord's land
var bans : Array[int] = [] #lords whose land his own may not trade with
var trade_amount : Array[float] = Goods.none() #by good: units to buy every season, or to sell from the stockpile if below zero
var trade_limit : Array[float] = Goods.none() #by good: the most to pay for a unit, or the least to take
var loan_fund : float = 0.0 #the most coins to lend out in a season
var equipment : Array[Array] = [[], [], [], []] #by job: the life left in each piece he owns, see Jobs.tool_life
var equipment_price : Array[float] = [0.0, 0.0, 0.0, 0.0] #by job: what he asks for one as good as new, or 0 to keep them
var improvements : Array[int] = [0, 0] #by job that needs land: squares to have made better every season
var research : Array[int] = [0, 0, 0, 0, 0] #by trade: teachers to pay for it every season
var apprenticeships : Array[int] = [0, 0, 0, 0, 0] #by trade: people to have taught every season
var best_teacher : Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0] #by trade: the skill of the best who would teach his people, where he pays for it
var open_apprenticeships : Array[int] = [0, 0, 0, 0, 0] #those nobody has taken yet, while everybody chooses their work
var wild_horses : int = 0 #in his land for new breeders to catch, while everybody chooses their work
var soldiers_wanted : int = 0
var wage : float = 0.0 #coins for each soldier every season, never more than the coffers can pay to all he wants
var town_wages : Dictionary = {} #town -> what those who come from there get, where that is something else
var marches : Array[March] = [] #ordered for this season
var hire_limit : float #the most he pays a builder or teacher for a season
var road_plans : Array[Vector2i] = [] #those to build: region and way, see Roads
var protection : Dictionary = {} #location point -> whether it is to be protected, ordered for this season
var dismissals : Dictionary = {} #region -> soldiers there to send home this season
var coffers : float = 0.0
var stockpile : Array[float] = Goods.none() #by good

#from the last season
var tax_income : float = 0.0
var land_tax_income : float = 0.0
var land_lost : int = 0 #people who couldn't pay it
var tariff_income : float = 0.0
var units_traded : Array[float] = Goods.none() #by good: what he bought or sold of his order
var trade_income : float = 0.0 #below zero when the lord bought more than he sold
var loan_income : float = 0.0 #payments, minus what was lent
var loan_rate : float = 0.0 #interest for a season on the loans given
var loans_asked : int = 0 #people who wanted one
var loans_given : int = 0
var loans_defaulted : int = 0
var deserters : int = 0
var invested : float = 0.0 #coins for roads, better land, lessons and research
var improved : Array[int] = [0, 0] #by job: squares
var taught : Array[int] = [0, 0, 0, 0, 0] #by trade: people
var researched : Array[int] = [0, 0, 0, 0, 0] #by trade: teachers
var lessons_missing : int = 0 #people he would have paid for who found no teacher
var teachers_missing : int = 0 #the same for research
var roads_built : int = 0
var improved_by_people : Array[int] = [0, 0] #by job: squares they paid for themselves
var builders_missing : int = 0 #there were none left at what he offers
var building_unpaid : bool = false #his coffers were too empty for some of the work
var fed_to_horses : float = 0.0 #grain those in his store ate
var horses_died : float = 0.0 #in his store
var wages_paid : float = 0.0 #coins
var wage_lost : float = 0.0 #how far the highest wage fell at its end, because the coffers got too empty for it
var imports : Array[float] = Goods.none() #by good: units foreign goods sold in his towns

#since the game began, in coins
var lent_in_all : float = 0.0 #without what was given back unspent
var repaid_in_all : float = 0.0 #without the interest
var interest_in_all : float = 0.0
var lost_in_all : float = 0.0 #lent and never paid back
var defaults_in_all : int = 0 #people
var seized_in_all : int = 0 #pieces of equipment taken from those people


func start_season() -> void:
	tax_income = 0.0
	land_tax_income = 0.0
	land_lost = 0
	tariff_income = 0.0
	trade_income = 0.0
	units_traded = Goods.none()
	loan_income = 0.0
	wages_paid = 0.0
	deserters = 0
	fed_to_horses = 0.0
	horses_died = 0.0
	invested = 0.0
	improved = [0, 0]
	taught = [0, 0, 0, 0, 0]
	researched = [0, 0, 0, 0, 0]
	lessons_missing = 0
	teachers_missing = 0
	marches = []
	roads_built = 0
	builders_missing = 0
	building_unpaid = false
	improved_by_people = [0, 0]
	dismissals = {}
	loans_defaulted = 0
	imports = Goods.none()


func invest(coins : float) -> void:
	coffers -= coins
	invested += coins


##What he pays soldiers who come from a town.
func wage_in(town : int) -> float:
	return town_wages.get(town, wage)


func top_wage() -> float:
	return town_wages.values().reduce(func(most : float, each : float) -> float: return maxf(most, each), wage)


##The most coins his wages can take in a season, once he has all the soldiers he wants.
func wages_due() -> float:
	return soldiers_wanted * top_wage()


##An order to send soldiers from one region to another.
class March:
	var from : int
	var to : int
	var soldiers : int
	var raids : bool #otherwise they come to stay
