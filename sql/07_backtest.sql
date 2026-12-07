-- =====================================================================
-- 07_backtest.sql : would the Moneyball rule have beaten the big spenders?
--
-- For every past auction, using ONLY data from before that auction:
--   Moneyball 10 = proven performers (score >= 85 in each of the last two seasons),
--                  cheapest first, then the rest by last season's score
--   Costliest 10 = the 10 most expensive buys in the same auction
-- A "hit" = the player finished in the top 25% that season.
-- The pool is every auction buy who played the season before, so both
-- lists choose from the same players.
-- =====================================================================
USE ipl_moneyball;

-- ---------- View 8: the backtest picks ----------
CREATE OR REPLACE VIEW backtest_picks AS
WITH pool AS (
    SELECT a.year,
           a.player,
           a.team_code,
           a.price_cr,
           prev.impact_score                AS score_last_season,
           COALESCE(prev2.impact_score, 0)  AS score_two_seasons_ago,
           CASE WHEN nxt.quartile = 1 THEN 1 ELSE 0 END AS hit
    FROM auction a
    JOIN player_map m          ON m.auction_name = a.player AND m.year = a.year
    JOIN player_impact prev    ON prev.player  = m.cricsheet_name AND prev.season  = a.year - 1
    LEFT JOIN player_impact prev2 ON prev2.player = m.cricsheet_name AND prev2.season = a.year - 2
    LEFT JOIN player_impact nxt   ON nxt.player   = m.cricsheet_name AND nxt.season   = a.year
    WHERE a.acquired = 'auction'
)
SELECT *,
       ROW_NUMBER() OVER (PARTITION BY year
                          ORDER BY (score_last_season >= 85 AND score_two_seasons_ago >= 85) DESC,
                                   price_cr ASC, score_last_season DESC) AS moneyball_rank,
       ROW_NUMBER() OVER (PARTITION BY year
                          ORDER BY price_cr DESC, score_last_season DESC) AS price_rank
FROM pool;

-- ---------- Result per auction ----------
CREATE OR REPLACE VIEW backtest_results AS
SELECT year,
       SUM(moneyball_rank <= 10 AND hit = 1)                         AS moneyball_hits,
       ROUND(SUM(CASE WHEN moneyball_rank <= 10 THEN price_cr END), 1) AS moneyball_cost_cr,
       SUM(price_rank <= 10 AND hit = 1)                             AS costliest_hits,
       ROUND(SUM(CASE WHEN price_rank <= 10 THEN price_cr END), 1)   AS costliest_cost_cr
FROM backtest_picks
GROUP BY year;

SELECT * FROM backtest_results ORDER BY year;

-- ---------- Totals: training auctions vs test auctions ----------
SELECT CASE WHEN year <= 2022 THEN 'train (2013-2022)' ELSE 'test (2023-2025)' END AS split,
       SUM(moneyball_hits)    AS moneyball_hits,
       SUM(moneyball_cost_cr) AS moneyball_cost_cr,
       SUM(costliest_hits)    AS costliest_hits,
       SUM(costliest_cost_cr) AS costliest_cost_cr,
       ROUND(100 * SUM(moneyball_hits)  / SUM(moneyball_cost_cr), 1) AS moneyball_hits_per_100cr,
       ROUND(100 * SUM(costliest_hits)  / SUM(costliest_cost_cr), 1) AS costliest_hits_per_100cr
FROM backtest_results
GROUP BY split
ORDER BY split DESC;
