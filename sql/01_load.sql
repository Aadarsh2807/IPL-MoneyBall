-- =====================================================================
-- 01_load.sql : create the database and load the raw CSV files
-- Run from the repository root so the relative paths below work:
--   mysql -u root -p --local-infile=1 < sql/01_load.sql
-- (In MySQL Workbench, replace data/raw/ with the full folder path.)
-- =====================================================================

DROP DATABASE IF EXISTS ipl_moneyball;
CREATE DATABASE ipl_moneyball;
USE ipl_moneyball;

-- ---------- 1. Ball-by-ball data (one row per ball, 2008 onwards) ----------
CREATE TABLE deliveries (
  match_id      BIGINT,
  innings       INT,
  over_no       INT,          -- 0 = first over, 19 = last over
  ball_no       INT,
  batter        VARCHAR(100),
  bowler        VARCHAR(100),
  non_striker   VARCHAR(100),
  extra_type    VARCHAR(30),  -- NULL for a normal ball, else 'wides', 'noballs', 'byes', 'legbyes'
  batsman_run   INT,
  extras_run    INT,
  total_run     INT,
  is_wicket     INT,          -- 1 if a wicket fell on this ball
  player_out    VARCHAR(100),
  kind          VARCHAR(40),  -- how the batter got out: caught, bowled, run out ...
  fielders      VARCHAR(200),
  batting_team  VARCHAR(100)
);

LOAD DATA LOCAL INFILE 'data/raw/ball_by_ball.csv'
INTO TABLE deliveries
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(match_id, innings, over_no, ball_no, batter, bowler, non_striker, @extra_type,
 batsman_run, extras_run, total_run, is_wicket, @player_out, @kind, @fielders, @batting_team)
SET extra_type   = NULLIF(@extra_type, ''),
    player_out   = NULLIF(@player_out, 'NA'),
    kind         = NULLIF(@kind, 'NA'),
    fielders     = NULLIF(@fielders, 'NA'),
    batting_team = TRIM(TRAILING '\r' FROM @batting_team);

-- ---------- 2. Match information (one row per match) ----------
CREATE TABLE matches (
  match_id       BIGINT PRIMARY KEY,
  team1          VARCHAR(100),
  team2          VARCHAR(100),
  match_date     DATE,
  season         INT,
  toss_winner    VARCHAR(100),
  toss_decision  VARCHAR(20),
  result         VARCHAR(20),
  winner         VARCHAR(100),
  player_of_match VARCHAR(100),
  venue          VARCHAR(200),
  city           VARCHAR(100)
);

LOAD DATA LOCAL INFILE 'data/raw/match_info.csv'
INTO TABLE matches
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'      -- this file uses Windows line endings
IGNORE 1 LINES
(match_id, team1, team2, match_date, toss_winner, toss_decision, result, @eliminator,
 @winner, player_of_match, venue, city, @team1_players, @team2_players)
SET season = YEAR(match_date),
    winner = NULLIF(@winner, 'NA');

-- ---------- 3. Team name aliases (old names and short codes -> one code) ----------
CREATE TABLE team_alias (
  alias     VARCHAR(100) PRIMARY KEY,
  team_code VARCHAR(10)
);

LOAD DATA LOCAL INFILE 'data/raw/team_alias.csv'
INTO TABLE team_alias
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(alias, @code)
SET team_code = TRIM(TRAILING '\r' FROM @code);

-- ---------- 4. Auction files: each source has its own layout ----------
-- 2013-2022: amount in rupees
CREATE TABLE raw_auction_2013_2022 (
  player VARCHAR(100), role VARCHAR(40), amount BIGINT, team VARCHAR(100),
  year INT, origin VARCHAR(20)
);
LOAD DATA LOCAL INFILE 'data/raw/auction_2013_2022.csv'
INTO TABLE raw_auction_2013_2022
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(player, role, amount, team, @year, @origin)
SET year = NULLIF(@year, ''), origin = TRIM(TRAILING '\r' FROM @origin);

-- 2023: price in crore; 'Retained' players and unsold players are marked
CREATE TABLE raw_auction_2023 (
  player VARCHAR(100), base_price VARCHAR(20), role VARCHAR(40),
  cost_cr DECIMAL(6,2), team VARCHAR(100)
);
LOAD DATA LOCAL INFILE 'data/raw/auction_2023.csv'
INTO TABLE raw_auction_2023
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(@idx, player, base_price, role, @cost_cr, @cost_usd, @squad_2022, @team)
SET cost_cr = NULLIF(@cost_cr, ''), team = TRIM(TRAILING '\r' FROM @team);

-- 2024: price in rupees
CREATE TABLE raw_auction_2024 (
  player VARCHAR(100), origin VARCHAR(20), role VARCHAR(40), team VARCHAR(100), price BIGINT
);
LOAD DATA LOCAL INFILE 'data/raw/auction_2024.csv'
INTO TABLE raw_auction_2024
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(player, origin, role, team, @price)
SET price = TRIM(TRAILING '\r' FROM @price);

-- 2025 mega auction: price in crore; base '-' means retained, sold 'TBA' means unsold
CREATE TABLE raw_auction_2025 (
  player VARCHAR(100), team VARCHAR(20), role VARCHAR(20), base VARCHAR(10), sold VARCHAR(10)
);
LOAD DATA LOCAL INFILE 'data/raw/auction_2025.csv'
INTO TABLE raw_auction_2025
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(@player, team, role, base, @sold)
SET player = REPLACE(@player, _utf8mb4 0xC2A0, ' '),   -- a few names have a hidden non-breaking space
    sold   = TRIM(TRAILING '\r' FROM @sold);

-- Quick check: how many rows landed in each table
SELECT 'deliveries' AS tbl, COUNT(*) AS row_count FROM deliveries
UNION ALL SELECT 'matches', COUNT(*) FROM matches
UNION ALL SELECT 'auction 2013-2022', COUNT(*) FROM raw_auction_2013_2022
UNION ALL SELECT 'auction 2023', COUNT(*) FROM raw_auction_2023
UNION ALL SELECT 'auction 2024', COUNT(*) FROM raw_auction_2024
UNION ALL SELECT 'auction 2025', COUNT(*) FROM raw_auction_2025;
