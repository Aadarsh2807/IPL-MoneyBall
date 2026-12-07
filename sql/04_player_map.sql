-- =====================================================================
-- 04_player_map.sql : link auction names to ball-by-ball names
-- The auction files say "Virat Kohli"; the ball-by-ball data says "V Kohli".
-- Matching rules, best first:
--   1. exact same name
--   2. same first initial + same surname, played for the buying team that season, only one such player
--   3. same first initial + same rare surname, and only one such player exists
--   4. same rare surname, played for the buying team that season, and only one such player
--   0. a hand-made fix from data/raw/name_fixes.csv beats all of the above
-- =====================================================================
USE ipl_moneyball;

-- Hand-made fixes for names the rules cannot match (e.g. "Varun Chakravarthy" = "CV Varun")
DROP TABLE IF EXISTS name_fixes;
CREATE TABLE name_fixes (auction_name VARCHAR(100) PRIMARY KEY, cricsheet_name VARCHAR(100));
LOAD DATA LOCAL INFILE 'data/raw/name_fixes.csv'
INTO TABLE name_fixes
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(auction_name, @c)
SET cricsheet_name = TRIM(TRAILING '\r' FROM @c);

-- Every player in the ball-by-ball data, with the team and season they played for
DROP TABLE IF EXISTS cric_players;
CREATE TABLE cric_players AS
SELECT DISTINCT b.season, t.team_code, b.player,
       LEFT(b.player, 1)                  AS initial,
       SUBSTRING_INDEX(b.player, ' ', -1) AS surname
FROM (
    SELECT season, batter      AS player, batting_team AS team FROM balls
    UNION SELECT season, non_striker, batting_team FROM balls
    UNION SELECT season, bowler,      bowling_team FROM balls
) b
JOIN team_alias t ON t.alias = b.team;

-- Candidate matches for every auction name, each with a priority (1 = best)
DROP TABLE IF EXISTS player_map;
CREATE TABLE player_map AS
WITH auction_names AS (
    SELECT DISTINCT player, team_code, year,
           LEFT(player, 1)                  AS initial,
           SUBSTRING_INDEX(player, ' ', -1) AS surname
    FROM auction
),
names AS (
    SELECT DISTINCT player, initial, surname FROM cric_players
),
candidates AS (
    -- rule 0: hand-made fix
    SELECT a.player AS auction_name, a.year, f.cricsheet_name, 0 AS priority
    FROM auction_names a JOIN name_fixes f ON f.auction_name = a.player
    UNION ALL
    -- rule 1: exact name
    SELECT a.player, a.year, n.player, 1
    FROM auction_names a JOIN names n ON n.player = a.player
    UNION ALL
    -- rule 2: initial + surname, played for the buying team that season, and only one such player
    SELECT a.player, a.year, MIN(c.player), 2
    FROM auction_names a
    JOIN cric_players c ON c.initial = a.initial AND c.surname = a.surname
                       AND c.team_code = a.team_code AND c.season = a.year
    GROUP BY a.player, a.year
    HAVING COUNT(DISTINCT c.player) = 1
    UNION ALL
    -- rule 3: initial + surname, only one such player, and the surname is rare
    --         (otherwise "Sonu Yadav" would match "SA Yadav", who is Suryakumar)
    SELECT a.player, a.year, MIN(n.player), 3
    FROM auction_names a
    JOIN names n ON n.initial = a.initial AND n.surname = a.surname
    WHERE a.surname IN (SELECT surname FROM names GROUP BY surname HAVING COUNT(*) <= 3)
    GROUP BY a.player, a.year
    HAVING COUNT(DISTINCT n.player) = 1
    UNION ALL
    -- rule 4: same surname only, played for the buying team that season, only one such player,
    --         and the surname is rare (common ones like Singh or Sharma would match the wrong person)
    SELECT a.player, a.year, MIN(c.player), 4
    FROM auction_names a
    JOIN cric_players c ON c.surname = a.surname
                       AND c.team_code = a.team_code AND c.season = a.year
    WHERE a.surname IN (SELECT surname FROM names GROUP BY surname HAVING COUNT(*) <= 3)
    GROUP BY a.player, a.year
    HAVING COUNT(DISTINCT c.player) = 1
),
best AS (
    -- keep the best candidate for each auction name ...
    SELECT auction_name, year, cricsheet_name, priority,
           ROW_NUMBER() OVER (PARTITION BY auction_name, year ORDER BY priority) AS rn
    FROM candidates
),
one_to_one AS (
    -- ... and if two auction names point at the same player, keep only the stronger match
    SELECT auction_name, year, cricsheet_name, priority,
           ROW_NUMBER() OVER (PARTITION BY cricsheet_name, year ORDER BY priority) AS rn2
    FROM best
    WHERE rn = 1
)
SELECT auction_name, year, cricsheet_name, priority AS match_rule
FROM one_to_one
WHERE rn2 = 1;

-- Quick check: how many auction buys were matched, and by which rule
SELECT COALESCE(CONCAT('rule ', m.match_rule), 'not matched') AS matched_by,
       COUNT(*) AS auction_rows
FROM auction a
LEFT JOIN player_map m ON m.auction_name = a.player AND m.year = a.year
GROUP BY matched_by
ORDER BY matched_by;
