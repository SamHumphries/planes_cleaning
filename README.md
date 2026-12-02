# Cleaning flight data with SQLite and Python

This project uses a 10,660-row flight fare dataset supplied by my tutor for a data cleaning exercise. The working file appears to be a modified version of [Plane ticket price, uploaded by Ibrahim Elsayed on Kaggle](https://www.kaggle.com/datasets/ibrahimelsayed182/plane-ticket-price). The results in this repository are based on the tutor-provided version.

I cleaned the same input in two independent workflows. The SQLite script rebuilds a clean working table from the raw input. The Python notebook uses pandas to remove duplicates, standardize fields, recover missing values from related flight details, and check the results.

## Results

Removing **134 exact duplicates** left **10,526 records**. Across the 11 original fields, the number of missing values fell from **3,624 to 1,513**. Three changes account for the reduction of 2,111. Other journey details supplied **1,515** missing values, **589** missing entries were labelled `No Info`, and the removed duplicates contained **7** missing values.

| Missing values by field | Original | After removing duplicates | After cleaning |
|---|---:|---:|---:|
| Airline | 427 | 427 | 427 |
| Date of journey | 322 | 316 | 183 |
| Source | 187 | 187 | 5 |
| Destination | 347 | 347 | 5 |
| Route | 256 | 256 | 170 |
| Departure time | 260 | 260 | 13 |
| Arrival time | 194 | 194 | 4 |
| Duration | 214 | 214 | 84 |
| Total stops | 212 | 212 | 7 |
| Additional information | 589 | 589 | 0 |
| Price | 616 | 615 | 615 |
| **Total missing values** | **3,624** | **3,617** | **1,513** |
| **Rows in dataset** | **10,660** | **10,526** | **10,526** |

Both workflows produced the same row count and final missing-value counts for these fields. The duration comparison uses the original duration text and the cleaned duration in minutes. Derived fields are excluded from the totals so that, for example, a single missing journey date is counted only once.

## Cleaning decisions

**Duplicates and airlines.** Rows counted as duplicates when all 11 original fields matched. The first copy was retained. Grouping flights by airline, source, destination, and departure time revealed too little evidence to assign a carrier confidently, so the 427 missing airline values were left as NULL.

**Source, destination, and route.** The first and last three letters of each route identify the departure and arrival airports. Existing records supplied the mapping between airport codes and city names. The arrival code `DEL` appeared under both `Delhi` and `New Delhi`. Standardizing the destination to `New Delhi` made it possible to recover all 342 missing destinations with a recorded route.

The same mapping worked in reverse for 86 direct flights with a missing route. Both endpoint codes were known and the stop count was zero. For connecting flights, the endpoints alone could not identify the layover airports.

**Total stops.** Labels such as `non-stop` and `2 stops` were converted to integer counts. Where the count was missing, the intermediate airports in the route supplied it. A route with three airport codes has one stop.

**Journey dates and times.** Some arrival times included a day and month. Using 2019 as the arrival year and subtracting the flight duration from the arrival timestamp recovered 133 departure dates. Separate columns for year, month, day of month, and weekday support grouping by date. The cleaned arrival field holds the clock time. Where one clock time was missing, adding the duration to departure or subtracting it from arrival supplied the other.

**Duration.** The cleaned table stores duration in whole minutes and decimal hours rounded to two places. For example, `4h 35m` becomes 275 minutes or 4.58 hours. Clock times alone were used to recover durations only for non-stop flights, allowing for travel across midnight. On a connecting journey, the same pair of clock times could represent five hours or 29 hours. Where both dates were available, subtracting the full timestamps accounted for those extra days. Only positive elapsed durations were retained in that step.

**Additional information and price.** The labels `No info`, `No Info`, and NULL were grouped under `No Info`, meaning that no additional detail was recorded. Both workflows kept missing fares blank. SQLite labels their price category `Unknown`, while pandas leaves the category blank. Both use the same thresholds for recorded fares.

| Price | Category |
|---|---|
| Below 3,500 | Cheap |
| 3,500 through 15,000, inclusive | Regular |
| Above 15,000 | Expensive |
| Missing | Unknown |

## Reproducing the results

The reported counts use the tutor-provided CSV. To reproduce them, place that file next to the notebook as `planes.csv`.

### SQLite

1. In DB Browser for SQLite, open your local database if it already contains the raw `planes` table. To start from the CSV, import `planes.csv` into a table named `planes`, use the header row for column names, import blank fields as NULL, and give `Price` a numeric type.
2. Run [planes_cleaning_script.sql](planes_cleaning_script.sql) from the beginning. Each run rebuilds `planes_working` from `planes`.
3. Run [planes_summary_scripts.sql](planes_summary_scripts.sql) to compare missing values in the original and cleaned tables.

### Python (pandas)

From the project directory, create the environment and install the notebook dependencies. The notebook was developed with Python 3.13.7.

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
```

Open [planes_cleaning.ipynb](planes_cleaning.ipynb) in VS Code, select the Python kernel from `.venv`, and run all cells. The notebook reads `planes.csv` relative to the project directory.
