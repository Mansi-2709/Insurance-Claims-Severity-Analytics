# Insurance-Claims-Severity-Analytics

An end-to-end insurance claims analytics and predictive severity assessment project using **Python, SQL Server, SQLAlchemy and Power BI**. The project combines claims portfolio analysis, reporting-delay analysis, claimant segmentation, claim-cost prediction and model validation in one connected workflow.

> **Project focus:** Analyse workers' compensation claims, understand how claim costs develop from initial estimates to ultimate incurred costs, and compare two regression approaches — **Gamma GLM** and **XGBoost** — including their performance across claimant segments.

---

## Project at a glance

| Area | Implementation |
|---|---|
| Data domain | Workers' compensation insurance claims |
| Database | Microsoft SQL Server — `InsuranceClaimsAnalytics` |
| Python | pandas, NumPy, scikit-learn, statsmodels, XGBoost, SHAP |
| Statistical model | Gamma Generalized Linear Model (log link) |
| Machine-learning model | XGBoost Regressor |
| Python–SQL integration | SQLAlchemy and pandas `to_sql()` / SQL queries |
| BI integration | Power BI connects to SQL Server and imports SQL views |
| Model validation | Fixed 80:20 train/validation split; same validation records evaluated by both models |
| Reporting | Portfolio KPIs, cost development, reporting delay, claimant segments, model comparison and error analysis |

## Business problem

Insurance claims can develop over time. The initial incurred estimate may differ from the ultimate incurred claim cost, creating financial uncertainty for an insurer. The project explores the claims portfolio and builds predictive models to estimate ultimate claim severity.

The analysis is designed to answer questions such as:

- How many claims are present in the portfolio, and how are they distributed across accident years?
- How do initial incurred costs compare with ultimate incurred costs?
- How long does it take for claims to be reported after an accident?
- How do claim counts and claim severity vary across age, wage and employment segments?
- How do Gamma GLM and XGBoost compare on the same validation claims?
- Does model performance vary across claimant segments, and where are the largest prediction errors?

## End-to-end architecture

```text
Claims source data
       |
       v
SQL Server — InsuranceClaimsAnalytics
  stg  ->  core  ->  analytics
                    |
                    +--> Portfolio / year / cost / delay / segment / data-quality views
                    |
                    +--> Row-level modelling data
                              |
                              v
                    Jupyter Notebook: insurance.ipynb
                    - EDA and preparation
                    - Gamma GLM
                    - XGBoost
                    - Model evaluation / interpretation
                              |
                              v
                    Jupyter Notebook: segmenterror.ipynb
                    - Fixed 80:20 split
                    - Same validation records for both models
                    - Segment-wise error assessment
                              |
                  SQLAlchemy + pandas
                              |
                              v
                    SQL Server — ml schema
                    - Prediction results
                    - Model-performance results
                    - Reporting views
                              |
                              v
                    Power BI — insuranceAnalytics.pbix
                    - Connects to SQL Server
                    - Imports SQL views
                    - Presents portfolio and model insights
```

**The integration between the tools is a central part of this project:** Python is not an isolated modelling exercise, and Power BI is not built from manually exported prediction files. SQL Server is the shared data layer. Python connects to SQL Server through SQLAlchemy to read analytical/modeling data and write model outputs. Power BI connects to SQL Server and imports the prepared SQL views for reporting.

## Repository contents

Place the original project files in the following locations. The source notebooks, SQL file and Power BI binary were not attached to this packaging request, so this repository scaffold documents their intended locations rather than creating substitute files.

```text
Insurance-Claims-Severity-Analytics/
│
├── README.md
├── requirements.txt
├── environment.yml
├── .gitignore
├── .env.example
│
├── notebooks/
│   ├── insurance.ipynb
│   └── segmenterror.ipynb
│
├── sql/
│   └── insured.sql
│
├── powerbi/
│   └── insuranceAnalytics.pbix
│
├── data/
│   └── README.md
│
├── docs/
│   ├── architecture.md
│   ├── model-validation.md
│   └── sql-powerbi-integration.md
│
└── screenshots/
    └── README.md
```

### Main project files

