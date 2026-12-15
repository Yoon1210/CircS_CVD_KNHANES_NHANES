# Circadian syndrome, metabolic syndrome, and cardiovascular disease

SAS code for a cross-sectional analysis of circadian syndrome (CircS), metabolic syndrome (MetS), and prevalent cardiovascular disease (CVD) in adults aged 20 years or older in KNHANES and NHANES.

## Analysis scripts

| File | Survey |
| --- | --- |
| [`merge_knhanes.sas`](merge_knhanes.sas) | KNHANES 2014, 2016, 2018, 2020, and 2024 |
| [`merge_nhanes.sas`](merge_nhanes.sas) | NHANES 2011–2012, 2013–2014, 2015–2016, 2017–March 2020, and August 2021–August 2023 |

Each script constructs the analysis cohort and runs survey-weighted logistic regression for complete cases and multiply imputed datasets. The imputation workflow uses fully conditional specification to generate 50 datasets, with 30 burn-in iterations per imputation. Regression is fitted within each imputed dataset, and eligible estimates are combined using Rubin’s rules. The scripts also produce BMI sensitivity analyses, subgroup estimates, and interaction tests.

## Data and software

- SAS 9.4 with SAS/STAT.
- Obtain the [KNHANES public-use data](https://knhanes.kdca.go.kr/knhanes/main.do) from the Korea Disease Control and Prevention Agency and the [NHANES public-use data](https://wwwn.cdc.gov/Nchs/Nhanes/continuousnhanes) from the National Center for Health Statistics.
- The KNHANES script expects `hn14_all`, `hn16_all`, `hn18_all`, `hn20_all`, and `hn24_all` as SAS datasets. The NHANES script expects SAS-format component files and three intermediate datasets named `le8_1314_re`, `le8_1516_re`, and `le8_1720_re`. The cycle-specific variable lists in the NHANES script define the required columns.

## Running the analysis

Set the SAS session’s working directory to the repository root. Place the input files in the directories below, or set `source_dir` locally at the top of each script. Submit each script in a fresh SAS session. The cohort, audit, and regression datasets are created in the temporary SAS `WORK` library.

```text
data/
  knhanes/raw/
  nhanes/raw/
```

The default NHANES income measure (`PIR`) splits the family income-to-poverty ratio at its weighted median. To use precomputed household income quartiles, set `nh_income_measure=HOUSEHOLD` and supply `nhanes_income_quartiles.sas7bdat` in the NHANES input directory, with one row per `SEQN` and a numeric `household_income_quartile` variable coded 1–4.
