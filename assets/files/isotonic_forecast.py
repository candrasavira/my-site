"""Forecast weekly search interest for the six provinces and test which factors really help.

Run after build_database.py:
    python scripts/forecast.py select     compare models on the development year
    python scripts/forecast.py final      score the chosen model on the holdout year and forecast ahead

Method
- The newest three weeks are not comparable, so a forecast for next week is really 4 weeks ahead.
  Everything is therefore tested 4 to 15 weeks ahead, which covers the next 12 calendar weeks.
- Rolling origin: at each past week the model is refitted using only what was known then.
- Development year picks the model. The holdout year is scored once, afterwards.
- The target is the index divided by its own 52-week average, so provinces can be pooled.
"""
import pathlib
import sqlite3
import sys

import numpy as np
import pandas as pd
from sklearn.linear_model import Ridge
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

ROOT = pathlib.Path(__file__).resolve().parent.parent
DB, OUT = ROOT / "isotonic.db", ROOT / "powerbi"
HORIZONS = range(4, 16)
ALPHA = 100.0          # ridge penalty, fixed in advance

MOMENTUM = ["recent4", "recent13", "national4"]
RAMADAN = ["ramadan_share", "eid_week"]
RACE = ["brand_race_week"]
SEASON = ["sin1", "cos1", "sin2", "cos2"]
HEAT = ["usual_heat"]            # average for this time of year in earlier years: known in advance
ACTUAL_HEAT = ["actual_heat"]    # not known in advance: shows the most that heat could add

MODELS = {
    "recent level": MOMENTUM,
    "recent level + Ramadan": MOMENTUM + RAMADAN,
    "recent level + race weeks": MOMENTUM + RACE,
    "recent level + season": MOMENTUM + SEASON,
    "recent level + usual heat": MOMENTUM + HEAT,
    "recent level + actual heat (not usable)": MOMENTUM + ACTUAL_HEAT,
    "Ramadan + race weeks only": RAMADAN + RACE,
    "recent level + Ramadan + race weeks": MOMENTUM + RAMADAN + RACE,
    "everything usable": MOMENTUM + RAMADAN + RACE + SEASON + HEAT,
}
# Picked on the development year, before the holdout year was scored. "everything usable" is level with it
# there (8.88 against 8.89 points), so the simpler model was kept. It was not changed after seeing the holdout.
CHOSEN = "recent level + season"
BASELINES = ["52-week average", "same week last year"]


def load():
    with sqlite3.connect(DB) as con:
        df = pd.read_sql("SELECT * FROM v_province_week ORDER BY geo_code, week_start", con,
                         parse_dates=["week_start"])
        nat = pd.read_sql("SELECT week_start, category_index AS nat FROM fact_search_week WHERE geo_code = 'ID'",
                          con, parse_dates=["week_start"])
    df = df.merge(nat, on="week_start", how="left")
    # Hide the weeks that are not comparable from every calculation.
    df.loc[df.is_comparable == 0, ["category_index", "nat", "avg_52wk", "avg_4wk"]] = np.nan
    return df


def make_pairs(df):
    """One row per province, origin week and horizon, holding only facts known at the origin."""
    parts = []
    for geo, g in df.groupby("geo_code"):
        g = g.reset_index(drop=True)
        y = g.category_index
        origin = pd.DataFrame({
            "i": g.index, "origin": g.week_start, "base": g.avg_52wk,
            "recent4": y.rolling(4).mean() / g.avg_52wk - 1,
            "recent13": y.rolling(13).mean() / g.avg_52wk - 1,
            "national4": g.nat.rolling(4).mean() / g.nat.rolling(52).mean() - 1,
        }).dropna()
        angle = 2 * np.pi * g.week_start.dt.dayofyear / 365.25
        anomaly = g.temp_max_c - g.temp_max_c[:52].mean()  # first year only, so no future data leaks in
        target = pd.DataFrame({
            "i_t": g.index, "week_start": g.week_start, "actual": y,
            "ramadan_share": g.ramadan_days / 7, "eid_week": g.eid_week, "brand_race_week": g.brand_race_week,
            "sin1": np.sin(angle), "cos1": np.cos(angle), "sin2": np.sin(2 * angle), "cos2": np.cos(2 * angle),
            "actual_heat": anomaly,
            "usual_heat": pd.concat([anomaly.shift(52 * k) for k in (1, 2, 3, 4)], axis=1).mean(axis=1),
            "last_year": y.shift(52),
        })
        for h in HORIZONS:
            p = origin.assign(h=h, i_t=origin.i + h).merge(target, on="i_t")
            parts.append(p.assign(geo_code=geo, province_name=g.province_name[0]))
    pairs = pd.concat(parts, ignore_index=True)
    pairs["ratio"] = pairs.actual / pairs.base - 1
    return pairs


def predict_at(pairs, origin, features):
    """Fit on weeks already observed at the origin, then predict the weeks after it."""
    train = pairs[(pairs.week_start <= origin) & pairs.actual.notna()].dropna(subset=features)
    test = pairs[pairs.origin == origin].dropna(subset=features)
    model = make_pipeline(StandardScaler(), Ridge(alpha=ALPHA)).fit(train[features], train.ratio)
    return pd.Series(test.base * (1 + model.predict(test[features])), index=test.index)


def backtest(pairs, start, end, models):
    """Predictions for every target week from start to end, from every origin 4 to 15 weeks before it."""
    test = pairs[pairs.week_start.between(start, end)].copy()
    for name, features in models.items():
        test[name] = pd.concat([predict_at(pairs, o, features) for o in sorted(test.origin.unique())]
                               ).reindex(test.index)
    test["52-week average"] = test.base
    test["same week last year"] = test.last_year
    return test


def misses(test, names):
    return pd.DataFrame({n: (test.actual - test[n]).abs() for n in names})