| File | Role |
|---|---|
| `notebooks/insurance.ipynb` | Main notebook for claims exploration, preparation, modelling and model evaluation. |
| `notebooks/segmenterror.ipynb` | Separate notebook for the controlled 80:20 split and segment-wise comparison of both models. |
| `sql/insured.sql` | SQL script containing the database preparation, analytical queries and/or view definitions used in the project. |
| `powerbi/insuranceAnalytics.pbix` | Power BI report connected to SQL Server and importing the SQL views. |

## Data and feature overview

The project uses a workers' compensation claims dataset associated with the Kaggle Actuarial Loss Estimation challenge. The principal target is `UltimateIncurredClaimCost`.

Fields used or analysed during the project include:

- Claim identifier: `ClaimNumber`
- Accident and report dates: `DateTimeOfAccident`, `DateReported`
- Claimant characteristics: `Age`, `Gender`, `MaritalStatus`, `DependentChildren`, `DependentsOther`
- Employment and earnings: `PartTimeFullTime`, `WeeklyWages`, `HoursWorkedPerWeek`, `DaysWorkedPerWeek`
- Claim information: `ClaimDescription`, `InitialIncurredCalimsCost`
- Target: `UltimateIncurredClaimCost`

The source field `InitialIncurredCalimsCost` retains the spelling present in the dataset. The target `UltimateIncurredClaimCost` is the outcome to be predicted and must not be used as a predictor.

**Prediction timing matters:** the modelling scenario considered the initial incurred estimate as available information at the prediction point. Any feature used in a real deployment should be checked to ensure it is genuinely available at that point and does not leak future claim information.

## SQL Server design

The database uses a layered schema structure to separate raw data, typed/cleaned data, business analytics and machine-learning outputs.

| Schema | Responsibility |
|---|---|
| `stg` | Staging/source tables. |
| `core` | Typed and prepared claim data; date fields were converted to `DATETIMEOFFSET` for analysis. |
| `analytics` | Reusable business-analysis views. |
| `ml` | Model prediction and validation outputs and reporting views. |

Analytical SQL objects developed during the project include:

- `analytics.vw_ClaimPortfolioSummary`
- `analytics.vw_ClaimsByAccidentYear`
- `analytics.vw_ClaimCostDevelopment`
- `analytics.vw_ReportingDelayAnalysis`
- `analytics.vw_ClaimsBySegment`
- `analytics.vw_ClaimDataQuality`
- Row-level modelling views for train/validation or prediction inputs
- `ml.vw_ModelValidationPredictions`
- `ml.vw_ModelPerformanceBySegment`

The exact object definitions and column names are in the SQL project file and the connected database. Object names may be adjusted to match the final version in `insured.sql`.

### Reporting-delay treatment

A day-level reporting delay was derived by comparing the calendar dates of the accident and reporting dates. Negative delays were retained and flagged for investigation rather than silently changed or discarded. Reporting categories used in the analysis included `Before Accident`, `Same Day`, `1–7 Days`, `8–30 Days`, `31+ Days` and missing-date handling.

### Claimant segment definitions

The segment analysis used the following business definitions:

| Dimension | Segment | Rule |
|---|---|---|
| Age | Young | Age >= 13 and < 30 |
| Age | Midage | Age >= 30 and < 50 |
| Age | Oldage | Remaining values under the original SQL rule |
| Weekly wages | Lowpay | WeeklyWages > 1 and < 500 |
| Weekly wages | Midpay | WeeklyWages >= 500 and < 2,000 |
| Weekly wages | Highpay | Remaining values under the original SQL rule |
| Employment | PartTimeFullTime | Existing employment category in the source data |

For a production-quality report, missing and invalid values should be explicitly separated from valid `Oldage` and `Highpay` records. Keep the SQL and Power BI segment logic consistent.

## Modelling approach

Two models were developed and compared:

### 1. Gamma GLM

A Generalized Linear Model with a Gamma distribution and log link was used as a statistical approach for positive, right-skewed claim costs. The log link models the expected claim cost on a multiplicative scale and keeps fitted mean predictions positive under the model specification.

### 2. XGBoost Regressor

XGBoost was used as a tree-based gradient boosting approach capable of modelling non-linear relationships and interactions between claim characteristics.

### Evaluation

