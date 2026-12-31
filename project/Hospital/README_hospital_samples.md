# Hospital discharge student samples

This folder imports the New York SPARCS 2022 inpatient discharge file, creates
one representative adult sample for each college student, and publishes a
download page.

## Files

- `Hospital Data Link.url`  
  Source page for the public SPARCS file.

- `student_roster.csv`  
  College student last names. Keep each last name unique.

- `create_student_samples.R`  
  Imports the discharge file, keeps the variables needed for both research
  questions, and writes one sample per last name to `student_samples/`.

- `hospital_download.qmd`  
  Student page for the Quarto website. It lists the research questions, data
  definitions, and download links for every student dataset.

## How to run

```bash
Rscript create_student_samples.R
quarto render hospital_download.qmd
```

If `generated/Hospital_Inpatient_Discharges__2022.csv` is missing, the script
downloads the public file from NY Open Data. You can also download
[Hospital Inpatient Discharges (SPARCS De-Identified): 2022](https://health.data.ny.gov/d/5dtw-tffi)
and save it at that path.

Copy `hospital_download.qmd`, the rendered download page, and the
`student_samples/` folder to the Quarto website. The download links point to
`student_samples/LastName_hospital_discharges.csv`.

## Sampling plan

The public file has about 2.1 million discharges. Each student sample keeps
5,000 adult discharges. Pediatric and newborn stays are left out because both
research questions use adults. The sample is stratified by age group, emergency
department indicator, medical/surgical type, severity of illness, and hospital
service area so it stays close to the adult discharge population.

Question 1 uses the full sample. Question 2 keeps ages 50 and older, which is
about two-thirds of each file.

The same last name always produces the same sample.
