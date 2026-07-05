"""
Builds a local SQLite database (credit.db) from the Home Credit Default Risk
Kaggle dataset. Download the CSVs first (see README), place them in this
folder, then run this script.

Source: https://www.kaggle.com/competitions/home-credit-default-risk/data
Required files: application_train.csv, bureau.csv, previous_application.csv
"""
import sqlite3
import csv
import os

DB_PATH = "credit.db"
DATA_DIR = "."

if os.path.exists(DB_PATH):
    os.remove(DB_PATH)

conn = sqlite3.connect(DB_PATH)
cur = conn.cursor()

# ---------------------------------------------------------------- application
cur.execute("""
CREATE TABLE application (
    SK_ID_CURR INTEGER PRIMARY KEY,
    TARGET INTEGER,
    NAME_CONTRACT_TYPE TEXT,
    CODE_GENDER TEXT,
    FLAG_OWN_CAR TEXT,
    FLAG_OWN_REALTY TEXT,
    CNT_CHILDREN INTEGER,
    AMT_INCOME_TOTAL REAL,
    AMT_CREDIT REAL,
    AMT_ANNUITY REAL,
    AMT_GOODS_PRICE REAL,
    NAME_INCOME_TYPE TEXT,
    NAME_EDUCATION_TYPE TEXT,
    NAME_FAMILY_STATUS TEXT,
    NAME_HOUSING_TYPE TEXT,
    DAYS_BIRTH INTEGER,
    DAYS_EMPLOYED INTEGER,
    OCCUPATION_TYPE TEXT,
    CNT_FAM_MEMBERS REAL,
    REGION_RATING_CLIENT INTEGER,
    ORGANIZATION_TYPE TEXT,
    EXT_SOURCE_1 REAL,
    EXT_SOURCE_2 REAL,
    EXT_SOURCE_3 REAL
)
""")
app_cols = ["SK_ID_CURR","TARGET","NAME_CONTRACT_TYPE","CODE_GENDER","FLAG_OWN_CAR","FLAG_OWN_REALTY",
"CNT_CHILDREN","AMT_INCOME_TOTAL","AMT_CREDIT","AMT_ANNUITY","AMT_GOODS_PRICE","NAME_INCOME_TYPE",
"NAME_EDUCATION_TYPE","NAME_FAMILY_STATUS","NAME_HOUSING_TYPE","DAYS_BIRTH","DAYS_EMPLOYED",
"OCCUPATION_TYPE","CNT_FAM_MEMBERS","REGION_RATING_CLIENT","ORGANIZATION_TYPE",
"EXT_SOURCE_1","EXT_SOURCE_2","EXT_SOURCE_3"]

def load_csv(path, table, cols, batch_size=20000):
    with open(path) as f:
        reader = csv.DictReader(f)
        placeholders = ",".join(["?"] * len(cols))
        rows = []
        for row in reader:
            rows.append(tuple(row[c] if row[c] != "" else None for c in cols))
            if len(rows) >= batch_size:
                cur.executemany(f"INSERT INTO {table} VALUES ({placeholders})", rows)
                rows = []
        if rows:
            cur.executemany(f"INSERT INTO {table} VALUES ({placeholders})", rows)
    conn.commit()

load_csv(os.path.join(DATA_DIR, "application_train.csv"), "application", app_cols)
print("application loaded")

# ---------------------------------------------------------------- bureau
cur.execute("""
CREATE TABLE bureau (
    SK_ID_BUREAU INTEGER PRIMARY KEY,
    SK_ID_CURR INTEGER,
    CREDIT_ACTIVE TEXT,
    DAYS_CREDIT INTEGER,
    CREDIT_DAY_OVERDUE INTEGER,
    DAYS_CREDIT_ENDDATE REAL,
    AMT_CREDIT_MAX_OVERDUE REAL,
    AMT_CREDIT_SUM REAL,
    AMT_CREDIT_SUM_DEBT REAL,
    CREDIT_TYPE TEXT
)
""")
bureau_cols = ["SK_ID_BUREAU","SK_ID_CURR","CREDIT_ACTIVE","DAYS_CREDIT","CREDIT_DAY_OVERDUE",
"DAYS_CREDIT_ENDDATE","AMT_CREDIT_MAX_OVERDUE","AMT_CREDIT_SUM","AMT_CREDIT_SUM_DEBT","CREDIT_TYPE"]
load_csv(os.path.join(DATA_DIR, "bureau.csv"), "bureau", bureau_cols)
print("bureau loaded")

# ---------------------------------------------------------------- previous_application
cur.execute("""
CREATE TABLE previous_application (
    SK_ID_PREV INTEGER PRIMARY KEY,
    SK_ID_CURR INTEGER,
    NAME_CONTRACT_TYPE TEXT,
    AMT_ANNUITY REAL,
    AMT_APPLICATION REAL,
    AMT_CREDIT REAL,
    NAME_CASH_LOAN_PURPOSE TEXT,
    NAME_CONTRACT_STATUS TEXT,
    DAYS_DECISION INTEGER,
    CODE_REJECT_REASON TEXT,
    NAME_CLIENT_TYPE TEXT,
    CNT_PAYMENT REAL,
    NAME_YIELD_GROUP TEXT
)
""")
prev_cols = ["SK_ID_PREV","SK_ID_CURR","NAME_CONTRACT_TYPE","AMT_ANNUITY","AMT_APPLICATION","AMT_CREDIT",
"NAME_CASH_LOAN_PURPOSE","NAME_CONTRACT_STATUS","DAYS_DECISION","CODE_REJECT_REASON",
"NAME_CLIENT_TYPE","CNT_PAYMENT","NAME_YIELD_GROUP"]
load_csv(os.path.join(DATA_DIR, "previous_application.csv"), "previous_application", prev_cols)
print("previous_application loaded")

cur.execute("CREATE INDEX idx_bureau_curr ON bureau(SK_ID_CURR)")
cur.execute("CREATE INDEX idx_prev_curr ON previous_application(SK_ID_CURR)")
conn.commit()
conn.close()
print("Done. Database saved to", DB_PATH)
