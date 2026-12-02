-- First of all Lets create a working table so that we are protecting our original data against changes
-- Lets drop our new table first for repeatability
DROP TABLE IF EXISTS planes_working;


CREATE TABLE planes_working AS
SELECT *
FROM planes;


-- Lets check its worked and inspect our data 
SELECT * FROM planes_working LIMIT 20;


-- How many entries do we have
SELECT COUNT(*)
FROM planes_working;
-- 10,660 entries


-- Lets check first for duplicate values, by grouping over all our columns
WITH duplicates AS (
		SELECT *,
				ROW_NUMBER() 
						OVER (
								PARTITION BY
										Airline, Date_of_Journey, Source, Destination, Route, Dep_Time, Arrival_Time, Duration, Total_Stops, Additional_Info, Price)
				AS entry
		FROM planes_working)
SELECT * FROM duplicates WHERE entry > 1;

-- Removing 134 duplicates
WITH duplicates AS (
		SELECT ROWID AS flight_rowid,
				ROW_NUMBER() 
						OVER (
								PARTITION BY
										Airline, Date_of_Journey, Source, Destination, Route, Dep_Time, Arrival_Time, Duration, Total_Stops, Additional_Info, Price
								ORDER BY ROWID)	
						AS entry
		FROM planes_working)
DELETE FROM planes_working
WHERE ROWID IN
		(SELECT flight_rowid
		FROM duplicates
		WHERE entry > 1);
		

-- Lets check that we now have 10,660  - 134 rows (10,526)
SELECT COUNT(*) 
FROM planes_working;


-- What Datatypes did we import each column as
PRAGMA table_info (planes_working);
-- All Text, execpt Real for Price

-- Where we can, we will need to convert our data to the correct Datatypes along the way


-- Lets inspect which Airlines appear in our Dataset
SELECT DISTINCT(Airline)
FROM planes_working;


-- We see we have some NULL entries, lets check out how many and see if we can spot a pattern
SELECT COUNT(*)
FROM planes_working
WHERE Airline IS NULL;
-- 427 Null Entries for Airline 

-- Lets see if we can match some journeys to specific airlines, by looking at flights with the same Airline, Source, Destination and Dep_Time and see if our missing values line up with any
SELECT Airline, Source, Destination, Dep_Time, COUNT(*) AS route_count
FROM planes_working
WHERE 
		Source IS NOT NULL
		AND Destination IS NOT NULL
		AND Dep_Time IS NOT NULL
GROUP BY Airline, Source, Destination, Dep_Time
HAVING route_count > 1
ORDER BY route_count DESC, Dep_Time DESC, Source, Destination;
-- Having inspected the data that has returned,  we are not confident enough on any of the missing Airline rows to convincingly place them in an Airline, 
-- as it is approx  4 or 5% of our data we may need to drop these if our analysis requires

-- Lets extract the date, month and year from our Date of Journey, and also the day of the week 
-- First lets check we can extract the information
WITH date_parts AS (
		SELECT
				p.*,
				substr(p.Date_of_Journey, -4) AS year,
				substr(p.Date_of_Journey, instr(p.Date_of_Journey, '/') + 1, 2) AS month,
				substr(p.Date_of_Journey, 1, instr(p.Date_of_Journey, '/') - 1) AS day_of_month
		FROM planes_working AS p
)
SELECT
		d.*,
		CASE strftime(
				'%w', printf('%s-%02d-%02d', d.year, d.month, d.day_of_month)
				)
				WHEN '0' THEN 'Sunday'
				WHEN '1' THEN 'Monday'
				WHEN '2' THEN 'Tuesday'
				WHEN '3' THEN 'Wednesday'
				WHEN '4' THEN 'Thursday'
				WHEN '5' THEN 'Friday'
				WHEN '6' THEN 'Saturday'
		END AS day_of_week
FROM date_parts AS d;

