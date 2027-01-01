class_name GameSettings
extends Resource

##Every number the simulation can be tuned with. All of them are first guesses.

@export_group("Map")
@export var home_size : int = 5 #each lord's home land is a square of this many regions a side, unless there are three
@export_enum("T shape", "Wedges") var three_lord_map : int = HomeLands.WEDGES
@export var city_people : int = 500
@export var village_people : int = 125
@export var city_points : int = 4 #location points the buildings of a city cover
@export var village_points : int = 1
@export var city_mines : Vector2i = Vector2i(9, 12) #fewest and most mine points in the city's region
@export var village_mines : Vector2i = Vector2i(1, 2)
@export var forest_share : float = 0.1 #the rest of the open country is pasture: people make the fields

@export_group("Land")
@export var field_workers : int = 2 #how many people can work a point of field, or turn a point into one
@export var mine_workers : int = 5 #the same for mines
@export var reach : int = 2 #how many regions from their town people go to work
@export var pasture_effort : float = 2.0 #seasons of one person's work to turn a point into field
@export var forest_effort : float = 8.0
@export var mine_effort : float = 5.0 #digging a mine there takes this many times the work
@export var fallow_seasons : int = 2 #seasons a field or mine nobody works on takes to turn back into pasture

@export_group("People")
@export var starting_coins : float = 40.0
@export var starting_meals : float = 3.0
@export var starting_skill : Vector2 = Vector2(0.4, 0.8) #lowest and highest, in the job a person starts with
@export var starting_miners : float = 0.3 #share of the people (nobody starts as a merchant)
@export var starting_smiths : float = 0.06
@export var meal : float = 1.0 #grain one person eats a season
@export var skill_gain : float = 0.2 #share of what is left to learn, for each season of work
@export var skill_loss : float = 0.03 #for each season without practice
@export var untrained_output : float = 0.5 #share of a master's output that somebody without skill manages
@export var planning_seasons : int = 8 #how far ahead people look when they compare jobs
@export var reconsider_chance : float = 0.15 #chance that a person thinks about changing jobs in a season

@export_group("Production")
@export var grain_yield : float = 1.265 #a master's output in a season, without equipment
@export var iron_yield : float = 1.0
@export var tool_boost : float = 1.6 #output is multiplied by this with equipment
@export var mid_boost : float = 1.25 #the same for mid quality fields
@export var rich_boost : float = 1.5 #and for high quality fields and mines
@export var smith_yield : float = 2.0 #plows, picks and sets of war gear
@export var gear_iron : float = 2.0 #iron that goes into one set
@export var tool_iron : float = 2.0 #iron it takes to make a plow, pick or hammer
@export var tool_seasons : int = 8 #seasons of work before equipment wears out

@export_group("Merchants")
@export var market_rounds : int = 6 #times the markets are held in a season
@export var regions_per_round : float = 2.5 #how far merchants get between two markets
@export var cart_load : float = 20.0 #units a master merchant hauls
@export var cart_iron : float = 2.0 #iron it takes to make a cart
@export var cart_regions : int = 36 #regions a cart crosses before it is worn out

@export var import_share : float = 0.5 #share of a town's sales that merchants think they can supply

@export_group("Market")
@export var starting_grain_price : float = 10.0
@export var starting_iron_price : float = 10.0
@export var starting_gear_price : float = 20.0
@export var starting_tool_price : float = 30.0 #of a plow or pick
@export var reserve_meals : int = 3 #meals people like to have in store
@export var food_share : float = 0.2 #share of their money people would pay for the last meal of that reserve
@export var market_memory : float = 0.75 #share of the usual prices and sales that is left after a season, the rest is the last one's
@export var patience : float = 0.9 #each further meal or tool's worth of iron in store is worth this share of the one before

