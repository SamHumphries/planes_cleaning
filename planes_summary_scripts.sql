SELECT
		COUNT(*) AS total_rows,
		COUNT(*) - COUNT(Airline) AS missing_airline, 
		COUNT(*) - COUNT(Date_of_Journey) AS missing_journey_date,
		COUNT(*) - COUNT(Source) AS missing_source,
		COUNT(*) - COUNT(Destination) AS missing_destination,
		COUNT(*) - COUNT(Route) AS missing_route,
		COUNT(*) - COUNT(Dep_Time) AS missing_departure_time,
		COUNT(*) - COUNT(Arrival_Time) AS missing_arrival_time,
		COUNT(*) - COUNT(Duration) AS missing_duration,
		COUNT(*) - COUNT(Total_Stops) AS missing_total_stops,
		COUNT(*) - COUNT(Additional_Info) AS missing_additional_info,
		COUNT(*) - COUNT(Price) AS missing_price
FROM planes;


--Results Original Dataset
-- Total Rows 10,660
-- Missing:
-- Airline: 427
-- Date of Journey 322
-- Source 187
-- Destination 347
-- Route 256
-- Dep Time 260
-- Arr Time 194
-- Duration 214
-- Total Stops 212
-- Additinoal Info 589
-- Price 616
-- Total Missing Values = 3,624


SELECT
		COUNT(*) AS total_rows,
		COUNT(*) - COUNT(Airline) AS missing_airline,
		COUNT(*) - COUNT(Date_of_Journey) AS missing_journey_date,
		COUNT(*) - COUNT(Source) AS missing_source,
		COUNT(*) - COUNT(Destination) AS missing_destination,
		COUNT(*) - COUNT(Route) AS missing_route,
		COUNT(*) - COUNT(Dep_Time) AS missing_departure_time,
		COUNT(*) - COUNT(Arrival_Time) AS missing_arrival_time,
		COUNT(*) - COUNT(duration_minutes) AS missing_duration_minutes,
		COUNT(*) - COUNT(Total_Stops) AS missing_total_stops,
		COUNT(*) - COUNT(Additional_Info) AS missing_additional_info,
		COUNT(*) - COUNT(Price) AS missing_price,
		--Additional columns created
		COUNT(*) - COUNT(duration_hours) AS missing_duration_hours,
		COUNT(*) - COUNT(year) AS missing_year,
		COUNT(*) - COUNT(month) AS missing_month,
		COUNT(*) - COUNT(day_of_month) AS missing_day_of_month,
		COUNT(*) - COUNT(day_of_week) AS missing_day_of_week,
		COUNT(*) - COUNT(Price_Category) AS missing_price_category
FROM planes_working;


-- Comparison 
-- Total Rows 10,660 vs 10,526. 134 Duplicated removed
-- Missing:
-- Airline: 427 vs 427 
-- Date of Journey 322 vs 183
-- Source 187 vs 5
-- Destination 347 vs 5
-- Route 256 vs 170
-- Dep Time 260 vs 13
-- Arr Time 194 vs 4
-- Duration 214 vs 84
-- Total Stops 212 vs 7
-- Additinoal Info 589 vs 0 
-- Price 616 vs 615
-- Total Missing Values = 3,624 vs 1,513
-- Extracted 2,111 values


-- Summary
-- Removed 134 Duplicated
-- Null values reduced from 3,624 to 1,513
-- Added 6 additional columns for ease of anaylsis and to support the missing date type column in sqllite

