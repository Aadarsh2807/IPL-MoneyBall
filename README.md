# IPL Auction Moneyball

**A SQL scouting engine that finds IPL players who deliver top performance for a fraction of the price.** It is backtested against the most expensive buys at every auction from 2013 to 2025.

Built with **MySQL** for all the analysis (8 SQL scripts, no Python), on public ball-by-ball data covering **19 IPL seasons (2008–2026), 1,243 matches and 295,732 balls**.

---

## The problem

Every IPL team gets a fixed purse at the auction. Prices follow fame and bidding wars, so:

- some ₹15 crore players flop, and
- some ₹30 lakh players win matches.

**Question:** using only data available *before* an auction, can SQL pick players who perform like the expensive ones but cost far less?

## Results

**Web page:** `streamlit run app.py` ([screenshot](outputs/web_page.png))

![Smart picks vs costliest picks](outputs/chart1_money_vs_hits.png)

All numbers below come straight from the SQL in this repo (`outputs/` has the CSVs).

### 1. Moneyball picks vs the 10 costliest buys

At every auction, both lists choose 10 players from the same pool. A "hit" is a player who finished in the top 25% that season.

| Auctions | Moneyball 10: hits | Moneyball 10: cost | Costliest 10: hits | Costliest 10: cost | Hits per ₹100 cr |
|---|---|---|---|---|---|
| Test: 2023–2025 (rule never saw these) | **9** | **₹117 cr** | 11 | ₹291 cr | **7.7 vs 3.8 (2.0x)** |
| Train: 2013–2022 | 19 | ₹203 cr | 24 | ₹605 cr | 9.4 vs 4.0 (2.4x) |

**In one line:** the Moneyball picks landed about 80% of the costliest players' hits for about 40% of the money, which is roughly **twice the value per crore**.

### 2. Predicting next season's high-impact players

Rule: a player with an impact score of **85 or more in each of the last two seasons** is predicted to be high impact next season.

| Seasons | Precision | Random-pick baseline | Recall | Accuracy | "Always no" accuracy |
|---|---|---|---|---|---|
| Test: 2023–2026 | **44.4%** | 20.5% | 16.9% | 78.6% | 79.5% |
| Train: 2009–2022 | 55.0% | 21.4% | 23.3% | 79.5% | 78.6% |

- **Precision is the headline.** When the rule flags a player, it's right 44% of the time, which is **2.2x better than picking at random**.
- **Accuracy is not.** Only about 1 in 5 players is high impact, so predicting "no" for everyone already scores about 79%. The rule's accuracy is about the same, which shows why accuracy alone is misleading here.
- **Recall is low on purpose.** The rule is strict, so a team risks fewer crores on wrong picks.

### 3. Steal or Overpaid board

Every auction buy from 2013 to 2025 is tagged by comparing price with how the player performed that season:

- **36 Steals** cost ₹18 crore in total. Examples: Jaydev Unadkat 2017 (₹0.30 cr), Axar Patel 2014 (₹0.75 cr), Tristan Stubbs 2024 (₹0.50 cr).
- **141 Overpaid buys** cost ₹883 crore. Examples: Rishabh Pant 2025 (₹27 cr, impact score 3.6 out of 100), Ishan Kishan 2022 (₹15.25 cr).

### 4. Shortlist for the IPL 2027 auction (16 Dec 2026)

Built from the **official 282-player IPL 2027 auction pool** (`data/raw/auction_2027_pool.csv`), so retained players are left out: a team can only buy from this list.

**Finding:** not one player in the pool passes the "proven" rule (top 25% in both 2025 and 2026). Teams retained every proven performer. So the shortlist ranks the released players by their average score over the last two seasons (70+ only):

| # | Player | Role | Base price | Released by | 2-season avg score |
|---|---|---|---|---|---|
| 1 | Allah Mohammad Ghazanfar | Bowler | ₹1.5 cr | MI | 87.9 (2026 only) |
| 2 | Trent Boult | Bowler | ₹2 cr | MI | 85.6 |
| 3 | Kusal Mendis | Wicketkeeper | ₹1 cr | GT | 77.6 (2025 only) |
| 4 | Kwena Maphaka | Bowler | ₹0.75 cr | RR | 77.0 (2025 only) |
| 5 | Pathum Nissanka | Batter | ₹0.75 cr | DC | 76.0 (2026 only) |

Full list (12 players): `outputs/next_auction_shortlist.csv`. Pool names linked to ball-by-ball names: `outputs/auction_2027_pool_scored.csv`.

---

## How the impact score works

1. **Split every innings into 3 phases:** powerplay (overs 1–6), middle (7–15) and death (16–20).
2. **Batting:** runs scored minus what an average batter would score in the same balls, *in the same phase and season*.
3. **Bowling:** runs an average bowler would concede in the same balls, minus runs actually conceded, plus each wicket valued at the average runs per wicket in that phase.
4. **Combine:** batters are ranked against batters and bowlers against bowlers (as percentiles), and the player keeps the better of the two. This gives an **impact score from 0 to 100**.
5. **Top 25%** of a season = "high impact".

