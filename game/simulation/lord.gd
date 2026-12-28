class_name Lord

var id : int
var name : String
var city : int #the town where the lord trades
var tax_rate : float
var tariff : Array[float] = [0.0, 0.0] #by good: share of the sale that merchants pay on goods from another lord's land
var trade_amount : Array[float] = [0.0, 0.0] #by good: units to buy every season, or to sell from the stockpile if below zero
var trade_limit : Array[float] = [0.0, 0.0] #by good: the most to pay for a unit, or the least to take
var coffers : float = 0.0
var stockpile : Array[float] = [0.0, 0.0] #by good

#from the last season
var tax_income : float = 0.0
var tariff_income : float = 0.0
var trade_income : float = 0.0 #below zero when the lord bought more than he sold
var imports : Array[float] = [0.0, 0.0] #by good: units foreign goods sold in his towns


func start_season() -> void:
	tax_income = 0.0
	tariff_income = 0.0
	trade_income = 0.0
	imports = [0.0, 0.0]
