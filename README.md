# Games Payments Analytics: Revenue Metrics Dashboard

> An end-to-end revenue analysis of a mobile game for product managers: **business questions → SQL (PostgreSQL) → data-quality checks → hypothesis check → Tableau Public dashboard → insights and recommendations.**

**Tools:** SQL (PostgreSQL, DBeaver; CTEs, window functions) · Tableau Public

[![Tableau Public](https://img.shields.io/badge/Tableau%20Public-live%20dashboard-E97627?logo=tableau&logoColor=white)](https://public.tableau.com/views/Final_project_17924557597330/SaaSBusinessAnalytics?:language=en-GB&:display_count=n&:origin=viz_share_link)
[![LinkedIn post](https://img.shields.io/badge/LinkedIn-project%20post-0A66C2?logo=linkedin)](https://www.linkedin.com/posts/hanna-karasova_dataanalytics-tableau-sql-activity-7520634326598836224-FxJZ?utm_source=share&utm_medium=member_desktop&rcm=ACoAACRX0ocB2F0rUctFq0hXskgN9evBRR6ItC8)

![Summary page of the Games Payments dashboard: five KPI cards, revenue and paid-user change factors, MRR, ARPPU and LTV, churn rates](summary.png)

> **Note:** This is an educational project completed as part of a data analytics course. The data comes from a training database (schema `project`), which is not public. User IDs are hashed strings. The dashboard on Tableau Public is available for viewing only.

## 📑 Contents

1. [Project overview](#1-project-overview)
2. [Business problem](#2-business-problem)
3. [Analytical questions](#3-analytical-questions)
4. [Data and limitations](#4-data-and-limitations)
5. [Approach](#5-approach)
6. [Key results](#6-key-results)
7. [Conclusions](#7-conclusions)
8. [Next steps](#8-next-steps)

[Repository contents](#repository-contents) · [Tools used](#tools-used) · [License](#license) · [Author](#author)

---

## 1. Project overview

A mobile game collects payments from its players, and the product team wants to follow the cash inflow and understand what changes it. I built the whole chain myself: wrote the SQL that turns raw payments into a user × month table, defined 13 revenue metrics, checked the data for problems, tested one hypothesis, and designed a four-page Tableau dashboard.

**Outcome:** an interactive dashboard (Summary, Overview, Growth, Churn) with one headline conclusion: **MRR grew 5.7x between March and December 2022, then stalled, because losses of payers and revenue caught up with new and returning payers.**

## 2. Business problem

Product managers need to see whether revenue is growing in a healthy way. A growing MRR can hide a problem: new payers may only replace the ones who leave, or existing payers may pay less over time.

**For whom:** (fictional) product managers of the game.
**Uncertainty to reduce:** is revenue growth driven by new payers, by existing payers paying more, by returning payers, or is it being eaten by lost payers, and when does it stop?

## 3. Analytical questions

1. Is revenue growing, and how fast?
2. **What drives the change:** new payers, existing payers paying more, returning payers, or lost payers?
3. Who is lost, how often, and when in their lifetime?
4. Where does the revenue come from (language, age, game)?

## 4. Data and limitations

| | |
|---|---|
| **Source tables** | `games_payments` (`user_id`, `game_name`, `payment_date`, `revenue_amount_usd`) and `games_paid_users` (`user_id`, `game_name`, `language`, `age`, `has_older_device_model`), schema `project` |
| **Grain of the output** | one row per user × month of payment |
| **Period** | March – December 2022 |
| **Size** | 383 paying users, 1,392 user-month rows, 21 columns, $63,141 total revenue |

**Columns of `revenue_metrics.csv`:** `payment_month`, `user_id`, `total_revenue` · helper months and revenue: `previous_calendar_month`, `next_calendar_month`, `previous_paid_month`, `next_paid_month`, `previous_paid_month_revenue` · metric flags and amounts: `new_mrr`, `new_paid_users`, `churned_revenue`, `churned_users`, `churn_month`, `expansion_revenue`, `contraction_revenue`, `back_from_churn_revenue`, `back_from_churn_users` · user attributes: `game_name`, `language`, `age`, `has_older_device_model`.

**Data-quality checks:** no duplicate `user_id` in `games_paid_users`; the row count after the `LEFT JOIN` is the same as before (1,392); no missing game, language or age.

**Limitations:**

- **Small base.** 383 users in total and 27–50 new payers per month, so single users move the percentages. English-speaking users have only 28 user-months, so their trends are not reliable. Age groups 30–34 and 35–44 are small too (20 and 10 payers in November).
- **One game dominates.** Game 3 accounts for 1,380 of 1,392 rows and 99.5% of revenue, so the game filter changes very little.
- **December is incomplete.** The data ends in December, so in the CSV all 189 December payers are marked as churned. The dashboard shows churn in the month *after* the last payment, so December churn (64 users) reflects November payers. December's own payers are not counted as churn.
- **March is not a "true" start.** The 43 "new" users in March are the first payers seen in the data, not necessarily new customers.
- **All revenue is treated as recurring.** The payments table has no subscription or one-off flag, so MRR equals total monthly revenue.
- **LT and LTV are simplified.** LT = 1 / churn rate and LTV = ARPPU × LT assume constant churn. LTV moves strongly with monthly churn (from $236 to $131). There is no acquisition-cost data, so no payback conclusion is drawn.
- **No predictive modelling.** The analysis is descriptive.

## 5. Approach

### 5.1 SQL: preparing the data

The query ([`revenue_metrics.sql`](revenue_metrics.sql)) uses three CTEs and a final join:

| Step | What it does | Technique |
|---|---|---|
| `monthly_revenue` | Sum of each user's payments per calendar month | `DATE_TRUNC`, `GROUP BY` |
| `settlement_months` | Previous and next calendar month, previous and next month with a payment, previous month's revenue | `LAG`, `LEAD` over `PARTITION BY user_id` |
| `metrics` | Flags and amounts: new, churned, back from churn, expansion, contraction | `CASE WHEN` |
| Final `SELECT` | Adds game, language, age and device for the filters | `LEFT JOIN project.games_paid_users` |

Metric rules:
- **New:** the user has no earlier payment month.
- **Churned:** the user has no payment in the *next calendar* month (shown in the month after the last payment in Tableau).
- **Expansion / Contraction:** the user paid in the previous calendar month and the amount went up / down.
- **Back from churn:** the user paid before, but not in the previous calendar month. I added this beyond the standard list because without it the change in the paid-user base cannot be explained.

### 5.2 Metrics in Tableau

The CSV exported from the SQL query is the only data source. Metrics are calculated in Tableau:

| Metric | Definition in the dashboard |
|---|---|
| MRR | `SUM(total_revenue)` per month |
| Paid Users | `COUNT(user_id)` per month |
| ARPPU | MRR / Paid Users |
| New Paid Users, New MRR | Sum of the SQL flags `new_paid_users`, `new_mrr` |
| Churned Users, Churned Revenue | SQL flags moved to the month after the last payment (`LOOKUP(…, -1)`) |
| Churn Rate | Churned Users / Paid Users of the previous month |
| Revenue Churn Rate | Churned Revenue / MRR of the previous month |
| Expansion MRR, Contraction MRR | Sums of `expansion_revenue`, `contraction_revenue` |
| Customer Lifetime (LT) | 1 / Churn Rate |
| Customer Lifetime Value (LTV) | ARPPU × LT |
| Retention by cohort | Users still paying in month N / users in their first-payment month |

**Why these choices:** churn is shown in the month the user is lost, so it lines up with the paid-user base of that month; the "Back from churn" factor closes the gap between new and churned users; LTV is kept as a simple ARPPU × LT because the data has no acquisition cost or subscription terms to support a richer model.

### 5.3 Hypothesis check

**Hypothesis: users with older devices churn more.** Churn was 28.9% for newer devices (1,098 user-months) and 27.6% for older devices (105 user-months). The difference is small, so the hypothesis was rejected (chi-square test with continuity correction, p ≈ 0.87; December excluded because the next month is not in the data).

### 5.4 Dashboard

[Tableau Public](https://public.tableau.com/views/Final_project_17924557597330/SaaSBusinessAnalytics?:language=en-GB&:display_count=n&:origin=viz_share_link) (view only).

- **4 pages:** Summary, Overview, Growth, Churn.
- **Filters on every chart:** month range, age (14–44), language, game.
- **Switches:** metric selector (MRR, Paid Users, ARPPU, New MRR, New Paid Users, LTV, LT) and MRR breakdown selector (language or game).
- **Two change-factor charts:** *Revenue Change Factors* (New, Expansion, Back from churn, Churn, Contraction, with a net-change line) and *Paid Users Change Factors* (new, returned, churned users).
- **Design:** short takeaway under each page title; KPI cards with the change versus the previous month (green for good, red for bad; churn is coloured the other way round); chart titles name the metric and axes carry units; blue for revenue gains, red for losses, yellow for users.

**Overview:** where the revenue comes from, by language and game.

![Overview page: KPI cards, MRR and paid users, MRR by language, New MRR, ARPPU and LTV](overview.png)

**Growth:** why revenue and the paid-user base change.

![Growth page: revenue change factors, paid users change factors, expansion vs contraction, new MRR and new paid users](growth.png)

**Churn:** who leaves and when.

![Churn page: churn rate by age group and month, retention by cohort, churn rates, churned revenue and users](churn.png)

## 6. Key results

Period: March – December 2022.

| Metric | Mar 2022 | Peak | Dec 2022 |
|---|---|---|---|
| MRR | $1,491 | $9,344 (Oct) | $8,440 |
| Paid users | 43 | 199 (Oct) | 189 |
| ARPPU | $34.66 | $49.32 (Apr) | $44.65 |
| New MRR | $1,491 | $1,991 (Aug) | $1,268 |
| Churn rate | n/a (no prior month) | 35.7% (Nov) | 34.0% |
| LTV | n/a | $236 (Jul) | $131 |

**1. Revenue grew 5.7x and then stopped.** MRR went from $1.5K (March) to $8.4K (December), with a peak of $9.3K in October. New MRR fell from $2.0K in August to $1.3K in December (−36%).

**2. Growth stopped because losses caught up with gains.** Contraction was larger than expansion in both November and December.

| Revenue factor | Nov 2022 | Dec 2022 | | Paid-user factor | Nov 2022 | Dec 2022 |
|---|---|---|---|---|---|---|
| New | $863 | $1,268 | | New users | 27 | 32 |
| Expansion | $2,164 | $1,713 | | Back from churn | 33 | 33 |
| Back from churn | $1,146 | $1,361 | | Churned | −71 | −64 |
| Churn | −$2,800 | −$1,947 | | | | |
| Contraction | −$2,291 | −$2,381 | | | | |
| **Net change** | **−$919** | **+$15** | | **Net change** | **−11** | **+1** |

The paid-user base moved from 199 (October) to 188 (November) to 189 (December): it is held up only by returning users.

**3. Churn is high and early.** The churn rate peaked at 35.7% in November and was 34.0% in December; the average is about 28% across months (28.8% when all months are pooled). Most users leave right after the first payment: 21–41% of each monthly cohort (March to November) do not pay a second time.

**4. Small payers leave first.** Users who churned paid on average $35.1 in their last month, against $49.7 for users who stayed. Among payers below the monthly average, 35% churned the next month, against 18% above it. *(Calculated from the exported CSV, December excluded; not shown on the dashboard.)*

**5. Older users churn more, but the groups are small.** December churn is 65% in the 30–34 group (13 of 20 November payers) and 80% in the 35–44 group (8 of 10), against 24–33% for under-30s.

**6. Revenue is concentrated.** One game gives 99.7% of December MRR (99.5% over the whole period). Ukrainian-speaking users give 69% of December MRR, Russian-speaking 28%, English-speaking 3%.

**7. LTV fell by about 45%.** LTV went from $236 in July to $131 in December, because churn rose while ARPPU stayed near $45.

**8. Device age is not a driver of churn:** 28.9% vs 27.6% (see [5.3](#53-hypothesis-check)).

## 7. Conclusions

- **The business is not growing any more, and the cause is retention, not acquisition.** In November–December 64–71 payers left per month against 27–32 new ones, and the base held flat only because 33 users returned each month.
- **Users are also spending less.** Contraction now outweighs expansion, so the remaining payers pay less than before.
- **Each new user is worth less.** LTV fell from $236 to $131 as churn rose; with no acquisition-cost data, the payback of new users cannot be judged here.
- **The revenue base is narrow.** One game and one language group carry almost everything, so a problem in either would hit total revenue directly.
- **Device age does not explain churn**, so retention work should look elsewhere: the first month after the first payment and low-spending payers.

**Decisions this supports** (to verify, not to apply blindly; the data shows what happened, not why):

1. **Retention before acquisition,** especially in the first 30 days: onboarding, reminders and a second-purchase offer.
2. **Win-back campaigns** for users who stopped paying: returning users kept the base from shrinking in both November and December.
3. **Work with small payers.** They churn about twice as often as above-average payers.
4. **Review prices and bundles,** because users now reduce their spend more than they increase it.
5. **Revisit the acquisition budget** once acquisition cost is available.

## 8. Next steps

**What still needs to be checked:**
- Why churn rose in November (a product change, a campaign ending, seasonality?) and whether the rise continues in 2023.
- Whether low first payments predict churn (analysis by first-payment size and by cohort, with more months of data).
- Whether the age effect holds on a larger sample.
- Whether the revenue is really recurring (needs a subscription flag).

**Technical improvements:**
- Add a subscription flag to separate recurring from one-off revenue.
- Add acquisition cost to calculate payback and LTV/CAC.
- Connect the dashboard to the database instead of a static CSV.

---

## Repository contents

```
games-payments-analytics-tableau/
├── README.md
├── LICENSE
├── revenue_metrics.sql      # the full query
├── revenue_metrics.csv      # query output (1,392 rows × 21 columns), Tableau data source
├── summary.png              # dashboard screenshots
├── overview.png
├── growth.png
└── churn.png
```

- **Dashboard:** open the [Tableau Public link](https://public.tableau.com/views/Final_project_17924557597330/SaaSBusinessAnalytics?:language=en-GB&:display_count=n&:origin=viz_share_link) (view only; the workbook file is not published).
- **SQL:** `revenue_metrics.sql` runs on PostgreSQL against the `project` schema, which is private. Without access, use `revenue_metrics.csv`, which is the exact output of the query.

## Tools used

- **SQL (PostgreSQL, DBeaver):** CTEs, window functions (`LAG`, `LEAD`), `CASE WHEN`, `DATE_TRUNC`, `LEFT JOIN`, duplicate and row-count checks
- **Tableau Public:** calculated fields, table calculations (`LOOKUP`), `FIXED` LOD for cohorts, parameters for metric and breakdown switches, filters

## License

© 2026 Hanna Karasova. All rights reserved. This repository is published for portfolio and viewing purposes only. Copying, modification, or reuse of any part of this work is not permitted without the author's written permission.

## Author

**Hanna Karasova**, Junior Data Analyst
[GitHub](https://github.com/hanna-karasova) · [LinkedIn](https://www.linkedin.com/in/hanna-karasova)
