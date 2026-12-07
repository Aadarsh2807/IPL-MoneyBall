-- =====================================================================
-- 08_auction_2027_pool.sql : the real IPL 2027 auction pool (16 Dec 2026, Goa)
-- Retained players are NOT in this list, so a team can only buy from it.
-- Source: the official 282-player shortlist (data/raw/auction_2027_pool.csv)
-- =====================================================================
USE ipl_moneyball;

DROP TABLE IF EXISTS auction_2027_pool;
CREATE TABLE auction_2027_pool (player VARCHAR(100), role VARCHAR(30), base_price_lakh INT);
LOAD DATA LOCAL INFILE 'data/raw/auction_2027_pool.csv'
INTO TABLE auction_2027_pool
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(player, role, @b)
SET base_price_lakh = TRIM(TRAILING '\r' FROM @b);

-- Link each pool name to its ball-by-ball name. Rules, best first:
--   0. hand-made fix        1. same name already linked in a past auction
--   2. exact same name      3. same initial + rare surname, only one such player
DROP TABLE IF EXISTS pool_map;
CREATE TABLE pool_map AS
WITH names AS (
    SELECT DISTINCT player, initial, surname FROM cric_players
),
candidates AS (
    SELECT p.player AS pool_name, f.cricsheet_name, 0 AS priority
    FROM auction_2027_pool p JOIN name_fixes f ON f.auction_name = p.player
    UNION ALL
    SELECT p.player, MAX(m.cricsheet_name), 1
    FROM auction_2027_pool p JOIN player_map m ON m.auction_name = p.player
    GROUP BY p.player
    UNION ALL
    SELECT p.player, n.player, 2
    FROM auction_2027_pool p JOIN names n ON n.player = p.player
    UNION ALL
    SELECT p.player, MIN(n.player), 3
    FROM auction_2027_pool p
    JOIN names n ON n.initial = LEFT(p.player, 1)
                AND n.surname = SUBSTRING_INDEX(p.player, ' ', -1)
    WHERE n.surname IN (SELECT surname FROM names GROUP BY surname HAVING COUNT(*) <= 3)
    GROUP BY p.player
    HAVING COUNT(DISTINCT n.player) = 1
),
best AS (
    SELECT pool_name, cricsheet_name, priority,
           ROW_NUMBER() OVER (PARTITION BY pool_name ORDER BY priority) AS rn
    FROM candidates
)
SELECT pool_name, cricsheet_name, priority AS match_rule
FROM best WHERE rn = 1;