-- Now lets add in the columns
ALTER TABLE planes_working ADD COLUMN year INTEGER;
ALTER TABLE planes_working ADD COLUMN month INTEGER;
ALTER TABLE planes_working ADD COLUMN day_of_month INTEGER;
ALTER TABLE planes_working ADD COLUMN day_of_week TEXT;

-- Now we are happy with the results then we will update our table 
WITH date_parts AS (
		SELECT
				rowid AS flight_rowid,
				substr(Date_of_Journey, -4) AS year,
				substr(Date_of_Journey, instr(Date_of_Journey, '/') + 1, 2) AS month,
				substr(Date_of_Journey, 1, instr(Date_of_Journey, '/') - 1) AS day_of_month
		FROM planes_working
)
UPDATE planes_working AS p
SET year = d.year,
		month = d.month,
		day_of_month = d.day_of_month,
		day_of_week = CASE strftime(
				'%w', printf('%s-%02d-%02d', d.year, d.month, d.day_of_month)
				)
				WHEN '0' THEN 'Sunday'
				WHEN '1' THEN 'Monday'
				WHEN '2' THEN 'Tuesday'
				WHEN '3' THEN 'Wednesday'
				WHEN '4' THEN 'Thursday'
				WHEN '5' THEN 'Friday'
				WHEN '6' THEN 'Saturday'
		END
FROM date_parts AS d
WHERE p.rowid = d.flight_rowid;

-- How many missing values from Date of Journey? 316
SELECT COUNT(*) FROM planes_working WHERE Date_of_Journey IS NULL;

-- Can we extract the Date for some of those missing values from the departure time or arrival time? The first query shows we cannot from Dep_Time. 
-- But the second query shows we can recover 135 date's from the Arrival time,
-- but we will need to clean duration first to get it as an interval
SELECT * FROM planes_working WHERE length(Dep_Time) >5; 
SELECT * FROM planes_working WHERE length(Arrival_Time)>5 AND Date_of_Journey IS NULL;


-- Let's see if we can extract it 
WITH duration_positions AS (
		SELECT
				Duration,
				instr(Duration, 'h') AS h_pos,
				instr(Duration, 'm') AS m_pos
		FROM planes_working
)
SELECT
		Duration,
		CASE WHEN h_pos > 0 OR m_pos > 0 THEN
				CASE WHEN h_pos > 0
						THEN CAST(substr(Duration, 1, h_pos - 1) AS INTEGER) * 60
						ELSE 0
				END
        +
        CASE WHEN m_pos > 0
				THEN CAST(substr(Duration, h_pos + 1, m_pos - h_pos - 1) AS INTEGER)
				ELSE 0
				END
			END AS duration_minutes
FROM duration_positions;

-- First lets create two new columns duration_minutes and duration_hours
ALTER TABLE planes_working ADD COLUMN duration_minutes INTEGER;
ALTER TABLE planes_working ADD COLUMN duration_hours NUMERIC;

-- Now we are satisfied lets update our working table
WITH duration_positions AS (
		SELECT
				ROWID AS flight_rowid,
				Duration,
				instr(Duration, 'h') AS h_pos,
				instr(Duration, 'm') AS m_pos
		FROM planes_working
)
UPDATE planes_working AS p
SET duration_minutes =
		CASE WHEN d.h_pos > 0 OR d.m_pos > 0 THEN
				CASE WHEN d.h_pos > 0
						THEN CAST(substr(d.Duration, 1, d.h_pos - 1) AS INTEGER) * 60
						ELSE 0
				END
				+
				CASE WHEN d.m_pos > 0
						THEN CAST(substr(d.Duration, d.h_pos + 1, d.m_pos - d.h_pos - 1) AS INTEGER)
						ELSE 0
				END
		END
FROM duration_positions AS d
WHERE p.ROWID = d.flight_rowid;

-- Lets also update our duration_hours and drop our original duration column
UPDATE planes_working
SET duration_hours = ROUND(duration_minutes/60.0, 2);
ALTER TABLE planes_working DROP COLUMN Duration;

-- Lets check our work
SELECT *
FROM planes_working
LIMIT 10;

