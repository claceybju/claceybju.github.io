# Create one server-cluster sample for each last name in student_roster.csv.
# Run this after generate_population.qmd has been rendered.
#
# Usage:
#   source("create_student_samples.R")
# or
#   Rscript create_student_samples.R

library(dplyr)

# Instructor settings -------------------------------------------------------
roster_file      <- "project/IT/student_roster.csv"
population_file  <- "project/IT/generated/network_population.rds"
sample_dir       <- "project/IT/student_samples"
assignment_file  <- "project/IT/generated/student_sample_assignments.csv"
# ---------------------------------------------------------------------------

if (!file.exists(population_file)) {
  stop("Population file not found. Render generate_population.qmd first.")
}
if (!file.exists(roster_file)) {
  stop("Roster file not found: ", roster_file)
}

network_population <- readRDS(population_file)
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

# Preferred cluster from the last name, so the same roster always maps the same way.
preferred_index <- function(last_name, n_clusters) {
  name_key <- tolower(trimws(last_name))
  (sum(utf8ToInt(name_key)) %% n_clusters) + 1
}

# Give each student a unique cluster when the population is large enough.
assign_clusters <- function(last_names, clusters) {
  n <- length(last_names)
  assigned <- character(n)
  used <- character(0)
  name_order <- order(tolower(last_names), last_names)

  for (i in name_order) {
    idx <- preferred_index(last_names[i], length(clusters))
    if (n <= length(clusters)) {
      while (clusters[idx] %in% used) {
        idx <- idx %% length(clusters) + 1
      }
    }
    assigned[i] <- clusters[idx]
    used <- c(used, clusters[idx])
  }
  assigned
}

clusters <- sort(unique(network_population$cluster_id))
chosen_clusters <- assign_clusters(roster$last_name, clusters)
assignments <- data.frame(
  last_name = roster$last_name,
  cluster_id = NA_character_,
  n_servers = NA_integer_,
  n_rows = NA_integer_,
  sample_file = NA_character_,
  stringsAsFactors = FALSE
)

for (i in seq_len(nrow(roster))) {
  last_name <- roster$last_name[i]
  chosen_cluster <- chosen_clusters[i]

  one_cluster <- network_population %>%
    filter(cluster_id == chosen_cluster) %>%
    arrange(server, timestamp) %>%
    mutate(timestamp = format(timestamp, "%Y-%m-%d %H:%M:%S"))

  sample_file <- file.path(sample_dir, paste0(safe_name(last_name), "_cluster_metrics.csv"))
  write.csv(one_cluster, sample_file, row.names = FALSE, na = "")

  assignments$cluster_id[i] <- chosen_cluster
  assignments$n_servers[i] <- n_distinct(one_cluster$server)
  assignments$n_rows[i] <- nrow(one_cluster)
  assignments$sample_file[i] <- sample_file

  cat(last_name, "->", chosen_cluster, "n =", nrow(one_cluster), "\n")
}

write.csv(assignments, assignment_file, row.names = FALSE)
cat("\nWrote", nrow(assignments), "samples to", sample_dir, "\n")
cat("Assignment key:", assignment_file, "\n")
