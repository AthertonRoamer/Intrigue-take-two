class_name Town

##A city or village with its own market, or the camp of soldiers who stand where there is neither. Nobody lives in a camp, and only grain is traded there.

var id : int #where it is among the world's markets
var name : String
var region : int
var is_city : bool
var is_camp : bool = false
var price : Array[float] = Goods.none() #by good
var traded : Array[float] = Goods.none() #by good: units sold at the markets of a whole season, up to the last one
var usual_price : Array[float] = Goods.none() #by good: the average, where the last seasons count most. People go by it when they think of becoming a smith or a merchant
var usual_traded : Array[float] = Goods.none() #the same for the units sold in a season
var offered : Array[float] = Goods.none() #by good: units for sale there, sold or not
var wanted : Array[float] = Goods.none() #by good: units people and the lord bid for but didn't get
var ordered : Array[float] = Goods.none() #by good: units the lord wants in a whole season, as far as his coffers go
var produced : Array[float] = Goods.none() #by good: what its people made last season, wherever they worked
var consumed : Array[float] = Goods.none() #the same for what they ate, or made into or used as equipment
var produced_in_all : Array[float] = Goods.none() #since the game began
var consumed_in_all : Array[float] = Goods.none()

var soldiers : int = 0 #standing there at the last market
var smiths : int = 0 #living there
var builders : int = 0 #living there, while everybody chooses their work
var builder_fee : float #coins each of them asks for a season
var builders_wanted : float = 0.0 #seasons of work for them that somebody can pay for, in all regions they may work in
var wild_horses : int = 0 #that its people could catch
var has_free_land : bool = false #whether a farmer with a horse would find a second place to work
var fed_to_horses : float = 0.0 #the part of the grain consumed last season that horses ate
var lesson_fee : Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0] #by trade: coins for a seat in a class, see Teachers
var lessons_wanted : Array = [[0.0, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0]] #by trade: coins there are for them, for each of Teachers.LEVELS
var smith_output : float = 0.0 #what they could make this season
var eaten_away : float = 0.0 #the part of the grain consumed last season that its people ate elsewhere

var _sold : Array[Array] = [[], [], [], [], [], []] #by good: units sold at each of the last markets


func count_sold(good : int, units : float, rounds : int) -> void:
	_sold[good].append(units)
	if _sold[good].size() > rounds:
		_sold[good].pop_front()
	traded[good] = _sold[good].reduce(func(sum : float, sold : float) -> float: return sum + sold, 0.0)


##A camp everybody has left trades nothing until somebody comes back.
func close() -> void:
	for list : Array[float] in [price, traded, usual_price, usual_traded, offered, wanted]:
		list.fill(0.0)
	_sold = [[], [], [], [], [], []]


##Units that could be sold there: at the next market if seasons is 0, or else in each of that many seasons. What people went without at the last market
##they buy only once.
func demand(good : int, seasons : int, rounds : int) -> float:
	if seasons == 0:
		return maxf(traded[good] / rounds + wanted[good], ordered[good] / rounds)
	return maxf(usual_traded[good] + wanted[good] / seasons, ordered[good])


func remember_season(memory : float) -> void:
	if is_camp and usual_price[Goods.GRAIN] == 0.0:
		memory = 0.0 #(it has just opened)
	for good in Goods.ALL:
		usual_price[good] = lerpf(price[good], usual_price[good], memory)
		usual_traded[good] = lerpf(traded[good], usual_traded[good], memory)


func start_season() -> void:
	eaten_away = 0.0
	fed_to_horses = 0.0
	produced.fill(0.0)
	consumed.fill(0.0)


func count_produced(good : int, units : float) -> void:
	produced[good] += units
	produced_in_all[good] += units


func count_consumed(good : int, units : float) -> void:
	consumed[good] += units
	consumed_in_all[good] += units