-- Lets fix our arrival times to remove any dates
ALTER TABLE planes_working  ADD COLUMN extracted_arrival_date;
UPDATE planes_working
SET extracted_arrival_date = substr(Arrival_Time, 7);

UPDATE planes_working
SET Arrival_Time = substr(Arrival_Time, 1, 5);

SELECT *
FROM planes_working
WHERE length(Arrival_Time) = 5;

-- Now lets see if we can extract those missing Date_of_Journey
WITH months(name, number) AS (
		VALUES ('Jan', 1), ('Feb', 2), ('Mar', 3), ('Apr', 4),
				('May', 5), ('Jun', 6), ('Jul', 7), ('Aug', 8),
				('Sep', 9), ('Oct', 10), ('Nov', 11), ('Dec', 12)
),
recovered_dates AS (
		SELECT
				p.rowid AS flight_rowid,
				p.extracted_arrival_date,
				p.Arrival_Time,
				p.duration_minutes,
				strftime(
						'%d/%m/%Y',
						printf(
								'2019-%02d-%s %s',
								m.number,
								substr(trim(p.extracted_arrival_date), 1, 2),
						p.Arrival_Time
				),
				printf('-%d minutes', p.duration_minutes)
				) AS recovered_date_of_journey
		FROM planes_working AS p
		JOIN months AS m
        ON m.name = substr(trim(p.extracted_arrival_date), 4, 3)
		WHERE p.Date_of_Journey IS NULL
				AND p.Arrival_Time IS NOT NULL
				AND p.duration_minutes >= 0
)
SELECT *
FROM recovered_dates;

--Now that looks good, lets update those missing values
WITH months(name, number) AS (
		VALUES ('Jan', 1), ('Feb', 2), ('Mar', 3), ('Apr', 4),
				('May', 5), ('Jun', 6), ('Jul', 7), ('Aug', 8),
				('Sep', 9), ('Oct', 10), ('Nov', 11), ('Dec', 12)
),
recovered_dates AS (
		SELECT
				p.rowid AS flight_rowid,
				p.extracted_arrival_date,
				p.Arrival_Time,
				p.duration_minutes,
				strftime(
						'%d/%m/%Y',
						printf(
								'2019-%02d-%s %s',
								m.number,
								substr(trim(p.extracted_arrival_date), 1, 2),
						p.Arrival_Time
				),
				printf('-%d minutes', p.duration_minutes)
				) AS recovered_date_of_journey
		FROM planes_working AS p
		JOIN months AS m
        ON m.name = substr(trim(p.extracted_arrival_date), 4, 3)
		WHERE p.Date_of_Journey IS NULL
				AND p.Arrival_Time IS NOT NULL
				AND p.duration_minutes >= 0
)
UPDATE planes_working AS p
SET Date_of_Journey = r.recovered_date_of_journey
FROM recovered_dates AS r
WHERE p.rowid = r.flight_rowid
		AND p.Date_of_Journey IS NULL
		AND r.recovered_date_of_journey IS NOT NULL;
		
-- Now lets have another look at our Data and make sure that worked and check that we have fulfilled those missing values 
ALTER TABLE planes_working DROP COLUMN extracted_arrival_date;
SELECT * FROM planes_working LIMIT 10;
SELECT COUNT(*) FROM planes_working WHERE Date_of_Journey IS NULL;


-- Now thats worked we can rerun our earlier code (also pasted below) to ensure our new columns are populated
WITH date_parts AS (
		SELECT
				rowid AS flight_rowid,
				substr(Date_of_Journey, -4) AS year,
				substr(Date_of_Journey, instr(Date_of_Journey, '/') + 1, 2) AS month,
				substr(Date_of_Journey, 1, instr(Date_of_Journey, '/') - 1) AS day_of_month
		FROM planes_working
)
UPDATE planes_working AS p
SET year = d.year,
		month = d.month,
		day_of_month = d.day_of_month,
		day_of_week = CASE strftime(
				'%w', printf('%s-%02d-%02d', d.year, d.month, d.day_of_month)
				)
				WHEN '0' THEN 'Sunday'
				WHEN '1' THEN 'Monday'
				WHEN '2' THEN 'Tuesday'
				WHEN '3' THEN 'Wednesday'
				WHEN '4' THEN 'Thursday'
				WHEN '5' THEN 'Friday'
				WHEN '6' THEN 'Saturday'
		END
