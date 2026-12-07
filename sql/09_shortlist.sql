-- =====================================================================
-- 09_shortlist.sql : who to buy at the IPL 2027 auction (16 Dec 2026, Goa)
-- Only players who are really in the auction pool (retained players can't be bought).
-- Proven performers first (score >= 85 in each of the last two seasons), then the
-- best two-season average. Players with only one recent season are flagged.
-- Needs 08_auction_2027_pool.sql (run_all.sh runs it first).
-- =====================================================================
USE ipl_moneyball;

CREATE OR REPLACE VIEW next_auction_shortlist AS
WITH latest_season AS (
    SELECT MAX(season) AS season FROM matches
),
last_team AS (
    -- the team each player last played for (to show "released by ...")
    SELECT player, team_code, season,
           ROW_NUMBER() OVER (PARTITION BY player ORDER BY season DESC) AS rn
    FROM cric_players
),
last_price AS (
    -- the most recent price any team paid (auction or retention)
    SELECT m.cricsheet_name, a.price_cr,
           ROW_NUMBER() OVER (PARTITION BY m.cricsheet_name ORDER BY a.year DESC) AS rn
    FROM auction a
    JOIN player_map m ON m.auction_name = a.player AND m.year = a.year
),
scored AS (
    -- impact score in each of the last two seasons (NULL = did not play)
    SELECT p.player,
           p.role,
           p.base_price_lakh / 100.0 AS base_price_cr,
           m.cricsheet_name,
           MAX(CASE WHEN i.season = ls.season     THEN i.impact_score END) AS score_last_season,
           MAX(CASE WHEN i.season = ls.season - 1 THEN i.impact_score END) AS score_two_seasons_ago,
           ROUND(AVG(i.impact_score), 1) AS two_season_avg,
           COUNT(i.season)               AS seasons_played
    FROM auction_2027_pool p
    JOIN pool_map m          ON m.pool_name = p.player
    CROSS JOIN latest_season ls
    JOIN player_impact i     ON i.player = m.cricsheet_name
                            AND i.season BETWEEN ls.season - 1 AND ls.season
    GROUP BY p.player, p.role, p.base_price_lakh, m.cricsheet_name
)
SELECT ROW_NUMBER() OVER (ORDER BY
           COALESCE(s.score_last_season >= 85 AND s.score_two_seasons_ago >= 85, 0) DESC,  -- proven first
           s.two_season_avg DESC) AS pick_order,
       s.player, s.role, s.base_price_cr,
       s.score_last_season, s.score_two_seasons_ago, s.two_season_avg, s.seasons_played,
       COALESCE(s.score_last_season >= 85 AND s.score_two_seasons_ago >= 85, 0) AS proven,
       lt.team_code AS last_ipl_team,
       lt.season    AS last_ipl_season,
       lp.price_cr  AS last_price_cr
FROM scored s
LEFT JOIN last_team lt  ON lt.player = s.cricsheet_name AND lt.rn = 1
LEFT JOIN last_price lp ON lp.cricsheet_name = s.cricsheet_name AND lp.rn = 1
WHERE s.two_season_avg >= 70;   -- strong on average over the last two seasons

-- How many players in the pool pass the full "proven" rule? (answer for 2027: zero,
-- because teams retained every proven performer)
SELECT SUM(proven) AS proven_in_pool, COUNT(*) AS strong_in_pool FROM next_auction_shortlist;

SELECT * FROM next_auction_shortlist ORDER BY pick_order;
