/***
* Name: SiFlo
* Author: franck sfiligoï taillandier
* Description: ABm 
* Tags: Tag1, Tag2, TagN
***/
model FloodCiotat

//***********************************************************************************************************
//***************************  GLOBAL **********************************************************************
//***********************************************************************************************************
global {

//***************************  VARIABLES **********************************************************************

	file mnt_file <- grid_file("../includes/LCred4.asc");
	file my_data_flood_file <- csv_file("../includes/data_flood2.csv", ",");
	file my_data_rain_file <- csv_file("../includes/data_rain.csv", ",");
	shape_file buildings_shape_file <- shape_file("../includes/city_environment/buildings.shp");
	shape_file roads_shape_file <- shape_file("../includes/city_environment/roads.shp");
	shape_file waterways_shape_file <- shape_file("../includes/city_environment/waterways.shp");
	shape_file population_shape_file <- shape_file("../includes/city_environment/population.shp");
	
	geometry shape <- envelope(mnt_file);
	map<list<int>,	graph> road_network_custom;
	map<road, float> current_weights;
	river river_origin;
	river river_ending;
	float initial_water_level;
	int increment;
	matrix data_flood;
	matrix data_rain; 
	list<building> obstacles;
	float obstacle_height <- 0.0;
	float ratio_received_water;
	float cell_area;
	int nb_people_begin;

	float max_vulnerability_building_decrease <- 0.6;
	float max_impermeability_building_increase <- 0.2;
	bool display_river <- true;
	bool display_water <- false;
	float max_distance_to_river <-300#m;
	float time_step <-  60#s;  
		
	float water_height_perception <- 15 #cm;
	float water_height_danger_inside_energy_on <- 20 #cm;
	float water_height_problem <- 5 #cm;
	float water_height_danger_inside_energy_off <- 50 #cm;
	//float water_height_danger_car <- 30 #cm;
	//float water_height_danger_pied <- 50 #cm;
	
	float river_broad_maint <- 2 #m;
	float river_depth_maint<- 2 #m;
	float canal_deb_init <- 0.4;
	float canal_deb_maint <- 0.8;
	
	float max_speed <- 3 #m/#s;
	int repeat_time;
	
	int injuried_people_inside;
	int injuried_people_outside;
		
	bool display_grid <- false parameter: true;
	bool end_simul<-false;
	int leaving_people <- 0;
	int dead_people_inside <- 0;
	int dead_people_outside <- 0;
	
	list<cell> active_cells;
	list<cell> escape_cells;
	
	float strength_information_decrement <- 0.1;
	
	list<road> safe_roads ;
	
	float cumul_water_enter;
			
	
	float fear_contagion_distance <- 2.0 #m;

	float flooded_road_percep_distance <- 20#m;
	
	float threshold_fear_intensity <- 0.8;
	float life_at_stake_water_here <- 10^(-7)/#mn * step;
	float life_at_stake_water_at_my_door <- 10^(-6)/#mn * step;
	float life_at_stake_house_flooded <- 10^(-5)/#mn * step;
	float coeff_life_at_stake_water_increase <- 0.03*#mn * step;
	
	int max_number_to_inform <- 10;
	
	string scenario <- "S1" among: ["S1","S2","S3","S4"];
	string type_explo <- "normal" among: ["normal", "stochasticity"];
	bool rain<-false;
	bool water_input<-true;
	float rain_intensity_test<-50 #mm;
	float water_input_test<-6.0;

	
	map<people,string> injured_how;
	map<people,string> dead_how;
 

//***************************  PREDICAT et EMOTIONS  ********************************************************
	//beliefs*******************************************************
	
	predicate life_at_stake <- new_predicate("life is at stake");
	predicate life_not_at_stake <- new_predicate("life is at stake", false);
	predicate house_flooded <- new_predicate("house_flooded");
	predicate water_at_my_door <- new_predicate("water_at_my_door");
	predicate evacuation_is_possible <- new_predicate("evacuation_is_possible");
	predicate property_protected <- new_predicate("property_protected");
	predicate property_impermeable <- new_predicate("property_impermeable");
	//predicate want_to_inform <- new_predicate("want_to_inform");
	//predicate want_to_have_information <- new_predicate("want_to_have_information");
	predicate water_is_here <- new_predicate("water_is_here");
	predicate water_is_coming <- new_predicate("water_is_coming");
	predicate need_to_go_outside <- new_predicate("need_to_go_outside");
	predicate someone_to_help <- new_predicate("someone_to_help");
	predicate vulnerable_properties <- new_predicate("vulnerable_properties");
	predicate vulnerable_car <- new_predicate("vulnerable_car");
	predicate vulnerable_building <- new_predicate("vulnerable_building");
	predicate energy_is_on <- new_predicate("energy_is_on");
	predicate energy_is_dangerous <- new_predicate("energy_is_dangerous");
	predicate crisis_event <- new_predicate("crisis_event");

	//intention
	predicate drain_off <- new_predicate("drain_off");
	predicate evacuate <- new_predicate("evacuate");
	predicate inform <- new_predicate("inform");
	predicate outside <- new_predicate("outside");
	predicate upstairs <- new_predicate("upstairs");
	predicate inquire <- new_predicate("inquire");
	predicate protect_car <- new_predicate("protect_car");
	predicate protect_properties <- new_predicate("protect_properties");
	predicate turn_off <- new_predicate("turn_off");
	predicate protect <- new_predicate("protect");
	predicate weather_strip <- new_predicate("weather_strip");
	predicate wait <- new_predicate("wait");
	predicate apply_instructions <- new_predicate("apply_instructions");
	predicate do_nothing <- new_predicate("do_nothing");
	
	int nb_waiting update: length(people);
	int nb_drain_off update: 0;
	int nb_evacuate update: 0;
	int nb_inform update: 0;
	int nb_outside update: 0;
	int nb_upstairs update: 0;
	int nb_inquire update: 0;
	int nb_protect_car update: 0;
	int nb_protect_properties update: 0;
	int nb_turn_off update: 0;
	int nb_weather_strip update: 0;
	
	list<road> not_usable_roads update: [];
	
	//emotion
	emotion fear <- new_emotion("fear");
	//***************************  INIT **********************************************************************
	init {
		step <-  time_step; 
		ratio_received_water <- 1.0;
		create building from: buildings_shape_file {
			if not (self overlaps world) {
				do die;
			}

		}

		create institution;
	
		do load_parameters;
						
				
		create river from: waterways_shape_file {
			if not (self overlaps world) {
				do die;
			}
			ask institution {
				ask river {
					river_broad <- 0.1+rnd(0.9) #m;  
					river_depth <- 0.1+rnd(0.9) #m;
		//				river_broad <- 0.1 #m;  
		//			river_depth <- 0.1 #m;
		
	
					}
				if river_maintenance {
					ask river {
						river_broad <- river_broad_maint;
						river_depth <- river_depth_maint;}
				}
			ask canal {
				coeff_enter_canal<-canal_deb_init;
			}
			
				if canal_maintenance {
					ask canal {
					coeff_enter_canal<-canal_deb_maint;
				}
			
			}
			}
			
			
			
			my_cells <- cell overlapping self;
			ask my_cells {
				add myself to: my_rivers;
				
			}

		}

		create road from: clean_network(roads_shape_file.contents,0.0, true, true) {
			if not (self overlaps world) {
				do die;
			}

		}


		data_flood <- matrix(my_data_flood_file);
		data_rain <- matrix(my_data_rain_file);
		river_origin <- (river with_min_of (each.location.x));
		river_ending <- (river with_max_of (each.location.x));
		ask river {
			altitude <- (my_cells mean_of (each.grid_value));
			my_location <- location + point(0, 0, altitude + 1 #m);
			cell_origin <- (my_cells with_max_of (each.grid_value));
			cell_destination <- (my_cells with_min_of (each.grid_value));
			river_length <- shape.perimeter;
			ask my_cells {
				water_height <- myself.river_height;
				is_river <- true;
			}

		}

		ask building {
			my_cells <- cell overlapping self;
			ask my_cells {
				add myself to: my_buildings;
				myself.my_neighbour_cells <- (myself.my_neighbour_cells + neighbors);

			}

			my_neighbour_cells <- remove_duplicates(my_neighbour_cells);
			altitude <- (my_cells mean_of (each.grid_value));
			my_location <- location + point(0, 0, altitude + 1 #m);
		}

		ask road {
			my_cells <- cell overlapping self;
		}

		ask cell {
			if grid_value < 0 {
				is_sea <- true;
			}
			cell_area<-shape.area;
			slope<-max([0,(altitude-(neighbors min_of(each.altitude)))/sqrt(cell_area)]);

			 
			
			my_buildings <- remove_duplicates(my_buildings);
			escape_cell <- false;
			if grid_x < 10 {
				escape_cell <- true;
			}

			ask neighbors {
				delta_alt_neigh[myself] <- myself.altitude-self.altitude;
			}		 
			
		}

		escape_cells <- cell where each.escape_cell;
		ask river_ending {
			create canal {
				self.canal_cell_origin <- myself.cell_destination;
				self.canal_cell_destination<-(cell where each.is_sea) closest_to  myself.cell_destination;
				shape <- polyline([canal_cell_origin.location, canal_cell_destination.location]);
				my_cells <- cell overlapping self;
				ask my_cells {
					is_canal <- true;
					if (self=myself.canal_cell_origin) {
						is_canal_origin<-true;
					}
					
				}

			}

		}

		geometry rivers <- union(river collect each.shape);
		geometry canals <- union(canal collect each.shape);
		using topology(world) {
			active_cells <- cell where (((each.location distance_to rivers) <= max_distance_to_river));
			active_cells <- active_cells + cell where (((each.location distance_to canals) <= max_distance_to_river));
			ask active_cells {
				is_active <- true;
			}

		}
		safe_roads <- road where empty(active_cells overlapping each);
		ask building where ((each distance_to rivers) > max_distance_to_river and (each distance_to canals) > max_distance_to_river) {
			do die;
		}
		
		//ask road where ((each distance_to rivers) > max_distance_to_river) {do die;}
		road_network_custom[list<int>([])] <- (as_edge_graph(road) use_cache false) with_optimizer_type "NBAStar";
		current_weights <- road as_map (each::each.shape.perimeter);

			create people from: population_shape_file; 
		
	ask people {
			know_rules <- flip(one_of(institution).DICRIM_information);
			do add_desire(life_not_at_stake, 1.0);
			do add_desire(do_nothing, strength_do_nothing);
			//values from Schmitt, D. P., Allik, J., McCrae, R. R., & Benet-Martínez, V. (2007). The geographic distribution of Big Five personality traits: Patterns and profiles of human self-description across 56 nations. Journal of cross-cultural psychology, 38(2), 173-212.
			extroversion <- max(0.0,min(1.0,gauss(45.44,8.77) / 100.0));
			agreeableness <- max(0.0,min(gauss(46.64,8.19) / 100.0));
			conscientiousness <- max(0.0,min(gauss(49.26,10.23) / 100.0));
			neurotism <- max(0.0,min(gauss(52.29,9.34) / 100.0));
			openness <- max(0.0,min(gauss(48.09,9.52) / 100.0));
			obedience_init <- sqrt((agreeableness + conscientiousness) /2.0);
			obedience <- obedience_init - 0.1;
			friends_to_inform_to_select <- round(max_number_to_inform * extroversion);
			list<building> bds <- building overlapping self;
			if empty(bds) {
				do die;
			} else {
				my_building <- first(bds);
				location <- location + {0, 0, my_building.bd_height};
				float proba_info<-one_of(institution).flood_informed_people;
				if flip(proba_info) {
					do add_belief(water_is_coming);
				}

				//water_height_danger <- my_building.bd_height - 1.5 #m;
			}

			current_stair <- rnd(my_building.nb_stairs);
			have_car <- false;
			if flip(0.8) {
				have_car <- true;
				create car {
					my_owner <- myself;
					myself.my_car <- self;
					location <- myself.location;
					float dist <- 100 #m;
					list<road> roads_neigh <- (road at_distance dist);
					loop while: empty(roads_neigh) {
						dist <- dist + 50;
						roads_neigh <- (road at_distance dist);
					}

					road a_road <- roads_neigh[rnd_choice(roads_neigh collect each.shape.perimeter)];
					location <- any_location_in(a_road);
					
					my_owner.heading <- first(a_road.shape.points) towards last(a_road.shape.points);
				}
				if (cell(my_car.location) in active_cells) {
					do add_belief(vulnerable_car);
				}

			} else {
				strength_protect_car <- 0.0;
			}
			
			if flip(0.3) {
				do add_belief(energy_is_dangerous);
			}
			do add_belief(crisis_event);
			do add_belief(energy_is_on);
			do add_belief(evacuation_is_possible);
		
		} 
		nb_waiting <- length(people);
 		nb_people_begin<- length(people);
		
		ask people {
			friends_to_inform <- round(max_number_to_inform * extroversion) among ((people - self) where (each.friends_to_inform_to_select > 0));
			loop f over: friends_to_inform {
				float appreciation <- rnd(0.0,1.0);
				float solidarity <- rnd(0.0,1.0);
				social_link relation <- new_social_link(f, appreciation, 0.0, solidarity, 0.0);
				do add_social_link(relation );
				ask f {
					friends_to_inform_to_select <- friends_to_inform_to_select - 1;
					do add_social_link(new_social_link(myself,rnd(0.0, 1.0), 0.0, rnd(0.0, 1.0),0.0));
				}
			}
		} 
		
		ask cell where each.is_river{
				river_broad<-my_rivers max_of(each.river_broad);
				river_depth<-my_rivers max_of(each.river_depth);
		}
		
	repeat_time<-round(max_speed *step/sqrt(cell_area));
	//ask people {do die;}		
	}
	
	//***************************  FIN INIT     **********************************************************************

//************************************* SCENARIOS ************************************************************************
	action load_parameters {
		switch scenario {
			match "S1" {
				//scenario 1
				ask institution {
					DICRIM_information<-0.1;
					canal_maintenance<-false;
					river_maintenance<-false;
				}
			}
			match "S2" {
				//scenario 2
				ask institution {
					DICRIM_information<-1.0;
					canal_maintenance<-false;
					river_maintenance<-false;
				}
			}
			match "S3" {
				//scenario 3
				ask institution {
					DICRIM_information<-0.1;
					canal_maintenance<-true;
					river_maintenance<-true;
				}
			}
			match "S4" {
				//scenario 4
				ask institution {
					DICRIM_information<-1.0;
					canal_maintenance<-true;
					river_maintenance<-true;
				}
			}
		}
	
	
	
		
	
	}
	//***************************  REFLEX GLOBAL **********************************************************************
	
	
	reflex garbage_collector when: every(30 #mn) {
		ask experiment {do compact_memory;}
	}
	
	reflex update_flood when: every(#hour) {
		int flooded_building<-length(building where (each.serious_flood));
		float average_building_state<-mean(building collect each.state);
		
		
		int flooded_car<-length(car where (each.domaged));
		float proba_know_rules<-one_of(institution).DICRIM_information;
		float river_broad<-one_of(river).river_broad;
		float river_depth<-one_of(river).river_depth;
		float coeff_enter_canal<-one_of(canal).coeff_enter_canal;
		
		
		string 	results <- ""+ 
		int(self)+"," + seed+","+scenario+","+ proba_know_rules + ","+river_broad+","+
		river_depth+","+coeff_enter_canal+","+ cycle + ","+
		leaving_people+"," +injuried_people_inside+","+injuried_people_outside+","+dead_people_inside+","+
		dead_people_outside+"," +flooded_car+"," +flooded_building+","+average_building_state +"," +injured_how.values+ ","+ dead_how.values ;
		
		
		save results to: "results_" + type_explo+ "_" + scenario+".csv" type:text rewrite: false;
		
		if (increment = data_flood.rows) {
	//	if (increment = data_rain.rows) {
			write ("*************************");
			write ("scenario : "+scenario);
			write ("number of people : ") +nb_people_begin;
			write ("number of evacuated people : " +leaving_people);
			write ("number of injuried people inside : " +injuried_people_inside);
			write ("number of injuried people outside : " +injuried_people_outside);
			write ("number of dead people in building: " +dead_people_inside);
			write ("number of dead people outside: " +dead_people_outside);
			write ("number of flooded car : " +flooded_car);
			write ("number of flooded building: " +flooded_building);
			write ("average building state: " +average_building_state);
			write ("injured during which activity: " +injured_how.values);		
			write ("dead during which activity: " +dead_how.values);
			
			end_simul<-true;
		//	do pause;
		}
		increment <- increment + 1;
		
	
	}

	//Reflex to flow the water according to the altitute and the obstacle
	/*reflex flowing when: increment < (data_flood.rows) {
	
	
	 	float debit_water <- float(data_flood[0, increment]);
		initial_water_level <- debit_water / cell_area * ratio_received_water*step/1#h;

		ask river_origin {
			ask cell_origin {
				cumul_water_enter<-cumul_water_enter+initial_water_level;
				water_height <-initial_water_level;
		//		write ("water hauteur : "+water_height);
			}

			ask (active_cells sort_by ((each.water_altitude))) {
				already <- false;
				do flow;
			}

		}
		*/
	reflex flowing when: increment < (data_flood.rows) {
		float t<- machine_time;
	
	
		if rain {
			ask cell {
			 	float rain_intensity <- float(data_rain[0, increment]) #mm;
		//		 rain_intensity <- rain_intensity_test;
				water_height<-water_height+rain_intensity*step/1#h;
	
			}
		
		}
		
		
		if water_input {
			float debit_water <- float(data_flood[0, increment]) #m3/#h;
			initial_water_level <- debit_water *step/cell_area;
			
			ask river_origin {
				ask cell_origin {
					cumul_water_enter<-cumul_water_enter+initial_water_level;
					//water_height <-water_height+water_input_test;
				//	water_height <-water_height+initial_water_level;
					water_volume<-water_volume+debit_water *step;
					do compute_water_altitude;
				}
				
				}
			}
			ask car {
				do define_cell;
			}
			ask building {
				neighbour_water <- false ;
				water_cell <- false;
			}
			ask people where not each.inside {
				my_current_cell <- cell(location);
			}
				
				//loop while:remain_time>0 {
			loop times:repeat_time {
				ask (active_cells sort_by ((each.water_altitude))) {
					already <- false;
					do flow;
				}
				ask building {do update_water;}
				ask car {do update_state;}
				ask road {do update_flood;}
				ask people {do update_danger;}
				
			}
		
		
		float max_wh_bd <- max(building collect each.water_height);
		float max_wh <- max(cell collect each.water_height);
	}

	//Reflex to update the color of the cell
	reflex update_cell_color when: increment < (data_flood.rows) {
//	reflex update_cell_color when: display_river and increment < (data_rain.rows) {	
		ask active_cells {
			do update_color;
		}
	//	write ("hauteur max eau : "+cell max_of(each.water_height));
	//	write ("hauteur max eau riviere : "+cell max_of(each.water_river_height));
	}
	
	

	reflex update_road {
		//road_network <- as_edge_graph(road where each.usable);
	ask cell {
		do update_color;
	}
		current_weights <- road as_map (each::each.shape.perimeter / each.speed_coeff);
	}

}
//***************************  FIN GLOBAL **********************************************************************


//***********************************************************************************************************
//***************************  ROUTE    **********************************************************************
//***********************************************************************************************************
species road {
	rgb color <- #darkslategrey;
	string type;
	int val_water;
	float cell_water_max;
	list<cell> my_cells;
	bool usable <- true;
	float speed_coeff <- 1.0 update:  1.0 / (1 + cell_water_max)  min: 0.01;

	action update_flood {
		cell_water_max <- max(my_cells collect each.water_height);
		usable <- true;
		if cell_water_max > 20 #cm {
			usable <- false;
			not_usable_roads << self;
		}

		val_water <- max([0, min([255, int(255 * (1 - (cell_water_max / 3.0)))])]);
		color <- rgb([255, val_water, 0]);
	}

	aspect default {
		draw shape color: color;
	}

}

//***********************************************************************************************************
//***************************  RIVER    **********************************************************************
//***********************************************************************************************************
species river {
	rgb color <- #blue;
	string type;
	cell cell_origin;
	cell cell_destination;
	list<cell> my_cells;
	float river_height <- 0 #m;
	float altitude;
	point my_location;
	float river_length;
	
	float river_broad;
	float river_depth;

	aspect default {
		draw shape color: color;
	}

}

//***********************************************************************************************************
//***************************  CANAL **********************************************************************
//***********************************************************************************************************
species canal {
	list<cell> my_cells;
	float depth;
	cell canal_cell_origin;
	cell canal_cell_destination;
	float coeff_enter_canal;

	aspect default {
		draw shape color: #springgreen;
	}

}

//***********************************************************************************************************
//***************************  BUILDING **********************************************************************
//***********************************************************************************************************
species building {
	string type;
	list<cell> my_cells;
	list<cell> my_neighbour_cells;
	float altitude;
	float impermeability_init <- (0.3+rnd(0.5)) ; //1: impermeable, 0:prend toute l'eau
	float max_impermeability <- impermeability_init + max_impermeability_building_increase max: 1.0;
	float impermeability <- impermeability_init max: max_impermeability; //1: impermeable, 0:prend toute l'eau
	float water_height <- 0.0;
	float water_evacuation <- 0.5 #m3 / #mn;
	point my_location;
	float bd_height <- rnd(3,10) #m ;
	float state <- 1.0; //entre 0 et 1
	float init_vulnerability <- rnd(1.0);
	float min_vulnerability <- init_vulnerability - max_vulnerability_building_decrease min: 0.0;
	float vulnerability  <- init_vulnerability min: min_vulnerability; //entre 0.1 et 1 (très vulnérable) 
	bool is_water;
	rgb my_color <- #grey;
	bool nrj_on <- true;
	int nb_stairs min: 0 <- round(bd_height / 3.0) - 1; // A vérifier !
	bool serious_flood<-false; 
	float water_level_flooded<-30#cm;
	
	bool neighbour_water <- false ;
	bool water_cell <- false;
	
	action update_water {
		int val_water <- 0;
		float cell_water_max;
		cell_water_max <- max(my_cells collect each.water_height);
		if water_height<cell_water_max {
			water_height <-water_height + (cell_water_max-water_height)* (1 - impermeability);
		}
		else {
			water_height <- max([0,water_height - (water_evacuation / shape.area * step/1#mn)]);
		}
		if (display_water) {
			val_water <- max([0, min([255, int(255 * (1 - (water_height / 1.0#m)))])]);
			my_color <- rgb([255, val_water, val_water]);
		}
		state <- min([state,max([0, state - (water_height / 10#m / (step / (1 #mn))) * vulnerability])]);
		if water_height>water_level_flooded {
			serious_flood<-true;
		}
		if not water_cell {
			water_cell <- cell_water_max > water_height_perception;
		
		}
		if not neighbour_water {
			neighbour_water <- (my_neighbour_cells first_with (each.water_height > water_height_perception)) != nil;
		
		}
		
	}

	aspect default {
		draw shape color: my_color depth: bd_height;
	}

}

//***********************************************************************************************************
//***************************  CAR **********************************************************************
//***********************************************************************************************************
species car {
	people my_owner;
	cell my_cell;
	float state <- 1.0; //1.0 bien à 0: toute cassée
	point my_location;
	rgb my_color <- #green;
	bool domaged<-false;
	float problem_water_height<-(10+rnd(20))#cm;
	bool usable<-true;
	
	init {
		do define_cell;
	}
		
	action define_cell {
		my_cell<-cell(location);
		if my_cell=nil {my_cell<-cell closest_to(self);}
		
	}
	action update_state {
		//state <- max([0, state - (my_cell.water_height-problem_water_height)*step / (1 #mn)]);
		//if (state<0.8) {domaged<-true;}
		//if (state<0.5) {usable<-false;}
		if my_cell.water_height>problem_water_height {domaged<-true;}
		my_color <- #green;
		if domaged {my_color <- #red;}
		
		
		
	}
	aspect default {
	//	draw rectangle(5 #m, 3#m) depth: 4 rotate: my_owner.heading color: my_color ;
		draw rectangle(5 #m, 3#m) depth: 4 color: my_color ;
	}
	
	

}

//***********************************************************************************************************
//***************************  INSTITUTION **********************************************************************
//***********************************************************************************************************
species institution {
	float flood_informed_people <- 0.01;
	float DICRIM_information <- 0.1;
	bool canal_maintenance<-true;
	bool river_maintenance<-true;
	
}

//***********************************************************************************************************
//***************************  DYKE **********************************************************************
//***********************************************************************************************************
species obstacle {
//height of the obstacle
	float height min: 0.0;
	//Color of the obstacle
	rgb color;
	//Pressure of the water
	float water_pressure update: compute_water_pressure();  //from 0 (no pressure) to 1 (max pressure)
	float breaking_probability<-0.001; //we assume that this is the probability of breaking with max pressure for each min
	
	//List of cells concerned
	list<cell> cells_concerned;
	//List of cells in the neighbourhood 
	list<cell> cells_neighbours;

	//Action to compute the water pressure
	float compute_water_pressure {
	//If the obstacle doesn't have height, then there will be no pressure
		if (height = 0.0) {
			return 0.0;
		} else {
		//The level of the water is equals to the maximul level of water in the neighbours cells
			float water_level <- cells_neighbours max_of (each.water_height);
			//Return the water pressure as the minimal value between 1 and the water level divided by the height
			return min([1.0, water_level / height]);
		}

	}

	action compute_height;

	aspect geometry {
		int val <- int(255 * water_pressure);
		color <- rgb(val, 255 - val, 0);
		draw shape color: color depth: height * 5 border: color;
	}

}

//Species dyke which is derivated from obstacle
species dyke parent: obstacle {

	//Action to represent the break of the dyke
	action break {
		do die;
	}

	//Reflex to break the dynamic of the water
	reflex breaking_dynamic {
		float timing <-step/1 #mn;
				loop while:timing>=0 {
					if flip(breaking_probability*water_pressure) {do break;}
					timing<-timing-1;
		}
	}
}

//***********************************************************************************************************
//***************************  PEOPLE   **********************************************************************
//***********************************************************************************************************
species people skills: [moving] control: simple_bdi {
	building my_building;
	car my_car;
	bool have_car;
	int Age;
	string Sexe;
	string iris;
	string Couple;
	string CSP;
	
	int current_stair;
	bool know_rules;
	float health; //entre zero et 1
	point my_location;
	bool in_car <- false;
	bool inside<-true;
	bool injuried_inside<-false;
	bool injuried_outside<-false;
	int friends_to_inform_to_select;
	list<people> friends_to_inform;
	
	float water_height_danger_car <- (10 + rnd(30)) #cm;
	float water_height_danger_pied <- (10 + rnd(90)) #cm;
	
	float my_speed {
		if in_car {
			if my_car.usable {return 30 #km / #h;}
			if !my_car.usable {return 2 #km / #h;}
		} else {
			return 2 #km / #h;
		}

	}

	float fear_level <- 0.0 update: has_emotion(fear) ? get_emotion(fear).intensity : 0.0;
	float strength_drain_off <- rnd(0.5);
	float strength_evacuate <- rnd(0.5);
	float strength_inform <- rnd(-0.5, 0.5);
	float strength_upstairs <- rnd(1.0);
	float strength_inquire <- rnd(-0.5, 0.5);
	float strength_protect_car <- rnd(1.0);
	float strength_protect_properties <- rnd(1.0);
	float strength_protect_turn_off <- rnd(1.0);
	float strength_protect_weather_strip <- rnd(1.0);
	float strength_outside<-rnd(1.0) ;
	float strength_do_nothing <- 0.25 update: 0.25 - fear_level;
	//bool has_belief_car update: bool_vulnerable_car;
	//bool has_desire_car  update: has_desire(protect_car);
	
	float danger_inside <- 0.0; //entre 0 et 1 (1 danger de mort imminente)
	float danger_outside <- 0.0; //entre 0 et 1 (1 danger de mort imminente)
	float proba_evacuation<-0.0;
	float obedience_init;
	point current_target;
	point final_target;
	point random_target;
	building random_building;
	rgb my_color <- #mediumvioletred;
	bool use_emotions_architecture <- true; //we set this built-in variable to true to use the emotional process
	bool use_personality <- true;
	bool return_home <- false;
	
	list<int> known_blocked_roads;
	
	graph current_graph;
	
	float outside_test_period <- rnd(15,30) #mn;
	cell my_current_cell;
	
	float water_level <- 0.0;
	
	float prev_water_inside <- 0.0;
	float prev_water_outside <- 0.0;
	
	
	float max_danger_inside<-0.0;
	float max_danger_outside<-0.0;
		

	//***************************  REFLEX DE PRISE D'INFO (plus rapide que perceive)  ********************************
	reflex inspect_near_water {
		obedience <- obedience_init - 0.2 * abs(0.5 - fear_level);
		if (has_desire(outside)) {
			mental_state out <- get_desire(outside);
			out <- out  set_strength (strength_outside - fear_level);
		}
		bool water_cell_neighbour <- false;
		bool water_cell <- false;
		bool water_building <- false;
		do remove_belief(house_flooded);
		do remove_belief(water_at_my_door);
		danger_inside<-0.0;
		danger_outside<-0.0;
		if inside {
			float whp <- water_height_perception;
			water_cell <- my_building.water_cell;
			
			water_cell_neighbour <- my_building.neighbour_water;
			water_level <- my_building.water_height;
			do increase_life_at_stake(prev_water_inside);
			
			prev_water_inside <- my_building.water_height ;
			if my_building.water_height >= water_height_problem {
				water_building <- true;
				do add_belief(vulnerable_properties);	 
				do add_belief(vulnerable_building);		
			}
			
			
			if water_building {	
				do add_belief(house_flooded);
				do remove_desire(outside);
			}
			if water_cell {	
				do add_belief(water_at_my_door);
				do add_belief(water_is_here);
				do remove_desire(outside);
			} else if water_cell_neighbour {
				do add_belief(water_is_here);
				do remove_desire(outside);
			}
			
		} else if (my_current_cell != nil) {
			water_level <- my_current_cell.water_height;
			do increase_life_at_stake(prev_water_outside);
			prev_water_outside <- my_current_cell.water_height;
		
			
			if (my_current_cell.water_height > water_height_perception) {do add_belief(water_is_here);}
		
		} 
		
	}
	
	action increase_life_at_stake(float prev_water_level) {
		if (water_level >= (prev_water_level + 1 #cm)) {
			do add_uncertainty(life_at_stake, coeff_life_at_stake_water_increase *(water_level -prev_water_level) );
		}
	}
	
	action update_danger {
		if inside {
			if (my_building.water_height >(3*(current_stair+1))) {
					if (my_building.nrj_on) {
						danger_inside <- min([danger_inside,min([1.0, (my_building.water_height - water_height_danger_inside_energy_on)])]); //entre 0 et 1 (1 danger de mort imminente) 
					}else {
						danger_inside <- min([danger_inside,min([1.0, (my_building.water_height - water_height_danger_inside_energy_off)])]); //entre 0 et 1 (1 danger de mort imminente) 
					}
					if danger_inside >0 {
						max_danger_inside <- max(max_danger_inside, danger_inside);
						if not (self in injured_how.keys) {
							injuried_inside<-true;
							injuried_people_inside <- injuried_people_inside+1;
							injured_how[self] <- current_plan;
						}
					}
				}
				
		}else if my_current_cell != nil{
			float wh<-my_current_cell.water_height; 
			if in_car {danger_outside<-max([danger_outside,max([0,min([1.0, (wh-water_height_danger_car)/water_height_danger_car])])]);	}
			else {danger_outside<-max([danger_outside,max([0,min([1.0, (wh-water_height_danger_pied)/water_height_danger_pied])])]);}
			if danger_outside >0 {
				max_danger_outside <- max(max_danger_outside, danger_outside);
						
				if not (self in injured_how.keys) {
					injuried_outside<-true;
					injuried_people_outside <- injuried_people_outside+1;
					injured_how[self] <- current_plan;
					//write name + " " + current_plan;
				}
				
			}
		}
	}
	
	reflex test_proba when: (time mod 10#mn) = 0 {
		if flip(max_danger_outside) or flip(max_danger_inside) {
			do to_die;
		}
		max_danger_inside <- 0.0;
		max_danger_outside <- 0.0;
	}
	
		
	reflex agenda when:(time mod outside_test_period) = 0{
		//simule les activités quotidienne d'un individu
		if flip(0.3) {do add_belief(need_to_go_outside);}
	}
	
	
	
	action to_die {
		if (inside) {
			dead_people_inside <- dead_people_inside + 1;
		} else {
			dead_people_outside <- dead_people_outside + 1;
		
		}
			if not (self in injured_how.keys) {
			if (injuried_outside) {
				injuried_people_outside <- injuried_people_outside - 1;
			}
			if (injuried_inside) {
				injuried_people_inside <- injuried_people_inside - 1;
			}	
			remove key: self from:injured_how; 
		}
		dead_how[self] <- current_plan;
		ask friends_to_inform {
			friends_to_inform >> self;
		}
		do die;
	}
	

	
		//if the agent perceives other people agents in their neighborhood that have fear, it can be contaminate by this emotion
	perceive target:people in: fear_contagion_distance when: (time mod 30#mn) = 0{
		emotional_contagion emotion_detected:fear ;
	}
	
	bool bool_house_flooded <- false update: has_belief(house_flooded);
	bool bool_water_is_here <- false update: has_belief(water_is_here);
	bool bool_water_is_coming <- false update: has_belief(water_is_coming);
	bool bool_water_at_my_door <- false update: has_belief(water_at_my_door);
	
	bool bool_property_protected <- false update: has_belief(property_protected);
	bool bool_property_impermeable <- false update: has_belief(property_impermeable);
	
	bool bool_vulnerable_properties <- false update: has_belief(vulnerable_properties);
	bool bool_vulnerable_building <- false update: has_belief(vulnerable_building);
	bool bool_vulnerable_car <- false update: has_belief(vulnerable_car);
	
	//***************************  REGLES BDI ********************************************************
	//	
	
   law follow_rule_inquire when: know_rules and not bool_water_is_coming new_obligation: inquire strength: 3.0 threshold: 0.6;
   law follow_rule_upstaire belief: crisis_event new_obligation: upstairs when:know_rules and (current_stair < my_building.nb_stairs) and house_flooded strength: 2.0  threshold: 0.65;
   law follow_rule_protect when: know_rules and bool_water_is_coming and not bool_water_at_my_door and not bool_property_protected new_obligation: protect_properties  strength: 2.0  threshold: 0.65;
   law follow_rule_strip when: know_rules and bool_water_is_coming and not bool_house_flooded and  not bool_property_impermeable new_obligation: weather_strip  strength: 2.0  threshold: 0.65;
   law follow_rule_wait belief: crisis_event new_obligation: wait when:know_rules strength: 1.0  threshold: 0.675;
   
   	rule when: not bool_water_at_my_door and not bool_house_flooded and has_belief(need_to_go_outside) new_desire: outside strength:strength_outside - fear_level;
	rule when: strength_inquire > 0 and not bool_water_is_coming new_desire: inquire strength: strength_inquire;
	
	rule when: strength_inform > 0 belief: water_is_coming new_desire: inform strength: strength_inform;
	
	rule when: bool_house_flooded and not bool_water_at_my_door new_desire: drain_off strength: strength_drain_off;
	rule when: have_car and bool_vulnerable_car and (bool_water_is_here or bool_water_is_coming or bool_house_flooded or bool_water_at_my_door) new_desire: protect_car strength: strength_protect_car;
	rule when: (bool_vulnerable_properties or bool_water_is_here or bool_water_is_coming) and not bool_property_protected new_desire: protect_properties strength: strength_protect_properties;
	rule when: (bool_water_at_my_door or bool_house_flooded or bool_water_is_coming) and has_belief(energy_is_on) and has_belief(energy_is_dangerous) new_desire: turn_off strength: strength_protect_turn_off;
	rule when: (bool_vulnerable_building or bool_water_is_here or bool_water_is_coming) and not bool_property_impermeable new_desire: weather_strip strength: strength_protect_weather_strip;
	
	
	rule belief: evacuation_is_possible when: fear_level > threshold_fear_intensity new_desire: evacuate strength: strength_evacuate;
	rule when: (bool_water_at_my_door or bool_house_flooded) and (current_stair < my_building.nb_stairs) and  fear_level > threshold_fear_intensity  new_desire: upstairs strength: strength_upstairs;
	
	rule belief: house_flooded new_uncertainty: life_at_stake strength: life_at_stake_house_flooded;  
	rule belief: water_at_my_door new_uncertainty: life_at_stake  strength: life_at_stake_water_at_my_door;  
	rule belief: house_flooded new_uncertainty: life_at_stake strength: life_at_stake_house_flooded;  
	
	//***************************  NORMS  ********************************************************
	norm instruction_wait obligation: wait{
	//	write name + " j'applique les règles de sécurité: j'attends"  ;
		 do remove_intention(wait, true); 
		
	}
	norm behaviour_inquire obligation: inquire {
	//	write name + " j'applique les règles de sécurité: je m'informe"  ;
		do inquiring_information;
		do remove_intention(inquire, true);
	}
	
	norm behaviour_upstairs obligation: upstairs {
	//	write name + " j'applique les règles de sécurité: je monte à l'etage"  ;
		do going_upstairs;
		do remove_intention(upstairs, true);
	}
	
	
	norm protect_properties obligation: protect_properties {
	//	write name + " j'applique les règles de sécurité: je monte à l'etage"  ;
		do protect_properties;
		do remove_intention(protect_properties, true);
	}
	
	norm weather_strip_house obligation: weather_strip {
	//	write name + " j'applique les règles de sécurité: je monte à l'etage"  ;
		do weather_strip_house;
		do remove_intention(weather_strip, true);
	}
	 
	
		//***************************  PLANS  ********************************************************
	
	
	plan do_nothing intention: do_nothing {
		do remove_intention(do_nothing, true);
		do add_desire(do_nothing, strength_do_nothing);
		
	}

	plan drain_off_water intention: drain_off {
	//	write  name + (" je vais protéger ma maison");
		my_building.water_height <- max([0, my_building.water_height - 0.01 #m3 / #mn / my_building.shape.area * step]);
		do remove_intention(drain_off, true);
		nb_drain_off <- nb_drain_off+ 1;
		nb_waiting <- nb_waiting - 1;
		current_stair <- 0;
		
	}
	
	//OK
	plan evacuate intention: evacuate {
		current_stair<-0;
		
		inside<-false;
		nb_evacuate <- nb_evacuate+ 1;
		nb_waiting <- nb_waiting - 1;
	//	write (name + " je dois fuir.");
		my_color <- #gold;
		speed <- my_speed();
		if (final_target = nil) {
			final_target <- (escape_cells with_min_of (each.location distance_to location)).location;
			if (have_car) {
				current_target <- my_car.location;
			} else {
				current_target <- final_target;
		//		write ("j'ai atteint ma voiture");
			}

		} else {
			do moving;
			if( in_car) {
				my_car.location <- location;
			}
			if (current_target = location) {
				if (current_target = final_target) {
					
					leaving_people <- leaving_people + 1;
			//		write "bye bye : " + leaving_people;
					if (in_car) {ask my_car {do die;}}
					do die;
				} else {
					in_car <- true;
					current_target <- final_target;
				}

			}

		}
		
	}

//OK mais on pourrait aussi jouter la position de l'eau
	plan give_information intention: inform  when: not empty(friends_to_inform){
		nb_inform <- nb_inform+ 1;
		nb_waiting <- nb_waiting - 1;
//		write name + " je dois informer";
		people people_to_inform <- friends_to_inform with_max_of (get_social_link(new_social_link(each)).liking + get_social_link(new_social_link(each)).solidarity);
		ask one_of(friends_to_inform) {
			do add_belief(water_is_coming);
			emotional_contagion emotion_detected:fear ;
			myself.friends_to_inform >> self;
			friends_to_inform >> myself;
			strength_inform <-  empty(friends_to_inform) ? -1.0 : strength_inform;
	
		}
		strength_inform <-  empty(friends_to_inform) ?-1.0: (strength_inform - strength_information_decrement);
		do remove_intention(inform, true);
		
	}

//Ok pour la partie random (pas pour aller aider quelqu'un)
	plan go_outside intention: outside {
		current_stair<-0;
		
		nb_outside <- nb_outside+ 1;
		nb_waiting <- nb_waiting - 1;
	//	write name + " je dois sortir";
		inside<-false;
		my_color <- #pink;
		speed <- my_speed();
		if (random_target = nil) {
			random_building<-one_of (building);
			random_target <- (random_building.location);
			if (have_car) {
				current_target <- my_car.location;
			} else {
				current_target <- random_target;
			}

		} else {
			do moving;
			if( in_car) {
				my_car.location <- location;
			}
			if (current_target = location) {
				if (current_target = random_target) {
		//			write "j'y suis";
				my_building<-random_building;
				inside<-true;
				do remove_belief(need_to_go_outside);
				do remove_intention(outside, true);
				float dist<-50#m;
				list<road> roads_neigh <- (road at_distance dist);
					loop while: empty(roads_neigh) {
						dist <- dist + 20;
						roads_neigh <- (road at_distance dist);
					}
					road a_road <- roads_neigh[rnd_choice(roads_neigh collect each.shape.perimeter)];
					my_car.location <- any_location_in(a_road);
			

				
				} else {
					in_car <- true;
					current_target <- random_target;
				}

			}

		}
		
		
	}


	action going_upstairs {
		nb_upstairs <- nb_upstairs+ 1;
		nb_waiting <- nb_waiting - 1;
	//	write name + " je dois monter à l'étage";
		current_stair <- my_building.nb_stairs;
	}
	
	//OK
	plan go_upstairs intention: upstairs {
		do going_upstairs;
		do remove_intention(upstairs, true);
	}

	action inquiring_information {
		nb_inquire <- nb_inquire+ 1;
		nb_waiting <- nb_waiting - 1;
	//	write name + " je m'informe";
		do add_belief(water_is_coming);	
	}
	//ok
	plan inquire_information intention: inquire {
		do inquiring_information;
		do remove_intention(inquire, true); 	
	}

//ok
	plan protect_my_car intention: protect_car {
		
		current_stair <- 0;
		nb_protect_car <- nb_protect_car+ 1;
		nb_waiting <- nb_waiting - 1;
	//	write name + " je dois protéger ma voiture";
		
		speed <- my_speed();
		if (final_target = nil) {
			road a_road <- safe_roads[rnd_choice(safe_roads collect (1.0/(1 + each.location distance_to my_car.location)))];
			final_target <- any_location_in(a_road);
			current_target <- my_car.location;
		} else {
			do moving;
			if( in_car) {
				my_car.location <- location;
			}
			if (current_target = location) {
				if (current_target = final_target) {
					in_car <- false;
					current_target <- any_location_in(my_building);
					return_home <- true;
				} else {
					if (return_home) {
						do remove_belief(vulnerable_car);
						do remove_intention(protect_car, true);
						return_home <- false;
					} else {
						in_car <- true;
						current_target <- final_target;
					}
					
				}
				

			}

		}
	}

//Ok
	plan protect_my_properties intention: protect_properties {
		do protect_properties;
		do remove_intention(protect_properties, true); 	
	}


	action moving {
		
		list<road> rd <- not_usable_roads where ((each distance_to self) < flooded_road_percep_distance) ;
		if not empty(rd) {
			loop r over: rd {
				int id <- int(r);
				if not(id in known_blocked_roads) {
					known_blocked_roads << id;
					known_blocked_roads <- known_blocked_roads sort_by each ;
					current_path <- nil;
					current_edge <- nil;
					if not (known_blocked_roads in road_network_custom.keys) {
						graph a_graph <- (as_edge_graph(road - known_blocked_roads) use_cache false) with_optimizer_type "NBAStar";
						road_network_custom[known_blocked_roads] <- a_graph;
						current_graph <- a_graph;
					} 
				}
			}	
		
		}
		if (current_graph = nil) {
			
			current_graph <- road_network_custom[known_blocked_roads];
		}
		do goto target: current_target on: current_graph = nil ? first(road_network_custom.values) :  current_graph move_weights: current_weights ;
		if (location = current_target) {
			current_graph <- nil;
		}
			
	}

	action protect_properties {
		nb_protect_properties <- nb_protect_properties+ 1;
		current_stair<-0;
		nb_waiting <- nb_waiting - 1;
	//	write name + " je dois protéger ma proprieté";
		my_building.vulnerability <- my_building.vulnerability - (0.2 * step / 1 #h);
		if (my_building.vulnerability <= my_building.min_vulnerability) {
			do add_belief(property_protected);
		}
}

//ok
	plan turn_off_nrj intention: turn_off {
		nb_turn_off <- nb_turn_off+ 1;
		current_stair<-0;
		nb_waiting <- nb_waiting - 1;
	//	write name + " je dois enlever le courant";
		my_building.nrj_on <- false;
		do remove_belief(energy_is_on);
		do remove_intention(turn_off, true);
	}

//OK
	plan weather_strip_house intention: weather_strip {
		do weather_strip_house;
		do remove_intention(weather_strip, true); 	
	}
	
	
	action weather_strip_house {
		nb_weather_strip <- nb_weather_strip+ 1;
		current_stair<-0;
		nb_waiting <- nb_waiting - 1;
		my_building.impermeability <- my_building.impermeability + (0.05*step / 1 #h);
		
	//	write name + " je dois protéger ma proprieté";
		if (my_building.impermeability >= my_building.max_impermeability) {
			do add_belief(property_impermeable);
		}
}
	

	//***************************  APPARENCE  ********************************************************
	aspect default {
		draw cylinder(1 #m, 5 #m) color: my_color;
	}

}

//***********************************************************************************************************
//***************************  CELL     **********************************************************************
//***********************************************************************************************************
grid cell neighbors: 8 file: mnt_file {
	bool is_active <- false;
	float water_height;
	float water_river_height;
	float water_volume;
	float altitude <- grid_value;
	bool is_river <- false;
	bool is_river_full<-false;
	bool is_sea <- false;
	bool is_canal <- false;
	bool is_canal_origin<-false;
	bool already;
	float water_cell_altitude;
	float water_river_altitude;
	float water_altitude;
	float remaining_time;
	
	list<building> obstacles;
	list<building> my_buildings;
	
	list<river> my_rivers;
	float river_broad<-0.0;
	float river_depth<-0.0;
	float obstacle_height <- 0.0;
	bool escape_cell;
	//float area_water_pot <-max([1,shape.area- (my_buildings sum_of(each.shape.area))]);
	float K<-rnd(20)+10.0; //coefficient de Strickler
	float slope;
	map<cell, float> delta_alt_neigh;
	
	//Action to compute the highest obstacle among the obstacles
	float compute_highest_obstacle {
		if (empty(obstacles)) {
			return 0.0;
		} else {
			return obstacles max_of (each.bd_height);
		}

	}

	
	action compute_water_altitude {
			if is_river {water_river_height<-min([water_volume/(sqrt(cell_area)*river_broad),river_depth]);}
			else {water_river_height<-0.0;}
			water_height<-(max([0,water_volume-(water_river_height*river_broad*sqrt(cell_area))])/cell_area);
			water_altitude<-altitude -river_depth+water_river_height+ water_height;
	}
		
	action verify_river_full {
		is_river_full<-false;
		if !is_river {is_river_full<-true;}
		else {
			if water_volume>=(my_rivers max_of(each.river_depth)*my_rivers max_of(each.river_broad)*sqrt(cell_area)) {
				is_river_full<-true;
			}
		}
	}


	//Action to flow the water 
	action flow {
	

	//if the height of the water is higher than 1cm then, it can flow among the neighbour cells
		if (water_height>1#cm or water_river_height>1#cm ) {
		do verify_river_full;
		//We get all the cells already done
			int nb_neighbors<-length(neighbors);
			list<cell> neighbour_cells_al <- neighbors where (each.already);
			//If there are cells already done then we continue         
			if (!empty(neighbour_cells_al)) {
				
				//water area (coupe)
				float wac<-water_river_height*river_broad+sqrt(cell_area)*water_height;
				
				//water perimeter (coupe)
				float wpc<-2*(water_river_height+river_broad+sqrt(cell_area)+water_height); 
				
				
				//hydraulic diameter
				float rh<-wac/(2*wpc);
				
				//flow velocity
				float V<-max([max_speed,min([0.1,rh^(2/3)*K*slope^(1/2)])]);
				float dp<-V*step/repeat_time; //distance parcourue en 1 step
				float prop<-min([1,max([0.1,(dp-sqrt(cell_area))/sqrt(cell_area)])]); //proportion eau transmise
				

				water_volume<-wac*sqrt(cell_area);
				float volume_max<-max([0,water_volume*prop]);
				
				
				water_altitude<-altitude -river_depth+water_river_height+ water_height;
				
				if is_canal_origin {
							water_volume <- max([0,water_volume - volume_max*one_of(canal).coeff_enter_canal]);
							do compute_water_altitude;
							}
					
				
				//We compute the height of the neighbours cells according to their altitude, water_height and obstacle_height
					ask neighbour_cells_al {
								do compute_water_altitude;
							/* 	if (water_height>0) {
									water_altitude <- max([altitude+water_height, altitude + obstacle_height]);
								}
								else {water_altitude <- altitude -river_depth+water_river_height;} */
							}
																					
					//The water of the cells will flow to the neighbour cells which have a height less than the height of the actual cell
					list<cell> flow_cells <- (neighbour_cells_al where (self.water_altitude > each.water_altitude));					
				//If there are cells, we compute the water flowing
					if (!empty(flow_cells)) {			
						float volume_distrib<-volume_max*(nb_neighbors/8);
						float slopetot<-0.0;
						ask flow_cells {slopetot<-slopetot+max([0.05,myself.altitude-self.altitude]);}

		
						loop flow_cell over: shuffle(flow_cells) sort_by (each.altitude) {
							float volume_distrib_cell<-volume_distrib*(max([0.05,(self.altitude-flow_cell.altitude)]))/slopetot;							
							flow_cell.water_volume <- flow_cell.water_volume + volume_distrib_cell;					
							ask flow_cell {do compute_water_altitude;}
						}
						
					}
				 		
				 		water_volume <- water_volume - volume_max;
						do compute_water_altitude;
					
					
			} 
 
 
 }

			

		already <- true;
		if is_sea {
			water_height <- 0.0;
		}

	}

	//Update the color of the cell
	action update_color {

		if water_river_height>0.01 #m {color <-#wheat;}
		if water_river_height>0.5*river_depth {color <-#orange;}
		if is_river_full  {color <-#red;}
		int val_water <- 0;
		val_water <- max([0, min([255, int(255 * (1 - (water_height / 20#cm)))])]);
		color <- rgb([val_water, val_water, 255]);

		if is_sea {
			color <- #gamablue;
		}
		

		//grid_value <- water_height + water_flowing_altitude;
	}

	aspect default {
		if display_grid {
		//	draw shape depth:(altitude+water_height) color: color border: #black;
			draw shape  color: color border: #white;
		}

	}

}

//***********************************************************************************************************
//***************************  OUTPUT  **********************************************************************
//***********************************************************************************************************

experiment "go_flood_headless" type: gui {
	parameter "scenario" var:scenario ;
	parameter "type_explo" var:type_explo;
	
}
experiment "go_flood" type: gui {
	parameter "scenario" var:scenario ;
	parameter "type_explo" var:type_explo;
	
	output {
		/*display map type: opengl background: #black draw_env: false {
		//si vous voulez afficher le mnt
			image "../includes/background.png" transparency: 0.3 refresh: false;
			agents active_cells value: active_cells;
		//	grid cell elevation: grid_value triangulation: true;
			species building;
			species road refresh: false;
			species river refresh: false;
			species canal refresh: false;
			species people;
			species car;
		}*/
		
		display charts refresh: every(10 #mn) {
			chart "Water level " size:{1.0, 1/4} {
				data "Water level" value: cell sum_of (each.water_height) color: #blue;
			}
			chart "number of aware people " size:{1.0, 1/4}  position: {0.0, 1/4}{
				data "number of people" value: length(people) color: #gray;
					
				data "number of people aware" value: people count each.bool_water_is_coming color: #blue;
				data "number of people with waree is here" value: people count each.bool_water_is_here color: #magenta;
				data "number of people with water_at_my_door" value: people count each.bool_water_at_my_door color: #pink;
				data "number of people with house_flooded" value: people count each.bool_house_flooded color: #violet;
				
				data "number of people with vulnerable car" value: people count each.bool_vulnerable_car color: #black;
				data "number of people with vulnerable property " value: people count (each.bool_vulnerable_properties and not each.bool_property_protected) color: #red;
				data "number of people with vulnerable building" value: people count (each.bool_vulnerable_building and not each.bool_property_impermeable) color: #orange;
			}
			
			chart "number of injured and death" size:{1.0, 1/4} position: {0.0, 2/4} {
				data "number of evacuated people" value: leaving_people color: #green;
				data "number of deads inside" value: dead_people_inside color: #brown;
				data "number of deads outside" value: dead_people_outside color: #red;
				
				data "number of injured people inside" value: injuried_people_inside color: #yellow;
				data "number of injured people outside" value: injuried_people_outside color: #orange;
				
			}
			
	
			chart "current plan" size:{1.0, 1/4} position: {0.0, 3/4} {
				data "nb of people waiting" value: nb_waiting color: #gray; 
				data "nb of people draininf off" value:nb_drain_off color: #blue; 
				data "nb of people evacuating" value:nb_evacuate color: #yellow; 
				data "nb of people informing others" value:nb_inform color: #magenta; 
				data "nb of people going outside" value:nb_outside color: #pink; 
				data "nb of people going upstair" value:nb_upstairs color: #violet; 
				data "nb of people searching information" value:nb_inquire color: #orange; 
				data "nb of people protecting car" value:nb_protect_car color: #red; 
				data "nb of people protecting property" value:nb_protect_properties color: #brown; 
				data "nb of people turn off electricity" value:nb_turn_off color: #cyan; 
				data "nb of people striping property" value:nb_weather_strip color: #lightgreen; 
				
				
			}
			
		}

	}
	
	}
	
	experiment 'test flood gui'  {
		init {
			create simulation with:[scenario::"S3"];
		}
		output {
			display charts refresh: every(10 #mn) {
			chart "Water level "{
				data "Water level" value: cell sum_of (each.water_height) color: #blue;
			}
			
			
			}
		}
		
	}
	
	experiment 'test flood' type: batch  repeat:3 keep_seed:true keep_simulations: false until:(end_simul) {
		parameter scenar var: scenario among: ["S1","S3"];
		//parameter type_explo var:type_explo <- "normal";
	}
	
	experiment 'test scenar 4 simulation' type: batch  repeat:2 keep_seed:true keep_simulations: false until:(end_simul) {
		parameter scenar var: scenario among: ["S1","S2","S3","S4"];
		//parameter type_explo var:type_explo <- "normal";
	}
	
	
// This experiment runs the simulation 5 times.
// At the end of each simulation, the people agents are saved in a shapefile
experiment 'Run 100 simulation' type: batch repeat:100 keep_seed:false until:(end_simul) keep_simulations: false{
	
	// the reflex will be activated at the end of each run; in this experiment a run consists of the execution of 5 simulations (repeat: 5)
	/*reflex end_of_runs
	{
		int cpt <- 0;
		// each simulation of the run is an agent; it is possible to access to the list of these agents by using the variable "simulations" of the experiment. 
		// Another way of accessing to the simulations consists in using the name of model + _model: here "batch_example_model"
		//in this example, we ask all the simulation agents of the run to save (at the end of the simulation) the people population in a shapefile with their is_infected and is_immune attributes 
		ask simulations
		{
	cpt <- cpt + 11;
		}
	}*/
}