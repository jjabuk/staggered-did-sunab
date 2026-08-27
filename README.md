# When did the limit go up, and does it matter?

Accounts get their credit limit raised in different months. A two-way fixed effects event study
looks like the obvious way to trace what happens afterwards, and on data like this it quietly
compares some treated accounts against other treated accounts. Nine short chapters on what goes
wrong, how to see it, and what Sun and Abraham do about it — on 3.7 million account-months from
the [Home Credit Default Risk](https://www.kaggle.com/competitions/home-credit-default-risk)
competition.

**→ [Read the analysis](https://jjabuk.github.io/staggered-did-sunab/)**

Companion to [Does raising a credit limit cause
delinquency?](https://jjabuk.github.io/fixed-effects-vs-ols/), which establishes the average
effect and stops where this one starts.

## Requirements

- R ≥ 4.4
- [Quarto](https://quarto.org/docs/get-started/) ≥ 1.7 — needed to re-render the site
- A Kaggle account with the
  [Home Credit Default Risk](https://www.kaggle.com/competitions/home-credit-default-risk)
  competition rules accepted

## Install

```r
install.packages(c("data.table", "fixest", "ggplot2", "scales", "ragg",
                   "patchwork", "curl", "jsonlite"))
```

## Kaggle credentials

The download needs an API token. Get one at Kaggle → Settings → Create New Token, then use any
one of these:

```bash
# the whole kaggle.json contents in one variable
export KAGGLE_API_TOKEN='{"username":"your_login","key":"your_token"}'

# or the key on its own, with the username separate
export KAGGLE_API_TOKEN="your_token"
export KAGGLE_USERNAME="your_login"

# or the pair the official Kaggle clients use
export KAGGLE_USERNAME="your_login"
export KAGGLE_KEY="your_token"
```

or leave the downloaded file at `~/.kaggle/kaggle.json`. They are checked in that order.

Nothing goes in the repository — `.env`, `*.env` and `.Renviron` are gitignored.

## Build and run

```bash
Rscript R/00-download.R   # ~600 MB from Kaggle, once
Rscript R/01-build.R      # -> data/card_panel.csv.gz
quarto render             # -> docs/
```

The estimation lives in the chapters themselves, visible on each one. `R/` holds only what the
chapters share: fetching the data, building the panel, and the theme and helpers in `_common.R`.

## Publishing

There is no CI. The site is rendered here and the result is committed, because the data cannot
leave this machine — a build server would have nothing to compute from.

```bash
quarto render                       # -> docs/
git add docs && git commit -m "rebuild site"
git push
```

GitHub Pages serves `docs/` straight off the branch. Enable it once, under
**Settings → Pages → Source → Deploy from a branch → main → /docs**.

The empty `.nojekyll` file in the project root is not decoration. `quarto render` empties
`docs/` before writing to it, so a file dropped in there by hand disappears on the next render.
Declaring it under `project: resources:` in `_quarto.yml` makes Quarto copy it across every
time.

## The data

Source: [Home Credit Default Risk](https://www.kaggle.com/competitions/home-credit-default-risk),
`credit_card_balance.csv`. One row is one credit card account in one month.

| Column | Meaning |
|---|---|
| `SK_ID_PREV` | account id |
| `MONTHS_BALANCE` | calendar month, counted back from the application date |
| `cohort` | the calendar month this account's limit was first raised (`Inf` = never) |
| `k` | months from that increase (`NA` = never raised) |
| `treated` | 1 if the limit was ever raised by more than 5% |
| `post` | 1 for months after that increase |
| `dpd30` | 1 if more than 30 days past due that month |

`cohort` is the variable the whole repository is about. Unlike the companion repository, treated
accounts are **not** trimmed to a window: which months an account is observed in, relative to
every other cohort, is exactly what decides the comparisons an estimator ends up making.

## Layout

```
R/00-download.R              fetch the raw competition data
R/01-build.R                 build the account-month panel with cohorts
R/_common.R                  data loader, event-time helper, plot theme, formatters

index.qmd                    overview — one specification choice, two different stories
01-first-attempt.qmd         the event study you would write first
02-reference-category.qmd    what the omitted category actually contains
03-cohorts.qmd               sixty-seven cohorts and the comparisons they imply
04-forbidden-comparison.qmd  already-treated accounts used as controls
05-fix-by-construction.qmd   ruling it out when you build the sample
06-fix-by-estimator.qmd      ruling it out with Sun and Abraham
07-memory.qmd                why the estimator will not fit in 16 GB
08-do-they-agree.qmd         whether the two fixes land in the same place
09-what-it-does-not-settle.qmd  what is still wrong when everything above is right

_quarto.yml                  book config
.nojekyll                    copied into docs/ on every render
docs/                        the rendered site — committed, served by GitHub Pages
```

## Licence

Code: MIT. The data is not included and is subject to the Kaggle competition's terms.