FROM date_parts AS d
WHERE p.rowid = d.flight_rowid;


-- Now lets take a look and check that Source and destination are standardized 
SELECT DISTINCT(Source)
FROM planes_working;

SELECT DISTINCT(Destination)
FROM planes_working;

-- How many sources and destinations are missing? 187 for Source and 347 for Destination
SELECT COUNT(*)
FROM planes_working
WHERE Source IS NULL;

SELECT COUNT(*)
FROM planes_working
WHERE Destination IS NULL;


-- How many can we fix i.e. where the values are NULL for Source/Destination and not null for the Route. 182 for Source, and 342 for Destination
SELECT COUNT(*)
FROM planes_working
WHERE Source IS NULL
		AND Route IS NOT NULL;

SELECT COUNT(*)
FROM planes_working
WHERE Destination IS NULL
		AND Route IS NOT NULL;

		
-- First lets create a mapping from our existing data, this will also check that we have one to one mapping from the first three letters of our Route to a Source
SELECT 
		Source AS new_source,
		substr(Route, 1, 3) AS route_source
FROM planes_working
GROUP BY Source, route_source;

-- They are standard, lets see if we can fill in missing values from the Route
WITH source_mapping AS (
		SELECT 
				Source AS new_source,
				substr(Route, 1, 3) AS route_source
		FROM planes_working
		WHERE Route NOT NULL AND Source NOT NULL
		GROUP BY Source, route_source)
SELECT *
FROM planes_working AS p
LEFT JOIN source_mapping AS s
ON substr(Route, 1, 3)= s.route_source
WHERE p.Source IS NULL AND new_source IS NOT NULL;

-- We can fill in the source for all 182 rows from their Route
WITH source_mapping AS (
		SELECT 
				Source AS new_source,
				substr(Route, 1, 3) AS route_source
		FROM planes_working
		WHERE Route NOT NULL AND Source NOT NULL
		GROUP BY Source, route_source)
UPDATE planes_working AS p
SET Source = new_source
FROM source_mapping AS s
WHERE p.Source IS NULL
		AND substr(p.Route, 1, 3) = s.route_source;
		
		
-- Lets apply the same logic to Destination next
SELECT 
		Destination AS new_destination,
		substr(Route, -3) AS route_destination
FROM planes_working
WHERE Destination IS NOT NULL
		AND Route IS NOT NULL
GROUP BY Destination, route_destination;

-- As we can see from our groupby statement above we, it returned a many to one mapping as DEL beloongs to both Delhi and New Delhi. 
-- Therefore, we first need to standardize this, for our project we chose to use New Delhi
UPDATE planes_working
SET Destination = "New Delhi"
		WHERE Destination = "Delhi";

-- Now lets update our destinations
WITH destination_mapping AS (
		SELECT
				Destination AS new_destination,
				substr(Route, -3) AS route_destination
		FROM planes_working
		WHERE Route IS NOT NULL
				AND Destination IS NOT NULL
		GROUP BY Destination, route_destination
)
UPDATE planes_working AS p
SET Destination = d.new_destination
FROM destination_mapping AS d
WHERE p.Destination IS NULL
		AND substr(p.Route, -3) = d.route_destination
		AND d.route_destination IN (
				SELECT route_destination
				FROM destination_mapping
				GROUP BY route_destination
				HAVING COUNT(*) = 1
		);

-- Now lets set-up an integer column for our number of stops and verify it agains the route and the total_stops columns
SELECT *,
		length(Route)
FROM planes_working 
LIMIT 50;

-- Our flights without stops have a length of 9, with every additional stop contributing an additional 6 characters, lets verify with a quick groupby
SELECT COUNT(*),
		length(Route)
