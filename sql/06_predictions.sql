-- =====================================================================
-- 06_predictions.sql : predict next season's high-impact players and
-- measure how often the prediction is right
--
-- The rule ("proven performer"):
--   impact score >= 85 in BOTH of the last two seasons  ->  predict high impact next season
-- "High impact" = top 25% of all players that season (quartile 1).
-- The cut-off 85 was picked using seasons 2009-2022 only (query A below),
-- then tested on 2023-2026, which the rule never saw (query B).
-- =====================================================================
USE ipl_moneyball;

-- ---------- View 7: one row per player per season they could be predicted for ----------
-- Everyone who played last season is included. If they did not play this
-- season, they count as "not high impact" (a team would have wasted the pick).
CREATE OR REPLACE VIEW predictions AS
SELECT prev.season + 1                     AS season,
       prev.player,
       prev.impact_score                   AS score_last_season,
       COALESCE(prev2.impact_score, 0)     AS score_two_seasons_ago,
       CASE WHEN cur.quartile = 1 THEN 1 ELSE 0 END AS actual_high
FROM player_impact prev
LEFT JOIN player_impact prev2 ON prev2.player = prev.player AND prev2.season = prev.season - 1
LEFT JOIN player_impact cur   ON cur.player   = prev.player AND cur.season   = prev.season + 1
WHERE prev.season < (SELECT MAX(season) FROM matches);

-- ---------- Query A: choose the cut-off on the TRAINING seasons only (2009-2022) ----------
WITH cutoffs AS (
    SELECT 70 AS cutoff UNION ALL SELECT 75 UNION ALL SELECT 80 UNION ALL SELECT 85 UNION ALL SELECT 90
)
SELECT c.cutoff,
       SUM(p.score_last_season >= c.cutoff AND p.score_two_seasons_ago >= c.cutoff) AS players_flagged,
       ROUND(SUM(p.score_last_season >= c.cutoff AND p.score_two_seasons_ago >= c.cutoff AND p.actual_high = 1)
             / SUM(p.score_last_season >= c.cutoff AND p.score_two_seasons_ago >= c.cutoff), 3) AS precision_score
FROM predictions p
CROSS JOIN cutoffs c
WHERE p.season <= 2022
GROUP BY c.cutoff
ORDER BY c.cutoff;
-- 90 is slightly more precise but flags very few players; 85 keeps a usable shortlist.

-- ---------- Query B: the confusion matrix and metrics, train vs test ----------
CREATE OR REPLACE VIEW prediction_metrics AS
WITH scored AS (
    SELECT season,
           CASE WHEN season <= 2022 THEN 'train (2009-2022)' ELSE 'test (2023-2026)' END AS split,
           CASE WHEN score_last_season >= 85 AND score_two_seasons_ago >= 85 THEN 1 ELSE 0 END AS predicted_high,
           actual_high
    FROM predictions
)
SELECT split,
       COUNT(*)                                        AS players,
       SUM(predicted_high = 1 AND actual_high = 1)     AS true_pos,
       SUM(predicted_high = 1 AND actual_high = 0)     AS false_pos,
       SUM(predicted_high = 0 AND actual_high = 1)     AS false_neg,
       SUM(predicted_high = 0 AND actual_high = 0)     AS true_neg,
       ROUND(SUM(predicted_high = actual_high) / COUNT(*), 3)                          AS accuracy,
       ROUND(SUM(predicted_high = 1 AND actual_high = 1) / SUM(predicted_high = 1), 3) AS precision_score,
       ROUND(SUM(predicted_high = 1 AND actual_high = 1) / SUM(actual_high = 1), 3)    AS recall_score,
       ROUND(AVG(actual_high), 3)                      AS base_rate,        -- precision of picking at random
       ROUND(1 - AVG(actual_high), 3)                  AS always_no_accuracy -- accuracy of predicting "no" for everyone
FROM scored
GROUP BY split;

SELECT * FROM prediction_metrics ORDER BY split DESC;
