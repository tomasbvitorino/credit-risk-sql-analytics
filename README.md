# Credit Risk Analytics — SQL Portfolio Project

SQL-driven credit risk analysis using the [Home Credit Default Risk](https://www.kaggle.com/competitions/home-credit-default-risk)
dataset (Kaggle) — a relational dataset of loan applications, external credit bureau history, and
prior loan applications, similar in structure to real-world credit risk data.

## Dataset

Three relational tables from the Home Credit Default Risk competition:

| Table | Rows | Description |
|---|---|---|
| `application` | ~307K | Loan applications: demographics, income, external credit scores, target (default y/n) |
| `bureau` | ~1.7M | Applicants' credit history at other financial institutions |
| `previous_application` | ~1.67M | Applicants' previous loan applications at Home Credit |

**Note:** raw data files are **not included** in this repository, per Kaggle competition data
usage terms. Download them yourself from the [competition page](https://www.kaggle.com/competitions/home-credit-default-risk/data)
(`application_train.csv`, `bureau.csv`, `previous_application.csv`) and run `build_db.py` to
recreate the SQLite database locally. The analysis notebook (`analysis.ipynb`) is committed
**already executed**, so results and charts are visible without re-running anything.

## SQL techniques demonstrated (`queries.sql`)

10 annotated queries covering:
- **Multi-table JOINs**: combining application, bureau, and previous_application data
- **Window functions**: `NTILE()` for score quartiles, `RANK()` partitioned by segment, cumulative `SUM() OVER`
- **CTEs** (including chained/multi-step CTEs) for readable risk-bucketing logic
- **Correlated subqueries**: identifying repeat vs first-time applicants (`EXISTS`)
- **Aggregation with HAVING**: filtering low-volume segments out of rate comparisons
- **Business risk logic in SQL**: credit-to-income ratio bucketing, external delinquency flags, age/tenure risk segmentation

## Analysis (`analysis.ipynb`)

Runs the key queries and visualizes:
1. Default rate by external credit score quartile
2. Credit-to-income ratio vs default rate
3. External bureau delinquency as a risk signal
4. Previous loan approval rate by stated purpose
5. Age group vs employment tenure vs default rate

## How to run

```bash
# 1. Download application_train.csv, bureau.csv, previous_application.csv from Kaggle
#    (link above) into this folder

pip install pandas matplotlib jupyter
python build_db.py            # creates credit.db locally
jupyter notebook analysis.ipynb
```

To run individual queries directly:
```bash
sqlite3 credit.db < queries.sql
```

## Stack

Python · SQLite · pandas · matplotlib

## Note

Individual project built to practice and showcase SQL analytics for credit risk use cases