@export_group("War")
@export var city_soldiers : int = 10 #each lord starts with these, trained and equipped. They count as part of the people
@export var village_soldiers : int = 5
@export var starting_wage : float = 8.0
@export var starting_pay_seasons : int = 3 #seasons of wages for the starting soldiers in the coffers
@export var gear_seasons : int = 12 #seasons before war gear is worn out
@export var gear_boost : float = 2.0 #a soldier's strength is multiplied by this with war gear
@export var defender_boost : float = 1.2 #the same for all who defend their lord's region
@export var deadliness : float = 0.25 #men killed for each point of the enemy's strength
@export var desertion : float = 0.5 #chance that a soldier who missed a whole meal deserts, and in proportion for a part of one
@export var desertion_ban : int = 8 #seasons no lord takes him back
@export var fewest_to_take : int = 5 #soldiers it takes to take over a region

@export_group("Computer lords")
@export var npc_tax : float = 0.1
@export var npc_gear_order : float = 5.0 #the most war gear he buys in a season
@export var npc_gear_price : float = 35.0 #the most he pays for one
@export var npc_foresight : float = 8.0 #seasons his coffers should help to pay the soldiers

@export_group("Investments")
@export var road_builders : int = 10 #seasons of one builder's work for a road across a region, one way
@export var field_builders : int = 4 #the same to make a field better: first mid quality, then high quality
@export var mine_builders : int = 10
@export var builder_fee : float = 15.0 #coins a builder asks for a season at first
@export var starting_hire_limit : float = 20.0 #the most a lord pays one, or a teacher, until he changes it
@export var road_march : int = 3 #the most regions soldiers get along roads in a season
@export var road_wear : float = 0.1 #how much a region with a road wears a cart, compared to one without
@export var lesson_fee : float = 4.0 #coins for a seat in a class when the game starts
@export var class_size : int = 5 #how many a teacher teaches in a season
@export var teacher_skill : float = 0.9 #what somebody needs to teach a trade
@export var lesson_gain : float = 0.5 #how much of the way to their teacher's skill somebody gets in a season
@export var smallest_lesson : float = 0.1 #how much more skill their teacher needs to have
@export var research_gain : float = 0.04 #skill a teacher gets from a season of research, up to mastery
@export var research_difficulty : float = 4.0 #beyond it that is divided by their skill to this power

@export_group("Horses")
@export var herds : int = 4 #wild ones in the land each lord starts with
@export var herd_size : int = 6 #horses in each, at first and at most
@export var herd_growth : float = 0.25 #chance that one with a pair gets a foal in a season
@export var starting_horse_price : float = 40.0
@export var horse_meal : float = 0.5 #grain a horse eats a season
@export var horse_seasons : float = 16.0 #how long one lives, on average
@export var horse_hunger : float = 0.25 #chance that one without any food dies in a season
@export var paddock_horses : int = 4 #that a horse pasture has room for
@export var paddock_effort : float = 0.5 #making one takes this share of the work for a field
@export var foals : float = 0.3 #for each horse there in a season, with a master
@export var merchant_horses : int = 2 #most a merchant uses, each with a cart
@export var horse_boost : float = 1.5 #a soldier's strength is multiplied by this on a horse
@export var horse_march : int = 2 #times as far a soldier gets on one

@export_group("Loans")
@export var loans_on : bool = true #whether lords can lend. Without it they get no equipment to sell either, so the screen shows neither
@export var loan_jobs : Array[int] = [Jobs.FARMER] #whose equipment lords lend for
@export var loan_seasons : int = 8 #how long people take to pay one back
@export var loan_margin : float = 1.5 #people borrow this many times what the iron last cost, in case it gets dearer
@export var smallest_loan : float = 5.0
@export var top_loan_rate : float = 0.5 #interest for a season nobody goes beyond
@export var loan_patience : int = 4 #seasons to find iron, and payments in a row that can be missed, before the lord gives up on a loan
@export var loan_ban : int = 8 #seasons without a new loan after that
@export var loan_memory : int = 8 #seasons an ended loan stays on the list

@export_group("Tax and sentiment")
@export var starting_tax : float = 0.05
@export var tax_grief : float = 1.0 #sentiment lost to a tax of 100%
@export var hunger_grief : float = 1.0 #sentiment lost to an empty stomach
@export var mood_speed : float = 0.25 #how much of the way to its new level sentiment moves each season
@export var unhappy_work : float = 0.5 #share of their output that people without any sentiment left produce
@export var unhappy_pay : float = 0.3 #share of their tax that people without any sentiment left pay
