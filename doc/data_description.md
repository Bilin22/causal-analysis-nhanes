# NHANES (2021-2023 cycle)


## Description

The National Health and Nutrition Examination Survey (NHANES) is a nationally representative survey conducted by the CDC’s National Center for Health Statistics. It combines interviews, physical examinations, and laboratory tests to assess the health and nutritional status of adults and children in the United States. NHANES data are used extensively in epidemiological research, public health policy, and clinical practice
guidelines.

The processed dataset used in our analysis merges (..) NHANES 2021-2023 files (...) into a single table of (..) adults aged (20-...). The variables span ...


The
dataset retains real CDC respondent identifiers (SEQN).


Missing data: 



## Variable Description




## Data Source

Accessed from R library `nhanesA`


## Citation

```
@misc{nhanes2021_23,
  author       = {{Centers for Disease Control and Prevention (CDC)} and
                  {National Center for Health Statistics (NCHS)}},
  title        = {National Health and Nutrition Examination Survey Data,
                  August 2021--August 2023},
  howpublished = {Hyattsville, MD: U.S. Department of Health and Human Services,
                  Centers for Disease Control and Prevention},
  year         = {2024},
  url          = {https://wwwn.cdc.gov/nchs/nhanes/continuousnhanes/default.aspx?Cycle=2021-2023},
  note         = {Accessed: 2026-11-27}
}

@article{ale2024nhanesA,
  author  = {Ale, Laha and Gentleman, Robert and Sonmez, Teresa Filshtein and
             Sarkar, Deepayan and Endres, Christopher},
  title   = {{nhanesA}: achieving transparency and reproducibility in {NHANES} research},
  journal = {Database},
  volume  = {2024},
  pages   = {baae028},
  year    = {2024},
  doi     = {10.1093/database/baae028}
}
```