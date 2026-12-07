-- =====================================================================
-- 03_impact.sql : score every player's impact in every season
-- Idea: compare each player with an average player in the SAME phase
-- (powerplay / middle / death) of the SAME season. Scoring 30 off 20
-- balls in the death overs is normal; doing it in the middle overs is
-- excellent. The phase average makes that fair.
-- Unit of impact = runs (runs added with the bat, runs saved with the ball).
-- =====================================================================
USE ipl_moneyball;

-- ---------- View 2: batting totals per player, season and phase ----------
-- Wides are not counted as balls faced.
CREATE OR REPLACE VIEW bat_phase AS
SELECT season,
       batter AS player,
       phase,
       SUM(batsman_run) AS runs,
       SUM(CASE WHEN extra_type LIKE '%wides%' THEN 0 ELSE 1 END) AS balls
FROM balls
GROUP BY season, batter, phase;

-- ---------- View 3: batting impact = runs above the phase average ----------
CREATE OR REPLACE VIEW bat_impact AS
WITH league AS (
    SELECT season, phase, SUM(runs) / SUM(balls) AS avg_runs_per_ball
    FROM bat_phase
    GROUP BY season, phase
)
SELECT b.season,
       b.player,
       SUM(b.runs)  AS runs,
       SUM(b.balls) AS balls_faced,
       ROUND(SUM(b.runs - b.balls * l.avg_runs_per_ball), 1) AS runs_above_avg
FROM bat_phase b
JOIN league l ON l.season = b.season AND l.phase = b.phase
GROUP BY b.season, b.player;

-- ---------- View 4a: bowling totals per player, season and phase ----------
-- Runs charged to the bowler = bat runs + wides + no-balls (not byes or leg-byes).
-- Legal balls = everything except wides and no-balls.
-- Wickets credited to the bowler = every dismissal except run outs and retirements.
CREATE OR REPLACE VIEW bowl_phase AS
SELECT season,
       bowler AS player,
       phase,
       SUM(CASE WHEN extra_type LIKE '%wides%' OR extra_type LIKE '%noballs%' THEN 0 ELSE 1 END) AS legal_balls,
       SUM(batsman_run
           + CASE WHEN extra_type LIKE '%wides%' OR extra_type LIKE '%noballs%' THEN extras_run ELSE 0 END) AS runs_conceded,
       SUM(CASE WHEN is_wicket = 1
                 AND kind NOT IN ('run out', 'retired hurt', 'retired out', 'obstructing the field')
                THEN 1 ELSE 0 END) AS wickets
FROM balls
GROUP BY season, bowler, phase;

-- ---------- View 4b: bowling impact = runs saved vs the phase average ----------
-- runs saved = (runs an average bowler would concede in those balls - runs actually conceded)
--            + (wickets x average runs a wicket costs in that phase)
CREATE OR REPLACE VIEW bowl_impact AS
WITH league AS (
    SELECT season, phase,
           SUM(runs_conceded) / SUM(legal_balls) AS avg_runs_per_ball,
           SUM(runs_conceded) / SUM(wickets)     AS avg_runs_per_wicket
    FROM bowl_phase
    GROUP BY season, phase
)
SELECT b.season,
       b.player,
       SUM(b.legal_balls)   AS balls_bowled,
       SUM(b.runs_conceded) AS runs_conceded,
       SUM(b.wickets)       AS wickets,
       ROUND(SUM(b.legal_balls * l.avg_runs_per_ball - b.runs_conceded
                 + b.wickets * l.avg_runs_per_wicket), 1) AS runs_saved
FROM bowl_phase b
JOIN league l ON l.season = b.season AND l.phase = b.phase
GROUP BY b.season, b.player;

-- ---------- View 5: one impact score per player-season, ranked and split into quartiles ----------
-- Batting and bowling runs are on different scales (good bowlers save more runs than good
-- batters add), so each skill is ranked against its own group first:
--   batting percentile = where the player sits among everyone who batted that season
--   bowling percentile = where the player sits among everyone who bowled that season
-- impact_score (0-100) = the better of the two, so a top batter and a top bowler both score high.
-- quartile 1 = top 25% of everyone who played that season.
-- Saved as a TABLE (not a view) so later queries don't recompute 2.9 lakh balls each time.
-- Re-run this file after loading a new season.
DROP TABLE IF EXISTS player_impact;
CREATE TABLE player_impact AS
WITH skills AS (
    SELECT p.season, p.player,
           bt.runs_above_avg AS batting_impact,
           bw.runs_saved     AS bowling_impact,
           PERCENT_RANK() OVER (PARTITION BY p.season, bt.runs_above_avg IS NULL ORDER BY bt.runs_above_avg) AS bat_pct,
           PERCENT_RANK() OVER (PARTITION BY p.season, bw.runs_saved IS NULL     ORDER BY bw.runs_saved)     AS bowl_pct
    FROM (SELECT season, player FROM bat_impact
          UNION
          SELECT season, player FROM bowl_impact) p
    LEFT JOIN bat_impact  bt ON bt.season = p.season AND bt.player = p.player
    LEFT JOIN bowl_impact bw ON bw.season = p.season AND bw.player = p.player
)
SELECT season,
       player,
       batting_impact,
       bowling_impact,
       ROUND(100 * GREATEST(CASE WHEN batting_impact IS NULL THEN 0 ELSE bat_pct END,
                            CASE WHEN bowling_impact IS NULL THEN 0 ELSE bowl_pct END), 1) AS impact_score,
       RANK()   OVER w AS impact_rank,
       NTILE(4) OVER w AS quartile
FROM skills
WINDOW w AS (PARTITION BY season ORDER BY
             GREATEST(CASE WHEN batting_impact IS NULL THEN 0 ELSE bat_pct END,
                      CASE WHEN bowling_impact IS NULL THEN 0 ELSE bowl_pct END) DESC);

ALTER TABLE player_impact ADD PRIMARY KEY (player, season);

-- Quick check: top 10 players of the latest season
SELECT season, impact_rank, player, batting_impact, bowling_impact, impact_score
FROM player_impact
WHERE season = (SELECT MAX(season) FROM matches)
ORDER BY impact_rank
LIMIT 10;
