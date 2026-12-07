-- =====================================================================
-- 02_clean.sql : turn the raw tables into clean, analysis-ready ones
--   auction : every player bought at an auction, one layout, price in crore
--   balls   : every ball with season, phase and bowling team added
-- =====================================================================
USE ipl_moneyball;

-- ---------- 1. One clean auction table from four different source layouts ----------
DROP TABLE IF EXISTS auction;
CREATE TABLE auction AS
SELECT TRIM(player) AS player, role, team_code, year, price_cr, acquired
FROM (
    -- 2013-2022: every row is an auction buy, amount is in rupees
    SELECT r.player,
           r.role,
           t.team_code,
           r.year,
           ROUND(r.amount / 10000000, 2) AS price_cr,   -- 1 crore = 1,00,00,000 rupees
           'auction' AS acquired
    FROM raw_auction_2013_2022 r
    JOIN team_alias t ON t.alias = r.team
    WHERE r.year IS NOT NULL

    UNION ALL
    -- 2023: keep only players who were sold (not retained, not unsold)
    SELECT r.player, r.role, t.team_code, 2023, r.cost_cr, 'auction'
    FROM raw_auction_2023 r
    JOIN team_alias t ON t.alias = r.team
    WHERE r.base_price <> 'Retained' AND r.cost_cr IS NOT NULL

    UNION ALL
    -- 2024: price is in rupees
    SELECT r.player, r.role, t.team_code, 2024, ROUND(r.price / 10000000, 2), 'auction'
    FROM raw_auction_2024 r
    JOIN team_alias t ON t.alias = r.team

    UNION ALL
    -- 2025 mega auction: base '-' means the team retained the player before the auction
    SELECT r.player, r.role, t.team_code, 2025, CAST(r.sold AS DECIMAL(6,2)),
           CASE WHEN r.base = '-' THEN 'retained' ELSE 'auction' END
    FROM raw_auction_2025 r
    JOIN team_alias t ON t.alias = r.team
    WHERE r.sold REGEXP '^[0-9.]+$'      -- skips 'TBA' and 'Unsold'
) x;

-- Give every role the same spelling
UPDATE auction SET role = CASE
    WHEN UPPER(role) IN ('BATSMAN', 'BATTER', 'BAT')                 THEN 'Batter'
    WHEN UPPER(role) IN ('BOWLER', 'BOWL')                           THEN 'Bowler'
    WHEN UPPER(role) IN ('ALL-ROUNDER', 'AR')                        THEN 'All-rounder'
    WHEN UPPER(role) IN ('WICKET KEEPER', 'WICKETKEEPER', 'WICKET-KEEPER', 'WK') THEN 'Wicketkeeper'
    ELSE role END;

-- ---------- 2. View 1: every ball tagged with season, phase and bowling team ----------
-- Phases: overs 1-6 powerplay, 7-15 middle, 16-20 death (over_no starts at 0).
CREATE OR REPLACE VIEW balls AS
SELECT d.*,
       m.season,
       CASE WHEN d.batting_team = m.team1 THEN m.team2 ELSE m.team1 END AS bowling_team,
       CASE WHEN d.over_no < 6  THEN 'powerplay'
            WHEN d.over_no < 15 THEN 'middle'
            ELSE 'death' END AS phase
FROM deliveries d
JOIN matches m ON m.match_id = d.match_id
WHERE d.innings IN (1, 2);          -- leave out super overs

-- Quick check: auction buys per year
SELECT year, acquired, COUNT(*) AS players, ROUND(SUM(price_cr), 1) AS total_spent_cr
FROM auction
GROUP BY year, acquired
ORDER BY year, acquired;