FROM planes_working
GROUP BY 2;

-- Lets replace all non-stops in Total_Stops with 0
SELECT DISTINCT(Total_Stops)
FROM planes_working;

UPDATE planes_working
SET Total_Stops = 0
WHERE Total_Stops = "non-stop";

-- We will now create three temp rows, one for our extracted data from Total_Stops, one from the Route, and later a coalesce of the two to update our values
SELECT Route, Total_Stops,
		substr(Total_Stops, 1, 1) AS ex_from_total,
		CASE length(Route)
				WHEN 9 THEN 0
				WHEN 15 THEN 1
				WHEN 21 THEN 2
				WHEN 27 THEN 3
				WHEN 33 THEN 4
				ELSE NULL
		END AS ex_from_route
FROM planes_working;

-- Sense check that our new temp columns agree, when they exist
WITH extracted_stops AS (
		SELECT Route, Total_Stops,
				CAST(substr(Total_Stops, 1, 1) AS INTEGER) AS ex_from_total,
				CASE length(Route)
						WHEN 9 THEN 0
						WHEN 15 THEN 1
						WHEN 21 THEN 2
						WHEN 27 THEN 3
						WHEN 33 THEN 4
						ELSE NULL
				END AS ex_from_route
		FROM planes_working)
SELECT *
FROM extracted_stops
WHERE ex_from_total != ex_from_route
		AND ex_from_total NOT NULL
		AND ex_from_route NOT NULL;
		
-- Now that they all match we can use a coalesce to update any missing values in the stops
-- First lets preview those changes
WITH extracted_stops AS (
		SELECT Route, Total_Stops,
				CAST(substr(Total_Stops, 1, 1) AS INTEGER) AS ex_from_total,
				CASE length(Route)
						WHEN 9 THEN 0
						WHEN 15 THEN 1
						WHEN 21 THEN 2
						WHEN 27 THEN 3
						WHEN 33 THEN 4
						ELSE NULL
				END AS ex_from_route
		FROM planes_working)
SELECT *, COALESCE(ex_from_total, ex_from_route) AS ex_and_coalesce
FROM extracted_stops
WHERE Total_Stops IS NULL;

-- Now lets update our missing values in Total_Stops, but first lets rename our current column so that we can create it again as an integer 
ALTER TABLE planes_working RENAME COLUMN Total_Stops TO Total_Stops_raw;
ALTER TABLE planes_working ADD COLUMN Total_Stops INTEGER;

UPDATE planes_working
SET Total_Stops = CAST(Total_Stops_raw AS INTEGER);

ALTER TABLE planes_working DROP COLUMN Total_Stops_raw;

WITH extracted_stops AS (
		SELECT
				rowid AS flight_rowid,
				CASE length(Route)
						WHEN 9  THEN 0
						WHEN 15 THEN 1
						WHEN 21 THEN 2
						WHEN 27 THEN 3
						WHEN 33 THEN 4
				END AS ex_from_route
		FROM planes_working
		WHERE Total_Stops IS NULL
)
UPDATE planes_working AS p
SET Total_Stops = e.ex_from_route
FROM extracted_stops AS e
WHERE p.rowid = e.flight_rowid
		AND e.ex_from_route IS NOT NULL;


-- Lets take a look at our unique VAlues of Additional_Info
SELECT DISTINCT(Additional_Info)
FROM planes_working;
  
-- Lets just clean up our Null values as well as No info and No Info
UPDATE planes_working
SET Additional_Info = "No Info"
WHERE Additional_Info = "No info" OR Additional_Info IS NULL;
 
 
-- Lets cast our Price as a numeric and check out some stats on it 
UPDATE planes_working
SET Price = CAST(Price AS NUMERIC);
 

