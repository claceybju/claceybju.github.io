# Create one hospital discharge sample for each last name in student_roster.csv.
# The script imports the NY SPARCS 2022 file, keeps the variables needed for
# both research questions, and draws a representative adult sample.
#
# Usage:
#   source("create_student_samples.R")
# or
#   Rscript create_student_samples.R

library(dplyr)
library(data.table)

# Instructor settings -------------------------------------------------------
roster_file      <- "project/Hospital/student_roster.csv"
population_file  <- "project/Hospital/generated/Hospital_Inpatient_Discharges__2022.csv"
sample_dir       <- "project/Hospital/student_samples"
assignment_file  <- "project/Hospital/generated/student_sample_assignments.csv"
sample_size      <- 5000
download_url     <- "https://health.data.ny.gov/api/v3/views/5dtw-tffi/export.csv"
# ---------------------------------------------------------------------------

dir.create("generated", showWarnings = FALSE)
dir.create(sample_dir, showWarnings = FALSE)

if (!file.exists(roster_file)) {
  stop("Roster file not found: ", roster_file)
}

roster <- read.csv(roster_file, stringsAsFactors = FALSE)

if (!"last_name" %in% names(roster)) {
  stop("student_roster.csv must contain a column named last_name.")
}

roster$last_name <- trimws(roster$last_name)
roster <- roster[nzchar(roster$last_name), , drop = FALSE]

if (nrow(roster) == 0) {
  stop("student_roster.csv does not contain any last names.")
}
if (any(duplicated(tolower(roster$last_name)))) {
  stop("Each last name in student_roster.csv must be unique.")
}

# Turn a last name into a safe file name.
safe_name <- function(x) {
  x <- trimws(x)
  x <- gsub("[^A-Za-z0-9]+", "_", x)
  x <- gsub("^_|_$", "", x)
  if (!nzchar(x)) "student" else x
}

# Same last name always produces the same sample.
seed_from_name <- function(last_name) {
  chars <- utf8ToInt(tolower(trimws(last_name)))
  as.integer((sum(chars * seq_along(chars)) + 340) %% 1000000)
}

# Accept either the export column names or the API snake_case names.
pick_col <- function(df, candidates) {
  hit <- candidates[candidates %in% names(df)]
  if (length(hit) == 0) {
    stop("Missing required column. Expected one of: ", paste(candidates, collapse = ", "))
  }
  df[[hit[1]]]
}

parse_money <- function(x) {
  if (is.numeric(x)) return(x)
  as.numeric(gsub("[,$]", "", as.character(x)))
}

cat("Reading", population_file, "...\n")
raw <- fread(
  population_file,
  na.strings = c("", "NA"),
  data.table = FALSE
)

hospital <- data.frame(
  hospital_service_area = pick_col(raw, c("Hospital Service Area", "hospital_service_area")),
  age_group = pick_col(raw, c("Age Group", "age_group")),
  gender = pick_col(raw, c("Gender", "gender")),
  length_of_stay = as.character(pick_col(raw, c("Length of Stay", "length_of_stay"))),
  type_of_admission = pick_col(raw, c("Type of Admission", "type_of_admission")),
  patient_disposition = pick_col(raw, c("Patient Disposition", "patient_disposition")),
  ccsr_diagnosis_description = pick_col(raw, c("CCSR Diagnosis Description", "ccsr_diagnosis_description")),
  apr_severity_of_illness = pick_col(raw, c(
    "APR Severity of Illness Description",
    "APR Severity of Illness",
    "apr_severity_of_illness"
  )),
  apr_risk_of_mortality = pick_col(raw, c("APR Risk of Mortality", "apr_risk_of_mortality")),
  apr_medical_surgical = pick_col(raw, c(
    "APR Medical Surgical Description",
    "apr_medical_surgical"
  )),
  payment_typology_1 = pick_col(raw, c("Payment Typology 1", "payment_typology_1")),
  emergency_department_indicator = pick_col(raw, c(
    "Emergency Department Indicator",
    "emergency_department_indicator"
  )),
  total_charges = parse_money(pick_col(raw, c("Total Charges", "total_charges"))),
  total_costs = parse_money(pick_col(raw, c("Total Costs", "total_costs"))),
  stringsAsFactors = FALSE
)

