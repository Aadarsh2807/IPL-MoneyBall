# app.py : the web page for IPL Auction Moneyball
# Run it with:  streamlit run app.py      (opens in your browser)
# Needs:        pip install -r requirements.txt
#
# The analysis is done in MySQL (sql/ folder). That SQL writes CSV files to outputs/.
# This page only reads those CSV files with pandas and shows them.

import pandas as pd
import streamlit as st

st.set_page_config(page_title="IPL Auction Moneyball", page_icon="🏏", layout="centered")

# ---------- read the CSV files that the SQL made ----------
backtest   = pd.read_csv("outputs/backtest_results.csv")
values     = pd.read_csv("outputs/auction_value.csv")
metrics    = pd.read_csv("outputs/prediction_metrics.csv")
shortlist  = pd.read_csv("outputs/next_auction_shortlist.csv")
impact     = pd.read_csv("outputs/player_impact.csv")

st.title("🏏 IPL Auction Moneyball")
st.write("Teams pay crores for big names. A simple SQL rule finds players who perform "
         "almost as well for a fraction of the price.")

# ---------- 1. The proof ----------
st.header("1. The proof: last 3 auctions (2023-2025)")
test = backtest[backtest["year"] >= 2023]                 # same as SQL: WHERE year >= 2023
smart_cost  = round(test["moneyball_cost_cr"].sum())      # same as SQL: SUM(...)
costly_cost = round(test["costliest_cost_cr"].sum())
smart_hits  = test["moneyball_hits"].sum()
costly_hits = test["costliest_hits"].sum()

left, right = st.columns(2)
left.metric("Smart picks (SQL rule)", f"₹{smart_cost} cr")
left.write(f"found **{smart_hits}** top performers")
right.metric("10 costliest buys", f"₹{costly_cost} cr")
right.write(f"found **{costly_hits}** top performers")
saved = round(100 * (1 - smart_cost / costly_cost))
st.success(f"{saved}% less money for almost the same number of top performers.")

chart = pd.DataFrame({"Money spent (₹ crore)": [smart_cost, costly_cost]},
                     index=["Smart picks", "Costliest buys"])
st.bar_chart(chart, horizontal=True)

# ---------- 2. Bargains and flops ----------
st.header("2. Best bargains and costliest flops")
left, right = st.columns(2)
steals = values[values["verdict"] == "Steal"].sort_values("impact_score", ascending=False).head(5)
flops  = values[values["verdict"] == "Overpaid"].sort_values("price_cr", ascending=False).head(5)
nice_names = {"player": "Player", "year": "Auction", "price_cr": "Price (₹ cr)"}
left.subheader("Bought cheap, played like stars")
left.dataframe(steals[["player", "year", "price_cr"]].rename(columns=nice_names), hide_index=True)
right.subheader("Bought for crores, didn't deliver")
right.dataframe(flops[["player", "year", "price_cr"]].rename(columns=nice_names), hide_index=True)

# ---------- 3. Is the rule better than guessing? ----------
st.header("3. Is the rule better than guessing?")
row = metrics[metrics["split"].str.startswith("test")].iloc[0]
rule_pct   = round(row["precision_score"] * 100, 1)
random_pct = round(row["base_rate"] * 100, 1)
st.write(f"When the rule says **buy**, the player becomes a top performer **{rule_pct}%** of the time. "
         f"A random pick: **{random_pct}%**. Tested on seasons the rule never saw (2023-2026).")
st.bar_chart(pd.DataFrame({"% who became top performers": [rule_pct, random_pct]},
                          index=["Rule says buy", "Random pick"]), horizontal=True)

# ---------- 4. Who to buy in 2027 ----------
st.header("4. Who to buy at the IPL 2027 auction")
st.write("Only players in the official auction pool. Teams retained every proven performer, "
         "so these are the strongest players who were released.")
table = shortlist[["player", "role", "last_ipl_team", "base_price_cr", "two_season_avg"]]
table = table.rename(columns={"player": "Player", "role": "Role", "last_ipl_team": "Released by",
                              "base_price_cr": "Base price (₹ cr)", "two_season_avg": "Score (out of 100)"})
st.dataframe(table, hide_index=True)

# ---------- 5. Look up any player ----------
st.header("5. Look up any player")
name = st.selectbox("Pick a player", sorted(impact["player"].unique()), index=None,
                    placeholder="Type a name, e.g. V Kohli")
if name:
    one = impact[impact["player"] == name].set_index("season")
    st.line_chart(one["impact_score"])
    st.caption("Score out of 100 each season. 75+ means top 25% of all players that season.")

st.caption("Data: Cricsheet ball-by-ball (2008-2026) and public auction lists. "
           "Code: github.com/Aadarsh2807/IPL-MoneyBall")
