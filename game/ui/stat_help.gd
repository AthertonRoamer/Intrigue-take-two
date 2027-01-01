class_name StatHelp

##Explains how every stat on the screen comes about, by the name it is shown under. Whoever changes a rule in the simulation changes its
##explanation here. {name} stands for a number from GameSettings, and {name%} for the same as a percentage.

const LINE_LENGTH : int = 80
const _LOANS : String = "\\[loans\\](.*?)\\[/loans\\]" #what only holds when lords can lend
const _GOOD : String = "{good}" #in the names of stats there is one of for each good

const _TEXTS : Dictionary = {
	#lords
	"Season": "Goes up by one when every player has ended the season. Four seasons make a year. In the History table: the season the row was recorded at the end of.",
	"Lord": "The player's name in the lobby, or a lord played by the computer. For a town: whoever rules the region it stands in.",
	"Coffers": "The lord's coins. Last season's amount + tax income + property tax + tariffs + trade[loans] + loans[/loans] - investments - wages. Wages come out of them first, before anything is bought. Starts with {starting_pay_seasons} seasons of wages for the first soldiers.",
	"Tax": "The tax rate the lord has set. Starts at {starting_tax%}. See Tax income for what it brings in, and Sentiment for what it costs.",
	"Property tax": "The share of what land is worth that the lord takes each season from those who work it. An ordinary square is worth what {field_workers} masters would grow there without plows, at the usual grain price in his city, whatever it is used for. Mid quality fields are worth {mid_boost} times as much, and high quality land {rich_boost} times. Everybody on a square splits the cost, so it weighs less on a full mine than on a field, and people count it in when they choose a job. Nobody can hide land, so it doesn't depend on sentiment. Those who work land feel it like an income tax at the same rate.",
	"Property tax income": "Coins of property tax from last season: number of squares people worked × what each is worth × rate, less what some couldn't pay.",
	"Lost their land": "People who couldn't pay the property tax last season. They gave what they had and had to leave their square. Those without work choose next, whoever would earn most on land first, and the ones who lost theirs come last.",
	"Investments": "Coins the lord paid builders for roads and better land, and teachers for lessons and research, last season. He pays when a season ends, and never so much that the next season's wages are missing.",
	"Roads": "A road goes across a region, left-right or up-down. With both, there is a crossroads where people can turn. Each takes {road_builders} seasons of one builder's work, and stays planned until it is finished. Soldiers march straight through a region with a road the way they are going, so they can get up to {road_march} regions in a season, and {horse_march} times as far on horses. Only another lord's soldiers in the way stop them, and they fight those. A cart wears only {road_wear%} as much there, but merchants aren't any faster. Anybody can use a road, enemies too, and nothing destroys it.",
	"Better land": "How many fields and mines to have made better every season. An ordinary field first becomes mid quality and gives {mid_boost} times as much as before, and the next time high quality, with {rich_boost} times. Each takes {field_builders} seasons of one builder's work. A mine becomes high quality at once, for {mine_builders}. It stays that way when nobody works it, whoever rules it, but raiders can destroy a field. What builders have started on comes first, then the fullest ones, then those nearest to the city. With a property tax, it also costs as many times as much.\nFarmers and miners have their own land made better too, when those who work it should earn more than it costs within {planning_seasons} seasons, and have coins beyond {reserve_meals} meals.",
	"Builders": "People who build roads and make land better for whoever pays them, lords as well as farmers and miners. They are hired when a season ends, and whoever offers most gets them first. Lords offer the most they set, and farmers and miners what better land should earn them in {planning_seasons} seasons, so it is worth it at any lower fee. They hire as many at a time as they have the coins for. All who hire from the same town pay the same: what the best offer was that got no builder, or while some are left without work, a tenth less than the season before. It is never more than anybody who got one offered. Nobody works for less than a meal costs. They go to where the work is, as fast as merchants: in up to {regions_per_round} regions from home they work all season, and further away they get less done. They also work in other lords' land, unless trade with it is banned. People take it up when they expect it to pay more than other jobs, so new work has to wait for builders for about a season.",
	"Pay limit": "The most you offer a builder, or a teacher for research, for a season. A full class of lessons you pay for earns its teacher at most this too. Others who offer more get them first. Builders often cost less, because everybody who hires from a town pays the same fee, see Builders. Next to it are what builders in your towns get on average now, and how many live there.",
	"Improving": "Work builders have done so far on making fields and mines here better. A field takes {field_builders} seasons of one builder's work to become mid quality and as many again for high quality, and a mine {mine_builders}.",
	"Apprenticeships": "How many people in each trade you want to have taught at the end of each season, and pay for. Those who know least come first. You offer 1/{class_size} of what you pay at most for each, so a full class earns its teacher that much, and often pay less, because all in a class pay the same. Teachers can turn you down for somebody who pays more. People who think of changing to a trade count on a lesson too, so more of them will. Anybody you don't pay for can still pay for themselves.",
	"Apprentices": "People who were taught on the lord's account last season.",
	"Research": "How many teachers of each trade you want to do research each season. You pay each of them as much as you pay anyone at most. Research adds {research_gain%} to the skill of a teacher, less the further they are beyond 100%, and nothing else can take anybody there. They keep it, and their lessons pass it on. A teacher does research if that pays them at least as much as a class would, so once you have pushed a trade far enough, pay for lessons instead of research to spread what they know.",
	"Researchers": "Teachers the lord paid for research last season.",
	"Best skill": "The skill of the best among your people, whatever they do for a living now. 100% is as far as practice gets anybody.",
	"Possible": "How many there would have been use for at the end of last season: fields or mines that somebody works and that can still be made better. For what you pay anyone: how many builders live in your towns.",
	"Mid quality fields": "How many of the fields are mid quality. They give {mid_boost} times as much, and builders can make them high quality.",
	"High quality fields": "How many of the fields are high quality. They give {rich_boost} times as much.",
	"High quality mines": "How many of the mines are high quality. They give {rich_boost} times as much.",
	"Tax income": "Coins of tax from last season, added up over the lord's people. Each pays: coins earned × tax rate × willingness. Willingness runs from {unhappy_pay%} at 0% sentiment to 100% at 100% sentiment. Nobody pays on a loss, or more than they have.",
	"Tariffs": "Coins of tariffs from last season. When a merchant sells goods bought in another lord's land in one of this lord's towns: units × price × tariff on that good.",
	"Trade": "Coins the lord himself made last season: units sold × price, minus units bought × price[loans], plus what he got for his plows[/loans]. Below 0 when he bought for more than he sold.",
	"Loans": "What loans did to the lord's coffers last season: payments and unspent loans that came back, minus what he lent out.",
	"{good} stored": "The lord's own stockpile of {good}. Goes up by what he buys in his city's market and down by what he sells there. It doesn't spoil, and his people can't use it. War gear and horses also go down when soldiers are given some, and up when one leaves and gives them back. Horses in store eat {horse_meal} of his stored grain each, and some die.",
	"{good} imports": "Units of {good} merchants sold in this lord's towns last season that they had bought in another lord's land.",
	"Regions": "Regions the lord rules, with or without a town. He starts with {home_size} × {home_size}, and takes or loses more in war.",
	"Fields": "Location points of field in all the lord's regions. Mid and high quality ones count as one too. Goes up when people clear pasture or forest, and down when raiders destroy one or nobody works one for {fallow_seasons} seasons.",
	"Mines": "Location points of mine in all the lord's regions. High quality ones count as one too. Goes up when people dig one, and down when nobody works one for {fallow_seasons} seasons.",
	"{good} tariff": "The share of a sale of {good} that merchants pay this lord if they bought it in another lord's land.",
	"{good} order": "The lord's standing order for {good} in his city's market, where people and merchants have to come to deal with him: how many units a season, spread over its {market_rounds} markets, and at which price limit. It stays until he changes it. He buys at most coffers ÷ limit units, and sells at most what he has stored.",
	"Trade bans": "Lords whose land this one forbids trade with. Merchants from either land stay out of the other, and nobody else can sell goods from one in the other. It takes only one of the two lords to ban it. It starts with the next season and lasts until he allows trade again. Merchants who are in the other land by then, or on their way to it, turn back home.",
	"Tariff %": "The share of the sale that merchants pay you on goods from another lord's land. It lands in your coffers. Merchants ask more to make up for it, or stay away.",
	"Buy / season": "Units you buy in your city every season, spread over its {market_rounds} markets, until you change it. Below 0, you sell that many from your store instead. You never buy more than coffers ÷ price limit, or sell more than you have.",
	"Price limit": "The most you pay for one unit when buying, or the least you take when selling. Everybody in the market pays the same price, so you often get a better one. If the price is past your limit, nothing happens.",
	"Stored": "Units in your own stockpile: everything you bought minus everything you sold.",

	#groups of people
	"People": "How many people live there, or live under this lord. Nobody is born yet. It goes down when soldiers fall in battle, and changes when a town changes hands.",
	"Farmers": "People whose job is farming, including those clearing land for a field. Each season everybody without work, and {reconsider_chance%} of the others by chance, takes the job that should bring in the most coins over {planning_seasons} seasons, counting training and equipment.",
	"Miners": "People whose job is mining. Each season everybody without work, and {reconsider_chance%} of the others by chance, takes the job that should bring in the most coins over {planning_seasons} seasons, counting training and equipment. Those digging a new mine count too.",
	"Merchants": "People whose job is hauling goods, counted where they live, not where they are. People take it up when the best trip from or to their town should earn more than farming or mining, going by usual prices: an average that keeps {market_memory%} of its old value every season, because a gap between two towns' prices rarely lasts. They count only the cargo they could pay for after a cart and a meal, as many trips as fit in a season, and expect every other one to be empty. They share what is for sale where the goods come from, and a town's demand ({import_share%} of what it sold last season) with the merchants already serving it.",
	"Smiths": "People whose job is making plows, picks and war gear from iron. They take it up when it should earn them more than farming, mining or hauling, going by usual prices and sales: an average that keeps {market_memory%} of its old value every season. The smiths of a town share what its people, merchants and lord buy. Nobody joins them while they can make all of that themselves.",
	"Soldiers": "People their lord pays to fight. Each season everybody without work, and {reconsider_chance%} of the others by chance, takes the job that should bring in the most coins over {planning_seasons} seasons. For a soldier that is the wage. New ones only join while there are fewer than the lord wants, and if he wants fewer, he chooses the regions where he stops paying some, and the weakest there go home. They shop and eat where they stand guard: in the town there, or in a camp if there is none. Hungry ones may desert.",
	"Breeders": "People who catch and breed horses, and sell those they have no room for. They need land but no equipment. People take it up when the horses should earn more than any other job over the next {planning_seasons} seasons, at the usual price, with their food taken off. They need two to start with, so they catch wild ones, or buy them if there are none left in reach.",
	"Teachers": "People who live from teaching a trade, or from research in it for a lord. They need {teacher_skill%} skill in it, and keep it. People take it up when it should earn more than any other job over the next {planning_seasons} seasons. When a season ends the best of them choose first, each what pays most. A class has up to {class_size} people of one town and trade, who each get {lesson_gain%} of the way to their teacher's skill, and who need at least {smallest_lesson%} less. Teachers travel as fast as merchants, and the longer the way, the smaller the class. They go to other lords' towns too, unless trade is banned.\nPeople pay for a lesson when it should earn them more than it costs. All in a class pay the same. That fee goes up by a tenth each season while somebody would pay more but finds no teacher, and down by a tenth while nobody would.",
	"Horses": "Horses people have, soldiers' mounts included, but not those in merchants' cargo or the lord's store. Parts of one are foals growing up. A farmer with a horse works a second place, on the same field or another. A merchant pulls one more cart with each, up to {merchant_horses}. Each eats {horse_meal} grain a season. They live about {horse_seasons} seasons, and every season {horse_hunger%} of those without any food die on top.",
	"Equipped": "People with working equipment for the job they have now, war gear for soldiers included. Farmers and miners buy their plows and picks, new from smiths or worn from people who don't use theirs. Merchants make a cart from {cart_iron} iron, and smiths a hammer from {tool_iron}. Farmers and miners produce {tool_boost} times as much with it, merchants can't haul without it, and smiths make {tool_boost} times as much with a hammer.",
	"Hungry": "People who missed more than 1% of last season's meal ({meal} grain). They eat after the market, so these are the ones who had too little and couldn't afford more.",
	"Sentiment": "Each season a person's sentiment moves {mood_speed%} of the way to a target: 100% - tax rate (and property tax, if they work land) × {tax_grief} - hunger × {hunger_grief}, but never below 0%. For a town or lord: the average of the people. Sentiment decides how hard people work (from {unhappy_work%} at 0% to 100%) and how much of their tax they pay (from {unhappy_pay%} at 0% to 100%).",
	"Wealth": "All the people's coins together. The lord's coffers aren't in it.",
	"Grain": "Grain people hold for themselves, after eating. Goes up by what they farm and buy, and down by what they sell and by a meal of {meal} each season. Merchants' cargo isn't in it.",
	"Iron": "Iron people hold for themselves. Goes up by what they mine and buy, and down by what they sell and by what they work: {tool_iron} iron for a plow, pick or hammer, {cart_iron} for a cart, and {gear_iron} for a set of war gear. Merchants' cargo isn't in it.",

	#towns
	"Town": "The city or village. Each has its own market. In the Resources table, All towns adds up those of one lord.",
	"Grain price": "Set at each of the season's {market_rounds} markets, the same for everybody there. This is the last one. Bids are paired with asks, highest bid and lowest ask first, until a bid is below the ask. The price is the middle of the range that suits everybody.\nWhat people bid: all their coins for the meal they are about to eat, and for the nth meal to keep after it, their coins × {food_share%} × {patience}^(n - {reserve_meals}). They offer stored meals for those same values. So the price rises when grain is short or people are rich.\nWithout a trade, it is what the remaining bids and asks point to.",
	"Iron price": "Set at each of the season's {market_rounds} markets, the same for everybody there. This is the last one. Bids are paired with asks, highest bid and lowest ask first, until a bid is below the ask. The price is the middle of the range that suits everybody.\nSmiths bid for the iron they will work before the next market: at most {patience} × the price of what they make ÷ the iron in it ({tool_iron} for a plow or pick, {gear_iron} for a set of war gear). Merchants without a cart bid what one should earn them over its life, with the cargo they could still pay for, ÷ {cart_iron}, and smiths the same for a hammer. All only go as far as their coins, after keeping the price of a meal (merchants who couldn't have bought one anyway don't keep it). People with spare iron ask the last market's price, and {patience} times as much for each further {tool_iron} iron.\nWithout a trade, it is what the remaining bids and asks point to.",
	"War Gear price": "Set at each of the season's {market_rounds} markets, in the same way as the price of iron. This is the last one. Only lords buy war gear, each in his own city, and merchants who haul it. Whoever has some asks {patience} times the last market's price, and {patience} times as much again for each further set, but smiths no less than the iron in it costs. While a lord wants more than there is, the price is his limit. Starts at {starting_gear_price}, and stays where it is while nobody trades any.",
	"{good} price": "For one as good as new. A worn one costs less, by as much of its life as is gone. Set at each of the season's {market_rounds} markets, in the same way as the price of iron. This is the last one. Whoever has none for their work bids what it should earn them over its life, as far as their coins go after a meal. If that isn't enough for a whole one, they buy a worn one. Sellers ask {patience} times the last price, and {patience} times as much again for each further one, but smiths no less than the {tool_iron} iron in it costs. Starts at {starting_tool_price}.",
	"{good} sold": "Units of {good} that changed hands in this town's markets last season, whoever bought and sold them: its people, merchants and the lord.",

	"{good} produced": "Units of {good} the town's people made last season, wherever they worked. See Farming, Mining and Smithing for what one person makes.",
	"Grain consumed": "Grain the town's people ate last season: {meal} each, or less if they had less. Merchants and soldiers count for the town they live in, wherever they are: see Eaten at home and Eaten away.",
	"Eaten at home": "The part of Grain consumed that was eaten in the town itself. Close to {meal} for each person at home means the town is really being fed.",
	"Eaten by horses": "The part of Grain consumed that horses ate: {horse_meal} for each. People eat first, and the lord feeds those in his store from his own grain.",
	"Eaten away": "The part of Grain consumed that merchants and soldiers from this town ate in other towns or in camps. They buy those meals there for themselves, or take them out of the grain they carry, so they aren't in the Trade table.",
	"War Gear consumed": "Sets of war gear given to soldiers from the town last season, minus what those who left gave back.",
	"{good} consumed": "{good} the town's people began to use last season, minus those they stopped using because they changed jobs. Those are for sale again. Worn ones count by the life they have left.",
	"Iron consumed": "Iron the town's people used last season: {tool_iron} for each plow, pick or hammer, {cart_iron} for each cart, and {gear_iron} for each set of war gear. Merchants count for the town they live in, wherever they are.",
	"{good} left over": "Produced - consumed last season. Below 0, the town used more {good} than it made, so it lived on stores or on what was brought in.",
	"{good} produced in all": "Units of {good} the town's people have made since the game began.",
	"{good} consumed in all": "Units of {good} the town's people have used up since the game began: grain by eating it, iron by making it into something, plows and picks by working with them, and war gear and horses by giving them to soldiers. Horses that die count too.",
	"{good} left over in all": "Produced - consumed since the game began. What the town started with, and what was brought in or taken out, isn't in it.",

	#how the towns are doing
	"Who is hungry": "The jobs of the people who went hungry last season, the one with most hungry people first. Click the row to see what share of each job that is.",
	"Health": "What stands out. Hungry: at least %d%% went hungry last season. Short of tools: fewer than %d%% of the farmers and miners have a plow or pick. Getting richer or poorer: people have at least %d%% more or fewer coins than %d seasons ago. Steady: none of these." % [
			EconomyReport.HUNGRY_SHARE * 100, EconomyReport.FEW_TOOLS * 100, EconomyReport.MONEY_CHANGE * 100, WorldView.SEASONS_TO_COMPARE],
	"Coins each": "Coins the people have, divided by the number of people. The lord's coffers aren't in it.",
	"Coins change": "How much Coins each changed in the last %d seasons, or since the first season if the game is younger. The prices show the same in brackets." % WorldView.SEASONS_TO_COMPARE,
	"Earned each": "Coins people made last season, before tax, divided by the number of people: what their own goods sold for, a merchant's profit, or a soldier's wage.",
	"Best paid": "The job whose people earned the most last season, on average. More people should move into it over time, if there is room.",
	"With tools": "The share of the farmers and miners who have a plow or pick. With one they produce {tool_boost} times as much.",

	#the lord's equipment
	"Plows": "Plows the lord owns. He takes equipment from people who don't pay their loan.",
	"Owned": "How many you own. You take equipment from people who don't pay their loan. It doesn't wear while you have it.",
	"Life left": "How good they are on average: 100% is as good as new. A new plow or pick lasts {tool_seasons} seasons of work, and a new cart {cart_regions} regions.",
	"New ones": "What a new plow or pick last cost at the market in your city, and the {cart_iron} iron for a cart. Nobody pays you more than that for one as good as new, unless there was none to be had.",
	"Price as new": "What you ask for one that is as good as new. Worn ones cost less: one with half its life left costs half. At 0, you keep them. People buy if they have none, are in your city, can pay, and it costs no more than a new one at the market or than it should earn them. Others of your people walk to your city for it, which takes a season without work. They can use a loan. The coins count as Trade.",

	#loans
	"For loans": "The most coins the lord lends out in a season, as far as they are in his coffers after the wages. It stays until he changes it. Farmers borrow for a plow if they have none, can't afford it, and either one was for sale last season or the lord sells one himself. A loan is {loan_margin} times what the cheaper of the two costs, minus their own spare coins, but at least {smallest_loan}. They only ask if they expect to be better off after tax and after paying everything back, going by the tax they paid last. They have to be in the lord's city to get it: villagers walk there, which takes a season without work, if they would get a loan at what he lends now. They can spend it on nothing else.",
	"Loan rate": "Interest charged each season on what is still owed. It is set once a season by how many people want a loan: each has a highest rate, at which the payments would be all that the loan should earn them after tax, and never above {top_loan_rate%}. Those who would pay most get theirs first. The rate for all of them is the highest one that the first person turned away would have paid. If there is just enough for everybody, it is the highest one that the last of them would pay, and it falls as more coins are left over: to half of that when there are twice as many as people want. A loan keeps its rate until the end.",
	"Elsewhere": "Your people who want a loan too, but won't be in your city next season. They set out once there are enough coins for them, and arrive a season later.",
	"Asked": "People who were in the lord's city last season and wanted a loan.",
	"Given": "People who got a loan last season.",
	"Running": "Loans that are being paid back, or whose borrower is still looking for a plow.",
	"Behind": "Running loans whose last payment wasn't made in full.",
	"Owed": "Coins that still have to be paid, with the interest charged so far.",
	"Lent in all": "Coins lent since the game began, without what was given back unspent.",
	"Repaid in all": "Coins paid back since the game began, without the interest.",
	"Interest in all": "Coins of interest paid since the game began. Lending is worth it for the lord if this is more than Lost in all.",
	"Lost in all": "Coins lent that will never come back, because the borrower defaulted. Interest they didn't pay isn't in it.",
	"Defaults in all": "Loans given up on since the game began. That happens after {loan_patience} payments in a row that weren't made in full. The borrower loses the plow the loan bought to the lord, and gets no new loan for {loan_ban} seasons.",
	"Taken in all": "Plows taken from people who defaulted, since the game began. Nothing is taken if what the loan bought wore out, even if they paid for another one themselves.",
	"Loan for": "The equipment the loan was asked for.",
	"Status": "Looking for a tool: has the coins, but not the plow yet. Nothing is due until then. After {loan_patience} seasons the coins go back. Paying: made the last payment in full. Behind: didn't. Paid off, defaulted, or gave it back (all of it, unspent): stays on this list for {loan_memory} seasons.",
	"Since": "The season the loan was given in.",
	"Borrowed": "Coins borrowed. What is left once they have the plow goes back at once and isn't counted.",
	"Payment": "Coins due each season, always the same, so that loan and interest are paid off in {loan_seasons} seasons. The first is due the season after they get their plow. It is taken after tax.",
	"Arrears": "Coins that were due before and weren't paid. They are added to the next payment.",
	"Missed": "Payments in a row that weren't made in full. At {loan_patience}, the lord gives up on the loan.",
	"Paid so far": "Coins paid on this loan, with interest.",
	"Unspent": "Borrowed coins still waiting for a plow to buy. They can't be spent on anything else.",

	#persons
	"Person": "A number that tells people apart.",
	"Home": "The town where they live, and whose lord they pay tax to.",
	"Job": "What they do now. Each season somebody without work, or with a chance of {reconsider_chance%} anybody else, takes the job that should bring in the most coins over {planning_seasons} seasons, counting training and equipment. A merchant sells his cargo before he changes.",
	"Works at": "The kind of land they work, within {reach} regions of home. Pasture or forest means they are turning it into a field, into a mine if they are miners, or into horse pasture if they are breeders. Farmers with a horse also work a second place.[loans] Somebody who is in another town for a loan or to buy equipment from the lord doesn't work that season.[/loans] For a merchant: the town he is in, and the one he goes to next. For a soldier: the region he guards.",
	"Cargo": "Goods a merchant carries to sell, of as many kinds as fit. Every unit takes the same room. A load is up to {cart_load} units × skill, which counts from {untrained_output%} at 0% trading skill to 100%, and only as much as he can pay for. Each horse pulls one more cart with as much, up to {merchant_horses} horses. He fills them for one town, with the goods that earn most for their room first (or for their price, if his coins are short), and shares what is for sale here and wanted there with the others loading for it. If grain is among them, {meal} of it comes before the rest: when he is short of a meal, he eats from his cargo.",
	"Coins": "Their own money. Goes up by what they sell and by soldiers' wages, and down by what they buy and by tax. Everybody starts with {starting_coins}.",
	"Earned": "Coins made last season, before tax: what their own goods sold for. For a merchant's cargo: the sale, minus the tariff and what he paid for the goods. Buying food or iron isn't taken off, and soldiers' wages aren't in it: they aren't taxed.",
	"Farming": "Skill at farming. A season of doing it teaches {skill_gain%} of what is left to learn up to 100%, lessons teach more, see Teachers,, and a season without takes off {skill_loss%}.\nA farmer grows {grain_yield} grain × skill × effort a season, × {tool_boost} with equipment, × {rich_boost} on a high quality field and {mid_boost} on a mid quality one. Skill counts from {untrained_output%} at 0% to 100%, and effort from {unhappy_work%} at 0% sentiment to 100%.",
	"Mining": "Skill at mining. A season of doing it teaches {skill_gain%} of what is left to learn up to 100%, lessons teach more, see Teachers,, and a season without takes off {skill_loss%}.\nA miner digs {iron_yield} iron × skill × effort a season, × {tool_boost} with equipment, × {rich_boost} on high quality land. Skill counts from {untrained_output%} at 0% to 100%, and effort from {unhappy_work%} at 0% sentiment to 100%.",
	"Trading": "Skill at hauling goods. A season as a merchant with a cart teaches {skill_gain%} of what is left to learn up to 100%, lessons teach more, see Teachers,, and any other season takes off {skill_loss%}. The load is {cart_load} units × skill, which counts from {untrained_output%} at 0% to 100%.",
	"Smithing": "Skill at making plows, picks and war gear. A season of doing it teaches {skill_gain%} of what is left to learn up to 100%, lessons teach more, see Teachers,, and a season without takes off {skill_loss%}.\nA smith makes {smith_yield} things × skill × effort a season, × {tool_boost} with a hammer. He does so in {market_rounds} parts, one after each market, as far as he could buy iron and expects to sell: {tool_iron} iron for a plow or pick, {gear_iron} for a set of war gear. Skill counts from {untrained_output%} at 0% to 100%, and effort from {unhappy_work%} at 0% sentiment to 100%.",
	"Soldiering": "Skill at fighting. A season as a soldier teaches {skill_gain%} of what is left to learn up to 100%, lessons teach more, see Teachers,, and a season without takes off {skill_loss%}. See Strength for what it does.",
	"War gear": "Sets of war gear a smith has made and not sold yet.",
	"Breeding": "Skill at breeding horses. A season of doing it teaches {skill_gain%} of what is left to learn, and a season without takes off {skill_loss%}.\nWith two horses or more, every season brings {foals} foals × skill × effort for each, up to {paddock_horses} horses. Skill counts from {untrained_output%} at 0% to 100%. With fewer than two, a breeder catches a wild one instead.",
	"Spare plows": "Plows they have for sale: what a smith made, or an old one of somebody who doesn't farm any more. A worn one counts by the life it has left, so 0.5 is a half worn plow. Farmers may be saving up parts of one until the season ends.",
	"Spare picks": "Picks they have for sale: what a smith made, or an old one of somebody who doesn't mine any more. A worn one counts by the life it has left, so 0.5 is a half worn pick.",
	"Hammer life": "Seasons of smithing left before the hammer is worn out. A new one lasts {tool_seasons}, and is made from {tool_iron} iron as soon as a smith without one has that much.",
	"War gear life": "Seasons left before a soldier's war gear is worn out. A new set lasts {gear_seasons}. It wears in peace too.",
	"Plow life": "Seasons of farming left before the plow is worn out. A new one lasts {tool_seasons}. It only wears while they farm a field. Farmers buy one at the market when they have none, and people who stop farming put theirs up for sale.",
	"Pick life": "Seasons of mining left before the pick is worn out. A new one lasts {tool_seasons}. It only wears while they mine. Miners buy one at the market when they have none, and people who stop mining put theirs up for sale.",
	"Cart life": "Regions the cart can still cross. A new one lasts {cart_regions}, and is made from {cart_iron} iron as soon as a merchant without one has that much. A trip wears it by the regions between the towns, where a diagonal step counts as 1.4, rounded to whole regions. One with a road that way counts only {road_wear%}. Every horse's cart wears too, so with one horse it counts twice.",
	"Hunger": "The share of last season's meal ({meal} grain) that was missing. 0% means they ate enough.",

	#merchants
	"Now in": "The town the merchant is in, or the one he left if he is on the road. In a town, he buys and sells everything there, his own food too.",
	"Next": "Where he is going, by the prices at the last markets. There are {market_rounds} markets a season, and he covers {regions_per_round} regions between two of them, where a diagonal step counts as 1.4. With a cargo, he goes where it earns most for the time it takes, after the tariff and cart wear. If he can earn more for his time by loading more in another town first, he goes there. With an empty cart, he goes where the best cargo to buy does, getting there included, or stays if none pays. If the best cargo is where he is, but he was too poor for any of it or nobody sold, he stays to try again. Without a cart, he walks to the town with the cheapest iron for sale that he can pay for[loans], or to his lord's city if he can get a loan or buy a cart there[/loans].",
	"Bought in": "The towns where he bought the cargo. Whose land that is decides whether a tariff is due.",
	"Paid each": "Coins he paid for a unit of each kind of cargo, in the same order.",

	#trade between towns
	"From": "The town where merchants bought the goods.",
	"To": "The town where they sold them, or are taking them. The same as From if they gave up on selling them elsewhere.",
	"Good": "What was traded. Each good has its own row.",
	"Sold": "Units merchants sold on this route last season. What a town's own people sell each other isn't in it.",
	"For coins": "What the buyers paid last season for the units sold on this route: units × price.",
	"Profit": "What merchants kept of last season's sales on this route: coins paid - tariff - what the goods had cost them. Cart wear and tax aren't taken off.",
	"On the way": "Units being hauled along this route now, to be offered when they arrive.",
	"Sold in all": "Units merchants have sold on this route since the game began.",
	"Coins in all": "What the buyers have paid on this route since the game began.",
	"Profit in all": "What merchants have kept on this route since the game began: coins paid - tariffs - what the goods had cost them. Cart wear and tax aren't taken off.",

	#war
	"Soldiers wanted": "How many soldiers the lord keeps. People volunteer one by one while the wage of their town beats what they would earn otherwise. While places are left, those in the best paid towns choose first. New ones start out in their own town. If you want fewer than you have, choose in which regions you stop paying them. The weakest there go home at once and give their war gear back.",
	"Wage": "Coins for each soldier every season, paid from the coffers at its start, before taxes come in. Each town can have its own, which goes to the soldiers who come from there, wherever they stand. The one for everywhere sets them all to the same. It can't be higher than the coffers ÷ soldiers wanted, rounded down to half a coin. If the coffers hold too little for that when a season ends, higher wages fall to it, and stay there until you raise them.",
	"Wages": "Coins the lord pays his soldiers every season, added up: each gets the wage of the town they come from.",
	"Geared": "Soldiers with war gear. Each season the lord's store gives a set to those without, the best trained first. A set lasts {gear_seasons} seasons.",
	"Mounted": "Soldiers on horses from the lord's store. Each season it gives one to those on foot, the best trained first. They get {horse_march} times as far in a season and count × {horse_boost} in battle, wherever it is. If a march is too far on foot, only they go. They give the horse back when they leave, and in a battle as large a part of the horses falls as of the soldiers. Each eats {horse_meal} grain a season, which its rider buys.",
	"Strength": "What soldiers count for in battle, added up. Each: {untrained_output} without any skill at soldiering, up to 1 at 100%, × {gear_boost} with war gear, × {horse_boost} on a horse. Whoever defends his lord's region gets × {defender_boost} on top, which isn't in this number.",
	"Hungry soldiers": "Soldiers here who missed a meal last season, or a part of one. Somebody who missed a whole one has a chance of {desertion%} to desert that season, and in proportion for a part. Deserters go home to look for other work, keep their war gear to sell it, and no lord takes them back for {desertion_ban} seasons.",
	"Camp market": "Where soldiers stand in a region without a town, they start a camp with a market of its own. Only grain is traded there. Merchants bring it when that pays, which is once the soldiers have coins: they live on the wage and what they saved. It closes when the last soldier leaves.",
	"Guards": "Soldiers standing in this region. They defend it. In a season they can march to one of the four regions that share a side with it, but not around a corner. Roads take them further, and horses {horse_march} times as far. Without any, an enemy with {fewest_to_take} soldiers can take it without a fight.",
	"Region": "Where the battle was. A region without a town goes by its column and row on the map.",
	"Side": "The lord who rules the region defends it, and all others attack. If several attack, they fight each other first, and the winner's survivors then fight the defenders.",
	"Soldiers sent": "Soldiers this lord had in the battle when it began.",
	"Battle strength": "Their strength added up, × {defender_boost} for the defender. The largest wins. In a tie the defender wins, and between attackers nobody does.",
	"Fell": "Soldiers who died: the strength of all the others in the battle × {deadliness}, rounded. Who falls is chance. What they had goes to the others in their home town, and their war gear is lost.",
	"Outcome": "What the winner did. Taking a region needs at least {fewest_to_take} soldiers left. Raiders and beaten attackers go back where they came from, and beaten defenders of a region that was taken go to their lord's city.",
	"Destroyed": "What raiders destroyed: each soldier left after the battle turns one field into pasture, or destroys the equipment and stores of somebody who lives in the region.",

	#regions
	"Ruled by": "The lord this region belongs to. His people can work its land, if they live within {reach} regions of it.",
	"Field": "Location points where grain grows. {field_workers} people can work each. New ones come from clearing pasture or forest, or a mine nobody works. A field nobody works for {fallow_seasons} seasons turns back into pasture.",
	"Pasture": "Location points that produce nothing. When the fields in reach are full, people can turn one into field with {pasture_effort} seasons of one person's work. A mine takes {mine_effort} times as much.",
	"Forest": "Location points that produce nothing. When the fields and pastures in reach are full, people can turn one into field with {forest_effort} seasons of one person's work. A mine takes {mine_effort} times as much.",
	"Mine": "Location points where iron is dug. {mine_workers} people can work each. Mines never run out, but one nobody works for {fallow_seasons} seasons turns back into pasture. When the mines in reach are full, people dig a new one in pasture, forest or a field nobody works, if mining there should bring in more over the next {planning_seasons} seasons than any other job, the seasons of digging included. They go by what iron usually costs, and expect it to get cheaper the more of the lord's people are digging already.",
	"Built Up": "Location points covered by buildings: {city_points} for a city, {village_points} for a village. Nobody works on them.",
	"Mid Quality Field": "Fields where every farmer grows {mid_boost} times as much. {field_workers} people can work each, and they are taken before ordinary fields. They never turn back into pasture by themselves. Builders make them from ordinary fields, and can make them high quality.",
	"High Quality Field": "Fields where every farmer grows {rich_boost} times as much. {field_workers} people can work each, and they are taken before other fields. They never turn back into pasture by themselves. Builders make them.",
	"High Quality Mine": "Mines where every miner digs {rich_boost} times as much. {mine_workers} people can work each, and they are taken before other mines. They never turn back into pasture by themselves. Builders make them.",
	"Desert": "Location points that nobody can use. They produce nothing and can't be turned into field. There are none unless they were put there in the map editor.",
	"Horse Pasture": "Where a breeder keeps horses, up to {paddock_horses} on each. One person works each. Breeders make them from pasture, from a field they work alone, or from land nobody works, and may do so on protected land, except where a wild herd lives. One nobody works for {fallow_seasons} seasons turns back into pasture.",
	"Wild horses": "Horses nobody has caught yet, shown as a white dot on the map. Every lord starts with {herds} herds of {herd_size} in his land. Breeders with fewer than two horses catch one a season, within {reach} regions of home. A herd with a pair left grows again, by one horse in {herd_growth%} of the seasons, up to {herd_size}. It is gone for good if its land is turned into something else, so it starts on protected land.",
	"Protected land": "Nobody makes a field or mine on it, or works one there, so wild horses stay and breeders keep their pasture. Those who work a field there have to leave at the end of the season, and it turns back into pasture like any field nobody works. Property tax is only paid for land somebody works. Protecting it costs nothing, but leaves less land for food.",
	"Fencing": "Work done so far on turning these points into horse pasture, counted like Clearing. It takes {paddock_effort%} as much. The work is lost if somebody starts on something else there.",
	"Workers": "People working these points this season, wherever they live. A field holds at most {field_workers}, a mine {mine_workers}.",
	"Clearing": "Work done so far on turning these points into field. Each worker adds from {unhappy_work%} of a season at 0% sentiment to a whole one at 100%. A pasture point takes {pasture_effort} and a forest point {forest_effort}. The work is lost if somebody starts on a mine there instead.",
	"Digging": "Work done so far on turning these points into mine, counted like Clearing. It takes {mine_effort} times as much. The work is lost if somebody starts on a field there instead.",
}