rm(raw)

# Both research questions use adult discharges. Question 2 then keeps ages 50+.
adults <- hospital %>%
  filter(age_group != "0 to 17") %>%
  mutate(
    discharge_id = row_number(),
    severity_stratum = ifelse(is.na(apr_severity_of_illness), "Missing", apr_severity_of_illness),
    service_stratum = ifelse(is.na(hospital_service_area), "Missing", hospital_service_area),
    type_stratum = ifelse(is.na(apr_medical_surgical), "Missing", apr_medical_surgical)
  )

if (nrow(adults) < sample_size) {
  stop("The adult discharge file is smaller than the requested sample size.")
}

# Draw a sample that keeps the adult mix of age, ED use, stay type, severity,
# and hospital service area close to the full adult file.
stratified_sample <- function(df, n) {
  df$stratum <- paste(
    df$age_group,
    df$emergency_department_indicator,
    df$type_stratum,
    df$severity_stratum,
    df$service_stratum,
    sep = " | "
  )

  counts <- sort(table(df$stratum), decreasing = TRUE)
  target <- floor(as.numeric(counts) / nrow(df) * n)
  names(target) <- names(counts)

  # Give leftover rows to the largest strata first so the sample size is exact.
  leftover <- n - sum(target)
  if (leftover > 0) {
    add_idx <- seq_len(leftover)
    target[add_idx] <- target[add_idx] + 1
  }

  pieces <- lapply(names(target), function(level) {
    rows <- df[df$stratum == level, , drop = FALSE]
    take <- min(target[[level]], nrow(rows))
    if (take <= 0) {
      return(rows[0, , drop = FALSE])
    }
    rows[sample.int(nrow(rows), take), , drop = FALSE]
  })

  sampled <- bind_rows(pieces)

  # If a tiny stratum could not fill its quota, top up from unused adult rows.
  if (nrow(sampled) < n) {
    unused <- df[!df$discharge_id %in% sampled$discharge_id, , drop = FALSE]
    need <- n - nrow(sampled)
    sampled <- bind_rows(sampled, unused[sample.int(nrow(unused), need), , drop = FALSE])
  }

  sampled <- sampled %>%
    select(-discharge_id, -severity_stratum, -service_stratum, -type_stratum, -stratum)

  sampled[sample.int(nrow(sampled)), , drop = FALSE]
}

assignments <- data.frame(
  last_name = roster$last_name,
  seed = NA_integer_,
  n_discharges = NA_integer_,
  n_age_50_plus = NA_integer_,
  n_ed = NA_integer_,
  sample_file = NA_character_,
  stringsAsFactors = FALSE
)

for (i in seq_len(nrow(roster))) {
  last_name <- roster$last_name[i]
  sample_seed <- seed_from_name(last_name)
  set.seed(sample_seed)

  one_sample <- stratified_sample(adults, sample_size)
  sample_file <- file.path(
    sample_dir,
    paste0(safe_name(last_name), "_hospital_discharges.csv")
  )
  write.csv(one_sample, sample_file, row.names = FALSE, na = "")

  assignments$seed[i] <- sample_seed
  assignments$n_discharges[i] <- nrow(one_sample)
  assignments$n_age_50_plus[i] <- sum(one_sample$age_group %in% c("50 to 69", "70 or Older"))
  assignments$n_ed[i] <- sum(one_sample$emergency_department_indicator == "Y")
  assignments$sample_file[i] <- sample_file

  cat(
    last_name, "-> n =", nrow(one_sample),
    " ages 50+ =", assignments$n_age_50_plus[i],
    " ED =", assignments$n_ed[i], "\n"
  )
}

write.csv(assignments, assignment_file, row.names = FALSE)
cat("\nWrote", nrow(assignments), "samples to", sample_dir, "\n")
cat("Assignment key:", assignment_file, "\n")
