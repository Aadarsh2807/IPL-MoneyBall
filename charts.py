# charts.py : draws 3 simple charts from the CSV files that the SQL wrote to outputs/
# Run it with:  python charts.py
# Needs:        pip install pandas matplotlib

import pandas as pd                 # pandas reads CSV files into tables
import matplotlib.pyplot as plt     # matplotlib draws the charts

# ---------------------------------------------------------------
# Chart 1: smart picks vs costliest picks (2023, 2024, 2025 auctions)
# ---------------------------------------------------------------
bt = pd.read_csv("outputs/backtest_results.csv")    # one row per auction year
bt = bt[bt["year"] >= 2023]                          # keep the 3 test auctions

money = [round(bt["moneyball_cost_cr"].sum()), round(bt["costliest_cost_cr"].sum())]
hits  = [bt["moneyball_hits"].sum(),    bt["costliest_hits"].sum()]
names = ["Smart picks (SQL)", "Costliest picks"]

fig, (left, right) = plt.subplots(1, 2, figsize=(10, 4))   # two charts side by side
left.bar(names, money, color=["green", "grey"])
left.set_title("Money spent (Rs crore)")
right.bar(names, hits, color=["green", "grey"])
right.set_title("Top performers found")
fig.suptitle("2023-2025 auctions: almost the same results for much less money")
plt.tight_layout()
plt.savefig("outputs/chart1_money_vs_hits.png")
print("Smart picks:", money[0], "crore for", hits[0], "top performers")
print("Costliest:  ", money[1], "crore for", hits[1], "top performers")

# ---------------------------------------------------------------
# Chart 2: how often the rule is right vs a random pick (test seasons)
# ---------------------------------------------------------------
pm = pd.read_csv("outputs/prediction_metrics.csv")
test = pm[pm["split"].str.startswith("test")].iloc[0]     # the 2023-2026 row

values = [test["precision_score"] * 100, test["base_rate"] * 100]   # turn 0.444 into 44.4
plt.figure(figsize=(6, 4))
plt.bar(["Rule says 'buy'", "Random pick"], values, color=["green", "grey"])
plt.ylabel("% who became top performers")
plt.title("The rule is right about 2x as often as a random pick")
plt.savefig("outputs/chart2_rule_vs_random.png")
print("Rule right:", round(values[0], 1), "%   Random pick:", round(values[1], 1), "%")

# ---------------------------------------------------------------
# Chart 3: best players you can buy at the IPL 2027 auction
# ---------------------------------------------------------------
sl = pd.read_csv("outputs/next_auction_shortlist.csv")
top5 = sl.sort_values("pick_order").head(5)

plt.figure(figsize=(8, 4))
plt.barh(top5["player"], top5["two_season_avg"], color="green")
plt.gca().invert_yaxis()                     # number 1 at the top
plt.xlabel("Average score, 2025-2026 (out of 100)")
plt.title("IPL 2027 auction: top 5 released players")
plt.tight_layout()
plt.savefig("outputs/chart3_2027_shortlist.png")
print("Top 5 for 2027:", list(top5["player"]))

print("Done. Charts saved in the outputs folder.")