The project evaluated predictions using metrics including:

- **MAE:** average absolute prediction error.
- **RMSE:** gives larger errors more influence because errors are squared.
- **RMSLE:** evaluates proportional/log-scale differences when its input requirements are satisfied.
- **Aggregate cost error (%):** compares total predicted cost with total actual cost.
- **Mean signed error:** shows the average direction of prediction error.
- **Negative prediction count:** checks whether a model produced impossible negative cost estimates.
- **Segment-wise errors:** compares the models across claimant groups.

No single metric should be used in isolation. In insurance cost modelling, both individual-claim accuracy and aggregate portfolio cost calibration matter.

## Why `segmenterror.ipynb` is a separate notebook

The segment-wise model comparison was deliberately kept in a second notebook because a controlled validation comparison was required.

1. The data was split into **80% training and 20% validation**.
2. The same split and, critically, the same validation claims were passed to both Gamma GLM and XGBoost.
3. Predictions from both models were evaluated on those same validation observations.
4. Segment labels were applied consistently so the segment-level errors could be compared fairly.
5. The resulting metrics were assembled into the `segment_results` DataFrame for transfer to SQL Server and reporting.

Using the same validation observations prevents differences in model scores from being caused simply by evaluating the models on different claims. The validation set should remain separate from model fitting and hyperparameter selection.

## Critical technical bottleneck: separate Python environment

A significant implementation issue occurred while installing and running the model-explanation packages, particularly the SHAP dependency stack. The original Python environment encountered a package/binary compatibility problem involving NumPy and SHAP (including a compiled-extension installation/runtime error).

**Resolution:** a separate Conda environment named `insurance-shap` was created using Python 3.12, and the required modelling and explanation packages were installed in that isolated environment. The notebooks were then run from the dedicated environment rather than continuing to modify the original environment.

This was a critical bottleneck because package compatibility affected the ability to execute the analysis and model-interpretability workflow. It also reinforced the importance of environment isolation and dependency documentation for reproducible data-science projects.

The repository includes a starting `environment.yml` and `requirements.txt`. Package versions should be locked from the actual working environment before treating the setup as fully reproducible; see the setup instructions below.

## Python–SQL Server integration with SQLAlchemy

SQLAlchemy was used as the Python database integration layer. The workflow connected Python to the `InsuranceClaimsAnalytics` SQL Server database, read SQL data/views into pandas, and wrote model outputs from DataFrames back into SQL Server.

The main integration pattern was:

1. Create a SQLAlchemy engine using the SQL Server ODBC connection configuration.
2. Read the required SQL views or tables into pandas for analysis/model preparation.
3. Generate claim-level predictions and segment-level evaluation DataFrames in Python.
4. Use pandas `DataFrame.to_sql()` through the SQLAlchemy engine to persist the results in the `ml` schema.
5. Expose stored outputs through SQL Server views for Power BI consumption.

The development machine used **ODBC Driver 17 for SQL Server**. The database engine version and the ODBC driver version are separate things; the installed ODBC driver name must match the driver available on the machine.

Never commit a real database password, connection string, token or private server address. Use environment variables or a local `.env` file, and keep `.env` out of Git.

## Power BI integration

The Power BI file `insuranceAnalytics.pbix` connects to SQL Server and **imports the prepared SQL views**. The report therefore uses SQL Server as the common data layer between Python model outputs and the BI report.

The report covers the following analytical areas:

1. **Executive / portfolio overview:** claim counts, initial and ultimate cost, average/median severity and development.
2. **Claims and cost development:** accident-year trends, initial-versus-ultimate cost and claim-cost distribution.
3. **Reporting delay:** claim counts and claim severity by reporting-delay category, including flagged negative delays.
4. **Claimant segments:** claim volume and severity by age, wage and employment segments.
5. **Model performance:** Gamma GLM versus XGBoost using claim-level predictions and segment-level metrics.
6. **Data quality:** missing values, duplicates and invalid/flagged records.

The updated claim-level validation view used for the model comparison contains these fields:

`ClaimNumber`, `AccidentYear`, `Age`, `PartTimeFullTime`, `WeeklyWages`, `UltimateIncurredClaimCost`, `ClaimCostXgboost`, `ClaimCostGLM`, `SignedErrorXgb`, and `SignedErrorGLM`.

