# IT cluster network generator

This folder builds a population of server clusters, creates one sample for
each college student, and publishes a download page.

## Files

- `generate_population.qmd`  
  Builds the full population and saves `generated/network_population.rds`.

- `student_roster.csv`  
  College student last names. Keep each last name unique.

- `create_student_samples.R`  
  Reads the roster and writes one cluster file per last name to
  `student_samples/`.

- `network_download.qmd`  
  Student page for the Quarto website. It lists the research topic, data
  definitions, and download links for every student dataset.

## How to run

```bash
quarto render generate_population.qmd
Rscript create_student_samples.R
quarto render network_download.qmd
```

Copy `network_download.qmd`, the rendered download page, and the
`student_samples/` folder to the Quarto website. The download links point to
`student_samples/LastName_cluster_metrics.csv`.

## Sampling plan

Each cluster has 8 servers and 21 days of one-minute metrics. A student sample
is one cluster, so alerts and performance can be compared across servers in
the same system. When the roster is no larger than the number of clusters,
each last name receives a different cluster.

## Patterns in the data

Load follows a weekday office cycle. Metrics move together: higher request
volume raises CPU, throughput, and usually latency. Each cluster has about
100 incidents. Most of them are recurrences of the same NIC fault on one
server. That fault becomes more frequent later in the window and is the
repeated issue that needs to be fixed. Each cluster also includes overload, a
hardware outage, congestion, failover onto the remaining servers, and a
memory leak that climbs across the last week. Several problems have warning
signs first, such as rising packet loss, short latency spikes, or climbing
memory. Alerts usually follow the metrics, but they can lag, miss a problem,
or fire when the minute looks healthy.

Incident labels are not included in the student file. The instructor log is
`generated/incident_log.csv`.