def main(stage):
    df = load()
    pairs = make_pairs(df)
    last = df.loc[df.is_comparable == 1, "week_start"].max()
    hold_start, dev_start = last - pd.Timedelta(weeks=51), last - pd.Timedelta(weeks=103)
    if stage == "select":
        test = backtest(pairs, dev_start, hold_start - pd.Timedelta(weeks=1), MODELS)
        names = BASELINES + list(MODELS)
        m = misses(test, names)
        table = m.groupby(test.province_name).mean().T
        table["all"] = m.mean()
        table["vs 52-week average %"] = 100 * (table["all"] / table.loc["52-week average", "all"] - 1)
        print(f"Development year {dev_start.date()} to {(hold_start - pd.Timedelta(weeks=1)).date()}, mean miss")
        print(table.round(2).to_string())
        return

    # Final stage. Rule set before looking at the holdout year: use the model with the lowest
    # development miss, but fall back to the 52-week average if it does not win on the holdout year.
    names = BASELINES + list(MODELS)
    dev = backtest(pairs, dev_start, hold_start - pd.Timedelta(weeks=1), {CHOSEN: MODELS[CHOSEN]})
    hold = backtest(pairs, hold_start, last, MODELS)
    m = misses(hold, names)
    dev_m = misses(backtest(pairs, dev_start, hold_start - pd.Timedelta(weeks=1), MODELS), names)
    score = pd.DataFrame({"development_miss": dev_m.mean(), "holdout_miss": m.mean()})
    base = score.loc["52-week average"]
    score["development_vs_average_pct"] = 100 * (score.development_miss / base.development_miss - 1)
    score["holdout_vs_average_pct"] = 100 * (score.holdout_miss / base.holdout_miss - 1)
    score["chosen_on_development"] = [int(n == CHOSEN) for n in score.index]
    print(f"Holdout year {hold_start.date()} to {last.date()}")
    print(score.round(2).to_string())

    # Neighbouring weeks are related, so resample 8-week blocks of calendar weeks.
    diff = (m[CHOSEN] - m["52-week average"]).groupby(hold.week_start).mean()
    rng, n = np.random.default_rng(1), len(diff)
    starts = rng.integers(0, n, (5000, n // 8 + 1))
    idx = ((starts[:, :, None] + np.arange(8)) % n).reshape(5000, -1)[:, :n]
    lo, hi = np.percentile(diff.to_numpy()[idx].mean(axis=1), [5, 95])
    print(f"Chosen minus average, holdout: {diff.mean():+.2f} points, 90% interval {lo:+.2f} to {hi:+.2f}")

    by_prov = m.groupby(hold.province_name).mean()[["52-week average", CHOSEN]]
    block = hold.assign(block=(hold.h - 4) // 4).groupby(["province_name", "origin", "block"])
    full = block.week_start.transform("size") == 4
    four = hold[full].assign(block=(hold.h - 4) // 4).groupby(["province_name", "origin", "block"])[
        ["actual", "52-week average", CHOSEN]].mean()
    for col in ("52-week average", CHOSEN):
        by_prov[f"4-week mean: {col}"] = (four.actual - four[col]).abs().groupby("province_name").mean()
    by_prov["average level"] = hold.groupby("province_name").actual.mean()
    print(by_prov.round(2).to_string())

    use = CHOSEN if score.holdout_miss[CHOSEN] < base.holdout_miss else "52-week average"
    print("Used for the forecast:", use)

    # 80% range: spread of past misses, relative to the 52-week average, for each province.
    rel = lambda t: (t.actual - t[use]) / t.base
    q_dev = rel(dev).groupby(dev.province_name).quantile([.1, .9]).unstack()
    cover = rel(hold).between(hold.province_name.map(q_dev[.1]), hold.province_name.map(q_dev[.9]))
    print(f"80% range built on the development year covered {100 * cover.mean():.0f}% of the holdout year")
    print((100 * cover.groupby(hold.province_name).mean()).round(0).to_string())
    both = pd.concat([dev, hold])
    q = rel(both).groupby(both.province_name).quantile([.1, .9]).unstack()

    ahead = pairs[pairs.origin == last].copy()
    ahead["forecast"] = ahead.base if use == "52-week average" else predict_at(pairs, last, MODELS[use])
    ahead["low"] = (ahead.forecast + ahead.base * ahead.province_name.map(q[.1])).clip(0)
    ahead["high"] = ahead.forecast + ahead.base * ahead.province_name.map(q[.9])
    ahead["vs_52wk_average_pct"] = 100 * (ahead.forecast / ahead.base - 1)
    ahead["model"] = use
    cols = ["geo_code", "province_name", "week_start", "h", "forecast", "low", "high", "vs_52wk_average_pct", "model"]
    ahead = ahead[cols].rename(columns={"h": "weeks_ahead"})
    ahead[["forecast", "low", "high", "vs_52wk_average_pct"]] = ahead[
        ["forecast", "low", "high", "vs_52wk_average_pct"]].round(2)
    print(ahead.pivot(index="week_start", columns="geo_code", values="vs_52wk_average_pct").to_string())
    ahead.week_start = ahead.week_start.dt.strftime("%Y-%m-%d")
    score = score.round(2).rename_axis("model").reset_index()
    with sqlite3.connect(DB) as con:
        ahead.to_sql("forecast_week", con, if_exists="replace", index=False)
        score.to_sql("model_score", con, if_exists="replace", index=False)
    OUT.mkdir(exist_ok=True)
    ahead.to_csv(OUT / "forecast_week.csv", index=False, encoding="utf-8-sig")
    score.to_csv(OUT / "model_score.csv", index=False, encoding="utf-8-sig")


if __name__ == "__main__":
    main(sys.argv[1])
