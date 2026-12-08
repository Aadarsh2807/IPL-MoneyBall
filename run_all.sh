#!/usr/bin/env bash
# Runs every SQL file in order and exports the results to outputs/ as CSV.
# Usage (from the repository root):  ./run_all.sh            (MySQL user root, asks for password)
#                                    MYSQL_USER=me ./run_all.sh
set -e
USER_NAME="${MYSQL_USER:-root}"
MYSQL="mysql -u $USER_NAME ${MYSQL_PWD:+} --local-infile=1 --default-character-set=utf8mb4"

for f in sql/0*.sql; do
  echo "Running $f"
  $MYSQL < "$f" > /dev/null
done

mkdir -p outputs
export_csv () {   # $1 = output file, $2 = query
  $MYSQL -B -e "$2" ipl_moneyball | sed 's/\t/,/g' > "outputs/$1"
  echo "Wrote outputs/$1"
}
export_csv prediction_metrics.csv     "SELECT * FROM prediction_metrics ORDER BY split DESC"
export_csv backtest_results.csv       "SELECT * FROM backtest_results ORDER BY year"
export_csv backtest_picks.csv         "SELECT year, player, team_code, price_cr, score_last_season, score_two_seasons_ago, hit, moneyball_rank, price_rank FROM backtest_picks WHERE moneyball_rank <= 10 OR price_rank <= 10 ORDER BY year, moneyball_rank"
export_csv auction_value.csv          "SELECT * FROM auction_value ORDER BY year, price_cr DESC"
export_csv next_auction_shortlist.csv "SELECT * FROM next_auction_shortlist ORDER BY pick_order"
export_csv auction_2027_pool_scored.csv "SELECT p.*, m.cricsheet_name FROM auction_2027_pool p LEFT JOIN pool_map m ON m.pool_name = p.player ORDER BY p.base_price_lakh DESC, p.player"
export_csv player_impact.csv          "SELECT * FROM player_impact ORDER BY season, impact_rank"
echo "Done."
