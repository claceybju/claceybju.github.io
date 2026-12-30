# Algebra 1 gradebook generator

This folder builds a population of teacher gradebooks, creates one sample for
each college student, and publishes a download page.

## Files

- `generate_population.qmd`  
  Builds the full population and saves `generated/gradebook_population.rds`.

- `student_roster.csv`  
  College student last names. Keep each last name unique.

- `create_student_samples.R`  
  Reads the roster and writes one teacher gradebook per last name to
  `student_samples/`.

- `gradebook_download.qmd`  
  Student page for the Quarto website. It lists the research topic, data
  definitions, and download links for every student dataset.

## How to run

```bash
quarto render generate_population.qmd
Rscript create_student_samples.R
quarto render gradebook_download.qmd
```

Copy `gradebook_download.qmd`, the rendered download page, and the
`student_samples/` folder to the Quarto website. The download links point to
`student_samples/LastName_algebra1_gradebook.csv`.

## GitHub storage

`create_student_samples.R` always writes local CSV files. To also store them in
GitHub, add this to `~/.Renviron` and restart R:

```
GITHUB_TOKEN=your_token
GITHUB_REPO=owner/repo
GITHUB_BRANCH=main
```

## Sampling plan

Each teacher teaches Algebra 1 in periods 1–6. A student sample is one teacher,
so grades stay comparable and the file has about 200–300 rows.

## Year-long patterns

About 70% of students stay fairly steady. About 15% grow across the year, and
about 15% decline. The trajectory label is not included in the student file.

## Grade source

Grade spread is informed by the SC Department of Education 2025 Algebra 1
statewide results. Course grades use the year-long rule:
50% Semester 1 + 50% Semester 2. Letter grades use the South Carolina
10-point scale.
