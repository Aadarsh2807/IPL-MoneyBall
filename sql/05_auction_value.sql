-- =====================================================================
-- 05_auction_value.sql : the "Steal or Overpaid" board
-- For every auction buy: what did the team pay, and how did the player
-- actually perform in the season they were bought for?
-- =====================================================================
USE ipl_moneyball;

-- ---------- View 6: Steal / Fair / Overpaid for every auction buy ----------
--   price_quartile 1 = the most expensive 25% of buys in that auction
--   Steal    = top-25% impact, bought in the cheaper half of that auction
--   Overpaid = one of the most expensive 25%, but bottom-half impact or did not play
CREATE OR REPLACE VIEW auction_value AS
WITH priced AS (
    SELECT a.*,
           m.cricsheet_name,
           NTILE(4) OVER (PARTITION BY a.year ORDER BY a.price_cr DESC) AS price_quartile
    FROM auction a
    LEFT JOIN player_map m ON m.auction_name = a.player AND m.year = a.year
    WHERE a.acquired = 'auction'
)
SELECT p.year,
       p.player,
       p.team_code,
       p.role,
       p.price_cr,
       p.price_quartile,
       i.impact_score,
       i.quartile AS impact_quartile,
       ROUND(i.impact_score / p.price_cr, 1) AS score_per_crore,
       CASE WHEN i.quartile = 1 AND p.price_quartile IN (3, 4)                   THEN 'Steal'
            WHEN p.price_quartile = 1 AND (i.quartile IN (3, 4) OR i.player IS NULL) THEN 'Overpaid'
            ELSE 'Fair' END AS verdict
FROM priced p
LEFT JOIN player_impact i ON i.player = p.cricsheet_name AND i.season = p.year;

-- Quick check: how many Steals and Overpaid buys per auction
SELECT year,
       SUM(verdict = 'Steal')    AS steals,
       SUM(verdict = 'Overpaid') AS overpaid,
       ROUND(SUM(CASE WHEN verdict = 'Overpaid' THEN price_cr ELSE 0 END), 1) AS crore_on_overpaid
FROM auction_value
GROUP BY year
ORDER BY year;