WITH ranked_prices AS (
		SELECT
				Price,
				ROW_NUMBER() OVER (ORDER BY Price) - 1 AS position,
				COUNT(*) OVER () - 1 AS last_position
		FROM planes_working
		WHERE Price IS NOT NULL
),
price_summary AS (
		SELECT
				AVG(Price) AS avg_price,
				MIN(Price) AS min_price,
				MAX(Price) AS max_price,
				SUM(Price * MAX(0, 1 - ABS(position - 0.25 * last_position))) AS q1,
				SUM(Price * MAX(0, 1 - ABS(position - 0.5 * last_position))) AS median,
				SUM(Price * MAX(0, 1 - ABS(position - 0.75 * last_position))) AS q3
		FROM ranked_prices
)
SELECT ROUND(avg_price,2) AS average, min_price, max_price, q1, median, q3, q3 - q1 AS iqr
FROM price_summary;


-- Lets add in some categories for flight prices, We will set 3500 as the lower threshold and 15,000 for the upper
SELECT Price,
		CASE
				WHEN Price < 3500 THEN 'Cheap'
				WHEN Price > 15000 THEN 'Expensive'
				WHEN Price IS NULL THEN 'Unknown'
				ELSE 'Regular'
		END AS Price_Category
FROM planes_working;
 
ALTER TABLE planes_working ADD COLUMN Price_Category TEXT;
 
UPDATE planes_working
SET Price_Category = CASE
				WHEN Price < 3500 THEN 'Cheap'
				WHEN Price > 15000 THEN 'Expensive'
				WHEN Price IS NULL THEN 'Unknown'
				ELSE 'Regular'
END;
 
 
-- We can use our arrival times and durations to backfill departure times for 247 missing values
SELECT * 
FROM planes_working
WHERE Dep_Time IS NULL
		AND Arrival_Time IS NOT NULL
		AND duration_minutes IS NOT NULL;

-- Similarly for 190 rows of missing values of Arrival Time
SELECT * 
FROM planes_working
WHERE Dep_Time IS  NOT NULL
		AND Arrival_Time IS NULL
		AND duration_minutes IS NOT NULL;

-- And 201 rows of missing values for duations (minutes and hours)
SELECT * 
FROM planes_working
WHERE Dep_Time IS  NOT NULL
		AND Arrival_Time IS NOT NULL
		AND duration_minutes IS NULL;

-- Quick check to observe the results
SELECT Dep_Time, Arrival_Time, duration_minutes,
time(Arrival_Time, '-' || duration_minutes || ' minutes') AS new_dep_time
FROM planes_working
WHERE Dep_Time IS NULL
		AND Arrival_Time IS NOT NULL
		AND duration_minutes IS NOT NULL;

-- Now lets write the updates
UPDATE planes_working
SET Dep_Time = time(Arrival_Time, '-' || duration_minutes || ' minutes')
WHERE Dep_Time IS NULL
		AND Arrival_Time IS NOT NULL
		AND duration_minutes IS NOT NULL;
		
-- Repeat for the other two missing columns
-- Quick check to observe the results
SELECT Dep_Time, Arrival_Time, duration_minutes,
time(Dep_Time, '+' || duration_minutes || ' minutes') AS new_arr_time
FROM planes_working
WHERE Dep_Time IS NOT NULL
		AND Arrival_Time IS NULL
		AND duration_minutes IS NOT NULL;

-- Now lets write the updates
UPDATE planes_working
SET Arrival_Time = time(Dep_Time, '+' || duration_minutes || ' minutes')
WHERE Dep_Time IS NOT NULL
		AND Arrival_Time IS NULL
		AND duration_minutes IS NOT NULL;

		
-- Quick check to observe the results, adding in stops = 0 as a condition since layovers may push the dudration over 24hours and we cannot confidently impute
SELECT
		Dep_Time,
		Arrival_Time,
		duration_minutes,
		(
        CAST(strftime('%s', Arrival_Time) AS INTEGER)
        - CAST(strftime('%s', Dep_Time) AS INTEGER)
        + 86400
		) % 86400 / 60.0 AS new_duration_minutes
FROM planes_working
WHERE Dep_Time IS NOT NULL
		AND Arrival_Time IS NOT NULL
		AND duration_minutes IS NULL
		AND Total_Stops = 0;