Comparing within the phase is what makes it fair. 30 off 20 balls is normal at the death but excellent in the middle overs.

---

## Run it yourself (about 5 minutes)

**Needs:** MySQL 8.

```bash
git clone https://github.com/Aadarsh2807/IPL-MoneyBall.git
cd IPL-MoneyBall
./run_all.sh          # runs sql/01 ... sql/09, then writes outputs/*.csv
python -m pip install -r requirements.txt
python charts.py      # draws 3 charts into outputs/*.png
python -m streamlit run app.py  # opens the web page in your browser
```

New to this? Follow **[GUIDE.md](GUIDE.md)**: step-by-step setup, a 1-day learning plan, the Python explained line by line, and interview answers.

**On Windows with MySQL Workbench:** open each file in `sql/` in order, change `data/raw/` to your full folder path in files 01, 04 and 08, and run it. In Workbench's connection settings, under Advanced, add `OPT_LOCAL_INFILE=1`.

## What each file does

| File | What it does |
|---|---|
| `sql/01_load.sql` | Creates the database and loads the raw CSV files |
| `sql/02_clean.sql` | Merges four differently-shaped auction files into one table; tags every ball with season, phase and bowling team |
| `sql/03_impact.sql` | Batting and bowling impact vs the phase average, then the 0–100 impact score |
| `sql/04_player_map.sql` | Links auction names ("Virat Kohli") to ball-by-ball names ("V Kohli") |
| `sql/05_auction_value.sql` | Steal / Fair / Overpaid board |
| `sql/06_predictions.sql` | The prediction rule, choosing the cut-off on 2009–2022 data, and the confusion matrix |
| `sql/07_backtest.sql` | Moneyball 10 vs Costliest 10 at every auction |
| `sql/08_auction_2027_pool.sql` | Loads the official IPL 2027 auction pool and links names |
| `sql/09_shortlist.sql` | Shortlist for the 2027 auction, pool players only |
| `app.py` | The web page (Python + pandas + Streamlit): reads outputs/*.csv and shows the results, plus a player lookup |
| `charts.py` | Simple Python (pandas + matplotlib): reads outputs/*.csv, draws 3 charts |
| `GUIDE.md` | Step-by-step guide to run and explain the project |
| `run_all.sh` | Runs everything and exports the results to `outputs/` |

**SQL used:** JOINs, GROUP BY, CASE, CTEs (`WITH`), views, and window functions (`RANK`, `ROW_NUMBER`, `NTILE`, `PERCENT_RANK`).

## Keeping it fresh

There are no hardcoded numbers. To add a new season:

1. Download the latest `Ball_By_Ball_Match_Data.csv` and `Match_Info.csv` from [ritesh-ojha/IPL-DATASET](https://github.com/ritesh-ojha/IPL-DATASET). It is built from [Cricsheet](https://cricsheet.org/matches/) and updates automatically.
2. Replace the files in `data/raw/` and run `./run_all.sh`.

## Data sources

| Data | Source |
|---|---|
| Ball-by-ball data and match info, 2008–2026 | [Cricsheet](https://cricsheet.org/) via [ritesh-ojha/IPL-DATASET](https://github.com/ritesh-ojha/IPL-DATASET) |
| Auction prices 2013–2022 | [kalilurrahman/IPLAuctionData](https://github.com/kalilurrahman/IPLAuctionData) |
| Auction 2023 | [krish19024/IPL-Auction-Dataset](https://github.com/krish19024/IPL-Auction-Dataset) |
| Auction 2024 | [kumawatmanish05/IplAuction_2024Analysis](https://github.com/kumawatmanish05/IplAuction_2024Analysis) |
| Auction 2025 (mega auction and retentions) | [souvik1053/IPL-2025-Mega-Auction-Dataset](https://github.com/souvik1053/IPL-2025-Mega-Auction-Dataset) |
| IPL 2027 auction pool (282 players, base prices) | [khelnow.com shortlist](https://khelnow.com/cricket/ipl-2027-auction-players-shortlisted-202612) |

## Limitations (honest list)

- **Name matching:** 1,178 of 1,348 auction rows (87%) link to ball-by-ball names, using 4 SQL rules plus 30 hand fixes in `data/raw/name_fixes.csv`. Most unmatched players never played that season.
- **Players with no IPL history** can't be scored, so debutants are left out of the picks.
- **Fielding and captaincy** are not scored.
- **The 2026 auction (Dec 2025) file is not included yet,** so some "last price" values are from 2025.
- **The 2027 pool list comes from a news site** (khelnow.com, Dec 2026). Check it against the official IPL list before the auction.
- **Mini-auctions are small,** so a few of them have fewer than 20 players to choose from.