##The explanation of a stat, or nothing if there is none by that name. (Every game uses the default settings. If that changes, the view has to
##bring the settings along.)
static func explain(stat : String, settings : GameSettings = GameSettings.new()) -> String:
	if _TEXTS.has(stat):
		return _fill_in(_TEXTS[stat], settings)
	for good_name in Goods.NAMES:
		var general : String = stat.replacen(good_name, _GOOD)
		if general != stat and _TEXTS.has(general):
			return _fill_in(_TEXTS[general].replace(_GOOD, good_name), settings)
	return ""


static func _fill_in(text : String, settings : GameSettings) -> String:
	text = RegEx.create_from_string(_LOANS).sub(text, "$1" if settings.loans_on else "", true)
	for property in settings.get_script().get_script_property_list():
		var value : Variant = settings.get(property.name)
		if value is float or value is int:
			text = text.replace("{%s}" % property.name, _number(value)).replace("{%s%%}" % property.name, _number(value * 100.0) + "%")
	return _wrap(text)


static func _number(value : float) -> String:
	return String.num(value, 2).trim_suffix(".0")


static func _wrap(text : String) -> String: #tooltips don't do it themselves
	var lines : PackedStringArray = []
	for paragraph in text.split("\n"):
		var line : String = ""
		for word in paragraph.split(" "):
			if line != "" and line.length() + word.length() >= LINE_LENGTH:
				lines.append(line)
				line = word
			else:
				line += word if line == "" else " " + word
		lines.append(line)
	return "\n".join(lines)