-- Now lets write the updates
UPDATE planes_working
SET duration_minutes = (
        CAST(strftime('%s', Arrival_Time) AS INTEGER)
        - CAST(strftime('%s', Dep_Time) AS INTEGER)
        + 86400
		) % 86400 / 60.0
WHERE Dep_Time IS NOT NULL
		AND Arrival_Time IS NOT NULL
		AND duration_minutes IS NULL
		AND Total_Stops = 0;
UPDATE planes_working
SET duration_hours = ROUND(duration_minutes / 60.0, 2)
WHERE Dep_Time IS NOT NULL
		AND Arrival_Time IS NOT NULL
		AND Total_Stops = 0;
		

-- Recall that we cleaned out some dates that were in our Arrival Times. We actually can use that to fill in some missing values of our Date of Journey, and subracting the durations. 
-- As we prematurely cleaned that, we can recover those by making use of our raw dataset
SELECT p.ROWID, p.*, o.Arrival_Time AS original_arr_time
FROM planes_working AS p
LEFT JOIN planes AS o
ON o.ROWID = p.ROWID
WHERE p.duration_minutes IS NULL
		AND p.Dep_Time IS NOT NULL
		AND p.Arrival_Time IS NOT NULL
		AND length(o.Arrival_Time) > 5
		AND p.Date_of_Journey IS NOT NULL;
-- As you can see there are still 66 rows we can complete the arrival times for since we have the Dates in their arrival times, we will now extract this information

-- Let's preview what that looks like
WITH dates AS (
		SELECT
				p.ROWID AS working_rowid,
				printf(
						'%04d-%02d-%02d',
						CAST(substr(o.Date_of_Journey, -4) AS INTEGER),
						p.month,
						p.day_of_month
						) || ' ' || p.Dep_Time AS departure_datetime,
				printf(
						'%04d-%02d-%02d',
						CAST(substr(o.Date_of_Journey, -4) AS INTEGER),
						CASE lower(substr(trim(o.Arrival_Time), -3))
								WHEN 'jan' THEN 1
								WHEN 'feb' THEN 2
								WHEN 'mar' THEN 3
								WHEN 'apr' THEN 4
								WHEN 'may' THEN 5
								WHEN 'jun' THEN 6
								WHEN 'jul' THEN 7
								WHEN 'aug' THEN 8
								WHEN 'sep' THEN 9
								WHEN 'oct' THEN 10
								WHEN 'nov' THEN 11
								WHEN 'dec' THEN 12
						END,
						CAST(substr(o.Arrival_Time, 7) AS INTEGER)
						) || ' ' || p.Arrival_Time AS arrival_datetime
		FROM planes_working AS p
		JOIN planes AS o ON o.ROWID = p.ROWID
		WHERE p.duration_minutes IS NULL
				AND p.Dep_Time IS NOT NULL
				AND p.Arrival_Time IS NOT NULL
				AND length(o.Arrival_Time) > 5
				AND p.Date_of_Journey IS NOT NULL
)
SELECT
		p.ROWID,
		p.*,
		o.Arrival_Time AS original_arr_time,
		ROUND(
			(julianday(d.arrival_datetime)
			- julianday(d.departure_datetime)) * 1440
		) AS new_duration_minutes
FROM planes_working AS p
JOIN dates AS d ON d.working_rowid = p.ROWID
LEFT JOIN planes AS o ON o.ROWID = p.ROWID;


