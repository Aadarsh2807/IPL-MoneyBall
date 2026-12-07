-- =====================================================================
-- 08_shortlist.sql : the shortlist for the next auction (IPL 2027, 16 Dec 2026)
-- Same rule as the backtest: proven performers (score >= 85 in each of the
-- last two seasons), cheapest last known price first.
-- When the official auction list is published, keep only players on it.
-- =====================================================================
USE ipl_moneyball;

CREATE OR REPLACE VIEW next_auction_shortlist AS
WITH latest_season AS (
    SELECT MAX(season) AS season FROM matches
),
last_price AS (
    -- the most recent price any team paid (auction or retention) for each player
    SELECT m.cricsheet_name,
           a.price_cr,
           a.year,
           a.team_code,
           a.acquired,
           ROW_NUMBER() OVER (PARTITION BY m.cricsheet_name ORDER BY a.year DESC) AS rn
    FROM auction a
    JOIN player_map m ON m.auction_name = a.player AND m.year = a.year
)
SELECT ROW_NUMBER() OVER (ORDER BY COALESCE(lp.price_cr, 0), s1.impact_score DESC) AS pick_order,
       s1.player,
       s1.impact_score AS score_last_season,
       s2.impact_score AS score_two_seasons_ago,
       s1.batting_impact,
       s1.bowling_impact,
       lp.price_cr     AS last_price_cr,
       lp.year         AS last_price_year,
       lp.team_code    AS last_team,
       lp.acquired     AS last_acquired
FROM player_impact s1
JOIN latest_season ls  ON s1.season = ls.season
JOIN player_impact s2  ON s2.player = s1.player AND s2.season = s1.season - 1
LEFT JOIN last_price lp ON lp.cricsheet_name = s1.player AND lp.rn = 1
WHERE s1.impact_score >= 85
  AND s2.impact_score >= 85;

SELECT * FROM next_auction_shortlist ORDER BY pick_order;