In the displayed view, the signed-error convention is **Actual − Predicted**: a negative value indicates overprediction, while a positive value indicates underprediction. Keep this convention consistent in Power BI labels and measures.

The final report should be checked against SQL query results and Python metrics to ensure that filters, row counts and aggregations are consistent.

## Environment setup

### Option A — Conda (recommended)

```bash
conda env create -f environment.yml
conda activate insurance-shap
python -m ipykernel install --user --name insurance-shap --display-name "Python (insurance-shap)"
jupyter lab
```

Choose the `Python (insurance-shap)` kernel in Jupyter before running the notebooks.

### Option B — pip

```bash
python -m venv .venv
# Windows PowerShell:
.venv\Scripts\Activate.ps1

pip install -r requirements.txt
```

For SQL Server connectivity, install the Microsoft ODBC Driver 17 for SQL Server on the machine and ensure that the driver name in the connection configuration matches the locally installed driver.

### Lock the environment used for the final run

After confirming that the dedicated environment runs both notebooks successfully, export its package versions:

```bash
conda env export --no-builds > environment-lock.yml
```

Review the exported file before committing it. This captures the package versions from the working environment and is more reliable than relying on unpinned package names.

## Database configuration

Copy `.env.example` to `.env` and fill in the connection details for your own SQL Server instance. Do not commit `.env`.

The exact SQLAlchemy connection string depends on whether Windows Integrated Authentication or SQL Server authentication is used. Configure the same database (`InsuranceClaimsAnalytics`) and installed ODBC driver used by the notebooks.

## Reproducing the project

1. Obtain the source dataset from the source location documented in `data/README.md` and place it in the expected local input location. Do not commit restricted or unnecessarily large raw data files.
2. Create the SQL Server database and run the SQL script in `sql/insured.sql` in the intended order.
3. Confirm the `stg`, `core`, `analytics` and `ml` schemas and required views exist.
4. Create and activate the dedicated Python environment. Select it as the Jupyter kernel.
5. Configure the local database connection without exposing credentials.
6. Run `notebooks/insurance.ipynb` for the main preparation and modelling workflow.
7. Run `notebooks/segmenterror.ipynb` to reproduce the fixed 80:20 validation comparison and segment-wise error assessment.
8. Persist the model predictions and segment metrics to SQL Server using SQLAlchemy.
9. Open `powerbi/insuranceAnalytics.pbix`, configure the SQL Server connection and refresh the imported views.
10. Reconcile the Power BI results with SQL and Python outputs.

## Repository hygiene and large files

- Keep credentials, `.env` files, database backups and private connection details out of Git.
- Do not upload the raw claims dataset unless its terms permit redistribution.
- Power BI `.pbix` files and Jupyter notebooks can be large. If the PBIX exceeds GitHub's regular file-size guidance, use Git LFS or provide a separate approved download location.
- Add dashboard screenshots to `screenshots/` to make the repository easier to review without opening Power BI Desktop.
- Remove notebook outputs containing sensitive records, credentials or personally identifiable information before publishing.

## Skills demonstrated

- SQL Server data preparation, data typing and analytical view development
- SQL analytics using CTEs, conditional segmentation and aggregation
- Python data analysis with pandas and NumPy
- Statistical modelling using Gamma GLM
- Machine learning using XGBoost
- Model validation using MAE, RMSE, RMSLE and aggregate cost error
- Controlled validation design and segment-wise error assessment
- SHAP-based model interpretation
- SQLAlchemy-based Python–SQL Server integration
- Power BI reporting on SQL Server views
- Debugging dependency conflicts and managing isolated Conda environments

## Data-source note

The project dataset was obtained from the Kaggle **Actuarial Loss Estimation** competition: <https://www.kaggle.com/c/actuarial-loss-estimation/data>. Review the dataset's current terms and attribution requirements before redistributing any data files.

## Disclaimer

This is an educational portfolio project. The dataset and modelling workflow should not be treated as a production insurance pricing, reserving or claims-settlement system. Any real-world use would require actuarial review, governance, fairness assessment, validation on representative data and operational controls.