-- After a quick observation we have 4 results that returned negative, so we will ommit those from the update 
WITH dates AS (
		SELECT
				p.ROWID AS working_rowid,
				printf(
						'%04d-%02d-%02d',
						CAST(substr(o.Date_of_Journey, -4) AS INTEGER),
						p.month,
						p.day_of_month
						) || ' ' || p.Dep_Time AS departure_datetime,
				printf(
						'%04d-%02d-%02d',
						CAST(substr(o.Date_of_Journey, -4) AS INTEGER),
						CASE lower(substr(trim(o.Arrival_Time), -3))
								WHEN 'jan' THEN 1
								WHEN 'feb' THEN 2
								WHEN 'mar' THEN 3
								WHEN 'apr' THEN 4
								WHEN 'may' THEN 5
								WHEN 'jun' THEN 6
								WHEN 'jul' THEN 7
								WHEN 'aug' THEN 8
								WHEN 'sep' THEN 9
								WHEN 'oct' THEN 10
								WHEN 'nov' THEN 11
								WHEN 'dec' THEN 12
						END,
						CAST(substr(o.Arrival_Time, 7) AS INTEGER)
						) || ' ' || p.Arrival_Time AS arrival_datetime
		FROM planes_working AS p
		JOIN planes AS o ON o.ROWID = p.ROWID
		WHERE p.duration_minutes IS NULL
				AND p.Dep_Time IS NOT NULL
				AND p.Arrival_Time IS NOT NULL
				AND length(o.Arrival_Time) > 5
				AND p.Date_of_Journey IS NOT NULL
		),
		durations AS (
				SELECT
						working_rowid,
						ROUND(
								(julianday(arrival_datetime)
								- julianday(departure_datetime)) * 1440
						) AS new_duration_minutes
				FROM dates
)
UPDATE planes_working AS p
SET duration_minutes = CAST(d.new_duration_minutes AS INTEGER)
FROM durations AS d
WHERE p.ROWID = d.working_rowid
		AND p.duration_minutes IS NULL
		AND d.new_duration_minutes > 0;
UPDATE planes_working
SET duration_hours = ROUND(duration_minutes / 60.0, 2)
WHERE duration_minutes IS NOT NULL
		AND duration_hours IS NULL;



-- One final addition,  we can add in missing routes for direct flights where we have the source and destination, but only for those without any layovers
WITH airport_mapping AS (
		SELECT Source AS location,
				substr(trim(Route), 1, 3) AS airport_code
		FROM planes_working
		WHERE Source IS NOT NULL 
				AND Route IS NOT NULL

		UNION

		SELECT Destination AS location,
				substr(trim(Route), -3) AS airport_code
		FROM planes_working
		WHERE Destination IS NOT NULL 
				AND Route IS NOT NULL
),
unique_mapping AS (
		SELECT location, MIN(airport_code) AS airport_code
		FROM airport_mapping
		GROUP BY location
		HAVING COUNT(DISTINCT airport_code) = 1
)
SELECT
		p.ROWID,
		p.Source,
		p.Destination,
		p.Route,
		s.airport_code || ' -> ' || d.airport_code AS new_route
FROM planes_working AS p
JOIN unique_mapping AS s ON s.location = p.Source
JOIN unique_mapping AS d ON d.location = p.Destination
WHERE p.Route IS NULL
		AND p.Total_Stops = 0;

  
 -- Now lets update that 
WITH source_mapping AS (
		SELECT
				Source,
				MIN(substr(Route, 1, 3)) AS airport_code
		FROM planes_working
		WHERE Route IS NOT NULL
		GROUP BY Source
		HAVING COUNT(DISTINCT substr(Route, 1, 3)) = 1
),
destination_mapping AS (
		SELECT
				Destination,
				MIN(substr(trim(Route), -3)) AS airport_code
		FROM planes_working
		WHERE Route IS NOT NULL
		GROUP BY Destination
		HAVING COUNT(DISTINCT substr(trim(Route), -3)) = 1
)
UPDATE planes_working
SET Route = (
		SELECT s.airport_code || ' -> ' || d.airport_code
		FROM source_mapping AS s
		CROSS JOIN destination_mapping AS d
		WHERE s.Source = planes_working.Source
				AND d.Destination = planes_working.Destination
)
WHERE Route IS NULL
		AND Source IN (SELECT Source FROM source_mapping)
		AND Destination IN (SELECT Destination FROM destination_mapping)
		AND Total_Stops = 0;
		
-- Lets view our new cleaned Data 
SELECT * FROM planes_working LIMIT 25;