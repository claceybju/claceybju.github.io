# Create one Algebra 1 gradebook sample for each last name in student_roster.csv.
# Run this after generate_population.qmd has been rendered.
#
# Usage:
#   source("create_student_samples.R")
# or
#   Rscript create_student_samples.R

library(dplyr)

# Instructor settings -------------------------------------------------------
roster_file      <- "project/Ed/student_roster.csv"
population_file  <- "project/Ed/generated/gradebook_population.rds"
sample_dir       <- "project/Ed/student_samples"
assignment_file  <- "project/Ed/generated/student_sample_assignments.csv"

if (!file.exists(population_file)) {
  stop("Population file not found. Render generate_population.qmd first.")
}
if (!file.exists(roster_file)) {
  stop("Roster file not found: ", roster_file)
}

gradebook_population <- readRDS(population_file)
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

dir.create(sample_dir, showWarnings = FALSE)
dir.create("generated", showWarnings = FALSE)

# Turn a last name into a safe file name.
safe_name <- function(x) {
  x <- trimws(x)
  x <- gsub("[^A-Za-z0-9]+", "_", x)
  x <- gsub("^_|_$", "", x)
  if (!nzchar(x)) "student" else x
}

# Pick one teacher from the last name so the same student always gets the same file.
teacher_from_name <- function(last_name, teachers) {
  name_key <- tolower(trimws(last_name))
  idx <- (sum(utf8ToInt(name_key)) %% length(teachers)) + 1
  teachers[idx]
}

# Save a copy of the CSV to GitHub when credentials are available.
save_sample_to_github <- function(local_path, repo_path) {
  token <- Sys.getenv("GITHUB_TOKEN", unset = "")
  if (!nzchar(token) || !nzchar(github_repo)) {
    return("GitHub save skipped")
  }
  if (!requireNamespace("httr", quietly = TRUE) || !requireNamespace("jsonlite", quietly = TRUE)) {
    return("GitHub save skipped: install httr and jsonlite")
  }

  url <- sprintf("https://api.github.com/repos/%s/contents/%s", github_repo, repo_path)

  existing <- httr::GET(
    url,
    httr::add_headers(
      Authorization = paste("Bearer", token),
      Accept = "application/vnd.github+json"
    ),
    query = list(ref = github_branch)
  )

  sha <- NULL
  if (httr::status_code(existing) == 200) {
    sha <- httr::content(existing, as = "parsed")$sha
  }

  body <- list(
    message = paste("Add gradebook sample", basename(repo_path)),
    content = jsonlite::base64_enc(readBin(local_path, "raw", file.info(local_path)$size)),
    branch = github_branch
  )
  if (!is.null(sha)) body$sha <- sha

  response <- httr::PUT(
    url,
    httr::add_headers(
      Authorization = paste("Bearer", token),
      Accept = "application/vnd.github+json"
    ),
    body = body,
    encode = "json"
  )

  if (httr::status_code(response) %in% c(200, 201)) {
    "Saved to GitHub"
  } else {
    paste("GitHub save failed:", httr::status_code(response))
  }
}

teachers <- sort(unique(gradebook_population$teacher_id))
assignments <- data.frame(
  last_name = roster$last_name,
  teacher_id = NA_character_,
  teacher_name = NA_character_,
  n_students = NA_integer_,
  sample_file = NA_character_,
  github_status = NA_character_,
  stringsAsFactors = FALSE
)

for (i in seq_len(nrow(roster))) {
  last_name <- roster$last_name[i]
  chosen_teacher <- teacher_from_name(last_name, teachers)

  one_teacher <- gradebook_population %>%
    filter(teacher_id == chosen_teacher) %>%
    arrange(period, student_name)

  sample_file <- file.path(sample_dir, paste0(safe_name(last_name), "_algebra1_gradebook.csv"))
  write.csv(one_teacher, sample_file, row.names = FALSE)

  github_status <- save_sample_to_github(
    sample_file,
    paste0(github_folder, "/", basename(sample_file))
  )

  assignments$teacher_id[i] <- chosen_teacher
  assignments$teacher_name[i] <- unique(one_teacher$teacher_name)
  assignments$n_students[i] <- nrow(one_teacher)
  assignments$sample_file[i] <- sample_file
  assignments$github_status[i] <- github_status

  cat(last_name, "->", chosen_teacher, "n =", nrow(one_teacher), "\n")
}

write.csv(assignments, assignment_file, row.names = FALSE)
cat("\nWrote", nrow(assignments), "samples to", sample_dir, "\n")
cat("Assignment key:", assignment_file, "\n")
