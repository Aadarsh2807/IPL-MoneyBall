# Step-by-step guide: run it, then explain it

Total time: about 1 hour to run, about 1 day to learn well enough to explain.

---

## Part A: run the project (about 45 minutes, once)

### Step 1. Install the tools (20 min)
1. Install **MySQL 8 Server** and **MySQL Workbench** (in MySQL Installer pick the Server too, not "Client only"): https://dev.mysql.com/downloads/
2. Install **Python 3**: https://www.python.org/downloads/ (on Windows, tick "Add Python to PATH")
3. Install **Git**: https://git-scm.com/downloads

### Step 2. Get the code (2 min)
```
git clone https://github.com/Aadarsh2807/IPL-MoneyBall.git
cd IPL-MoneyBall
```

### Step 3. Allow MySQL to load CSV files (2 min)
In MySQL Workbench, run:
```sql
SET GLOBAL local_infile = 1;
```

### Step 4. Run the SQL (10 min)
Mac or Linux:
```
./run_all.sh
```
Windows (Command Prompt, inside the IPL-MoneyBall folder). First tell Windows where MySQL is
(change 8.0 to your version if needed; check `C:\Program Files\MySQL\`):
```
set PATH=%PATH%;C:\Program Files\MySQL\MySQL Server 8.0\bin
```
Then run these 9 lines one at a time (type your root password each time):
```
mysql -u root -p --local-infile=1 < sql/01_load.sql
mysql -u root -p --local-infile=1 < sql/02_clean.sql
mysql -u root -p --local-infile=1 < sql/03_impact.sql
mysql -u root -p --local-infile=1 < sql/04_player_map.sql
mysql -u root -p --local-infile=1 < sql/05_auction_value.sql
mysql -u root -p --local-infile=1 < sql/06_predictions.sql
mysql -u root -p --local-infile=1 < sql/07_backtest.sql
mysql -u root -p --local-infile=1 < sql/08_auction_2027_pool.sql
mysql -u root -p --local-infile=1 < sql/09_shortlist.sql
```
The `outputs/` folder already holds the results, so if this step gives trouble you can still do Step 5.

### Step 5. Draw the charts with Python (3 min)
```
python -m pip install -r requirements.txt
python charts.py
```
You get 3 pictures in `outputs/`:

| File | What it shows |
|---|---|
| `chart1_money_vs_hits.png` | Smart picks: Rs 117 cr for 9 top performers. Costliest picks: Rs 291 cr for 11. |
| `chart2_rule_vs_random.png` | The rule is right 44.4% of the time; a random pick 20.5%. |
| `chart3_2027_shortlist.png` | Top 5 released players for the IPL 2027 auction. |

### Step 6. Open the web page (2 min)
```
python -m streamlit run app.py
```
Your browser opens the page. To put it online for free: push to GitHub, then go to https://share.streamlit.io, sign in with GitHub, pick this repo and `app.py`, click Deploy. You get a link to put on your resume.

---

## Part B: learn it (1 day)

| Time | Learn | File |
|---|---|---|
| 1 hour | The story: what problem, what result (Part C below) | README.md |
| 2 hours | Loading and cleaning data | `sql/01_load.sql`, `sql/02_clean.sql` |
| 2 hours | The impact score (the core idea) | `sql/03_impact.sql` |
| 1 hour | Steal / Overpaid board | `sql/05_auction_value.sql` |
| 1 hour | The rule, precision, confusion matrix | `sql/06_predictions.sql` |
| 1 hour | Backtest + 2027 shortlist | `sql/07_backtest.sql`, `sql/09_shortlist.sql` |
| 30 min | The Python charts | `charts.py` (Part D below) |
| 30 min | The web page | `app.py` (same pandas ideas + `st.` lines that show things) |
| 30 min | Say Part C out loud 3 times | |

---

## Part C: the 30-second explanation

> "IPL teams spend crores on big names. I loaded every ball since 2008 into MySQL
> and gave every player a score each season, comparing them with an average player
> in the same phase of the innings. My rule: buy players who were in the top 25%
> two seasons in a row, cheapest first. I tested it on the 2023 to 2025 auctions.
> The rule's picks cost Rs 117 crore and gave 9 top performers. The 10 costliest
> buys cost Rs 291 crore and gave 11. So about 2x the performance per crore.
> Then I used Python and matplotlib to draw the results."

---

## Part D: the Python, line by line

`charts.py` has only 3 ideas. Learn these and you can explain all of it.

| Line | What it means in plain words |
|---|---|
| `import pandas as pd` | Bring in pandas, a tool that reads tables. |
| `import matplotlib.pyplot as plt` | Bring in matplotlib, a tool that draws charts. |
| `bt = pd.read_csv("outputs/backtest_results.csv")` | Open the CSV that SQL made, as a table called `bt`. |
| `bt = bt[bt["year"] >= 2023]` | Keep only rows where year is 2023 or later. Same as SQL `WHERE year >= 2023`. |
| `bt["moneyball_cost_cr"].sum()` | Add up one column. Same as SQL `SUM(moneyball_cost_cr)`. |
| `plt.bar(names, values)` | Draw a bar chart: names on the bottom, values as bar heights. |
| `plt.barh(...)` | Same, but bars go sideways (good for long player names). |
| `plt.title("...")` | Put a title on the chart. |
| `plt.savefig("file.png")` | Save the chart as a picture. |
| `st.metric(...)`, `st.dataframe(...)`, `st.bar_chart(...)` | In `app.py`: show a big number, a table, a bar chart on the web page. |
| `st.selectbox(...)` | A dropdown to pick a player. |

**Why Python and not only SQL?** SQL does all the analysis. Python only reads the
finished results and draws charts, because SQL can't draw pictures.

---

## Part E: questions you will be asked

| Question | Your answer |
|---|---|
| Why precision and not accuracy? | Only about 1 in 5 players becomes a top performer. Saying "no" to everyone already gets 79.5% accuracy, so accuracy hides how good the rule is. Precision asks: when I say "buy", how often am I right? 44.4% vs 20.5% for a random pick. |
| What is a window function? | A function that looks at other rows without collapsing them, e.g. `RANK() OVER (PARTITION BY season ORDER BY score DESC)` ranks players within each season. |
| Why compare by phase? | Scoring 8 an over in the powerplay is normal; in the death overs it's good bowling. Comparing with the average in the same phase is fair. |
| How did you avoid cheating in the test? | For each auction I used only seasons played before it. The rule was tuned on 2009-2022 and tested on 2023-2026. |
| Why is no 2027 pool player "proven"? | Teams retained every player who was top 25% in both 2025 and 2026. So I ranked the released players by their 2-season average. |
| What does pandas `read_csv` do? | Opens a CSV file as a table so Python can use it. |
