#!/usr/bin/env Rscript
# Single entry point. All manager/service setup lives here, outside shown code.
args <- commandArgs(TRUE)
if (length(args) != 1L) {
  stop("Supply a fresh private output directory.")
}
state <- args[[1]]
dir.create(state, recursive = TRUE, showWarnings = FALSE, mode = "0700")
state <- normalizePath(state)
client <- normalizePath(getwd())
stopifnot(file.exists(file.path(client, "tools/articles/prepare_public.py")))
mode <- Sys.getenv("DOCS_BACKEND", "dslite")
options(datashield.progress = FALSE, datashield.errors.print = FALSE)
suppressPackageStartupMessages(library(dsImagingClient))
suppressPackageStartupMessages(library(dsBaseClient))
suppressPackageStartupMessages(library(dsHPCClient))
if (mode == "opal") {
  suppressPackageStartupMessages(library(DSOpal))
  logins <- read.csv(Sys.getenv("DOCS_OPAL_LOGINS"), stringsAsFactors = FALSE)
  # The private CSV has standard DSLoginBuilder columns and prepared resources.
} else if (mode == "dslite") {
  suppressPackageStartupMessages(library(DSLite))
  suppressPackageStartupMessages(library(dsImaging))
  suppressPackageStartupMessages(library(dsHPC))
  server_source <- normalizePath(Sys.getenv("DOCS_SERVER_SOURCE"), mustWork = TRUE)
  manager_source <- normalizePath(Sys.getenv("DOCS_MANAGER_SOURCE"), mustWork = TRUE)
  harness <- normalizePath(Sys.getenv("DOCS_HARNESS"), mustWork = TRUE)
  python <- Sys.getenv("DSIMAGING_TEST_PYTHON")
  cache <- strsplit(Sys.getenv("DOCS_SAMPLE_CACHE"), .Platform$path.sep, fixed = TRUE)[[1]]
  cache <- cache[nzchar(cache)]
  command <- c(
    file.path(client, "tools/articles/prepare_public.py"),
    "--harness", harness,
    "--server", server_source,
    "--manager", manager_source,
    "--output", file.path(state, "public"),
    unlist(lapply(cache, function(path) c("--cache-root", path)))
  )
  public_store <- Sys.getenv("DOCS_PUBLIC_STORE", file.path(state, "public"))
  if (!nzchar(Sys.getenv("DOCS_PUBLIC_STORE"))) {
    result <- processx::run(python, command, timeout = 850)
    writeLines(result$stdout, file.path(state, "public-preparation.log"))
  }
  public_store <- normalizePath(public_store, mustWork = TRUE)
  source(file.path(server_source, "tests/integration/helpers.R"))
  IntegrationServer$set("public", "aggregate", function(sid, expr) {
    integration_tick(self)
    self$scope(function() super$aggregate(sid, expr))
  }, overwrite = TRUE)
  specs <- jsonlite::read_json(file.path(public_store, "registration.json"), simplifyVector = FALSE)
  builder <- DSI::DSLoginBuilder$new()
  servers <- list()
  for (site in names(specs)) {
    home <- file.path(state, site)
    for (directory in c(
      "hpc", "hpc/artifacts", "hpc/runners", "hpc/publish",
      "hpc/staging", "hpc/locks", "imaging", "dslite"
    )) {
      dir.create(file.path(home, directory), recursive = TRUE, showWarnings = FALSE, mode = "0700")
    }
    policy <- integration_policy(
      file.path(home, "hpc"), "trusted",
      file.path(server_source, "tests/integration")
    )
    policy_doc <- jsonlite::read_json(policy$dshpc.delegation_policy_file, simplifyVector = FALSE)
    policy_doc$max_input_bytes <- 512 * 1024^2
    policy_doc$max_output_bytes <- 128 * 1024^2
    jsonlite::write_json(policy_doc, policy$dshpc.delegation_policy_file, auto_unbox = TRUE)
    opts <- c(list(
      dshpc.home = file.path(home, "hpc"),
      dsimaging.data_dir = file.path(home, "imaging"),
      dsimaging.analysis.home = file.path(home, "imaging"),
      dsimaging.asset_db = file.path(home, "imaging/assets.sqlite"),
      dshpc.worker_autostart = FALSE,
      dshpc.mode = "development",
      dshpc.executor_backend = "external",
      dshpc.max_retries = 0L,
      dshpc.backend_command_timeout_secs = 240,
      installation_test = TRUE
    ), policy)
    resource <- dsImaging::imaging_collection_resource(specs[[site]]$settings)
    clinical <- read.csv(specs[[site]]$clinical, stringsAsFactors = FALSE)
    server <- IntegrationServer$new(
      tables = list(clinical = clinical),
      resources = list(images = resource),
      config = DSLite::defaultDSConfiguration(include = c("dsBase", "dsImaging", "dsHPC")),
      strict = TRUE,
      home = file.path(home, "dslite")
    )
    server$site_opts <- opts
    server$site_env <- c(
      DSHPC_HOME = opts$dshpc.home,
      DSIMAGING_DATA_DIR = opts$dsimaging.data_dir,
      DSIMAGING_ANALYSIS_HOME = opts$dsimaging.analysis.home,
      DSIMAGING_ASSET_DB = opts$dsimaging.asset_db,
      DSHPC_DISABLE_AUTOSTART = "1"
    )
    server$scope(function() {
      db <- dsHPC:::.db_connect()
      dsHPC:::.db_close(db)
      dsImaging::prepare("radiomics-cpu", python = python)
      dsImaging::prepare("segmentation-cpu", variant = "threshold", python = python)
    })
    servers[[site]] <- server
    assign(paste0("docs_", site), server, envir = .GlobalEnv)
    builder$append(server = site, url = paste0("docs_", site), table = "clinical", driver = "DSLiteDriver")
  }
  logins <- builder$build()
} else {
  stop("DOCS_BACKEND must be dslite or opal.")
}
conns <- DSI::datashield.login(logins, assign = TRUE, symbol = "clinical")
article_env <- new.env(parent = globalenv())
article_env$conns <- conns
article_env$logins <- logins
knitr::opts_chunk$set(
  echo = TRUE, error = FALSE, warning = TRUE, message = FALSE,
  collapse = TRUE, comment = "#>"
)
# Avoid hidden execution on pkgdown builds: knit once to ordinary Markdown
# fences, then retain .Rmd for article discovery. No values are edited by hand.
clean_output <- function(path) {
  writeLines(sub("[ \t]+$", "", readLines(path)), path)
}
articles <- c(
  "first-look", "radiomics-models", "segmentation-metrics",
  "foundation-embeddings", "recovering-runs"
)
started <- Sys.time()
for (article in articles) {
  if (article != articles[[1]]) {
    DSI::datashield.logout(article_env$conns)
    article_env$conns <- DSI::datashield.login(logins, assign = TRUE, symbol = "clinical")
  }
  source <- file.path(client, "vignettes", paste0(article, ".Rmd.orig"))
  output <- sub("[.]orig$", "", source)
  resource_name <- Sys.getenv("DOCS_IMAGE_RESOURCE", "images")
  if (mode == "opal" && resource_name != "images") {
    # Render the same public selector that is executed; never rewrite outputs.
    input <- gsub(
      'resource = "images"',
      paste0("resource = ", encodeString(resource_name, quote = '"')),
      readLines(source),
      fixed = TRUE
    )
    knitr::knit(text = input, output = output, envir = article_env, quiet = TRUE)
  } else {
    knitr::knit(source, output = output, envir = article_env, quiet = TRUE)
  }
  clean_output(output)
  if (mode == "dslite" && article == "first-look") {
    stopifnot(article_env$metadata$Combined$n_privacy_units == 6L)
  }
  if (mode == "dslite" && article == "radiomics-models") {
    stopifnot(
      all(article_env$pooled$glm.overparameterized == 1L),
      all(article_env$site_a_fit$glm.overparameterized == 1L),
      all(article_env$site_b_fit$glm.overparameterized == 1L),
      is.null(article_env$pooled$coefficients)
    )
  }
  if (mode == "dslite" && article == "foundation-embeddings") {
    stopifnot(!exists("embedding", envir = article_env, inherits = FALSE))
  }
  cat("KNIT ", article, "\n", sep = "")
}
hpc_client <- Sys.getenv("DOCS_HPC_CLIENT_SOURCE")
if (nzchar(hpc_client)) {
  source <- file.path(hpc_client, "vignettes/observing-runs.Rmd.orig")
  knitr::knit(source, output = sub("[.]orig$", "", source), envir = article_env, quiet = TRUE)
  clean_output(sub("[.]orig$", "", source))
  cat("KNIT observing-runs\n")
}
DSI::datashield.logout(article_env$conns)
versions <- vapply(c(
  "DSI", "DSLite", "dsBase", "dsBaseClient", "dsImaging", "dsImagingClient",
  "dsHPC", "dsHPCClient", "knitr"
), function(package) {
  as.character(utils::packageVersion(package))
}, character(1))
jsonlite::write_json(list(
  backend = mode,
  versions = as.list(versions),
  articles = articles,
  elapsed_seconds = as.numeric(difftime(Sys.time(), started, units = "secs")),
  r_version = as.character(getRversion()),
  source_sha256 = as.list(setNames(vapply(articles, function(article) {
    digest::digest(file = file.path(client, "vignettes", paste0(article, ".Rmd.orig")), algo = "sha256")
  }, character(1)), articles)),
  knitted_sha256 = as.list(setNames(vapply(articles, function(article) {
    digest::digest(file = file.path(client, "vignettes", paste0(article, ".Rmd")), algo = "sha256")
  }, character(1)), articles)),
  hpc_client_article = if (nzchar(hpc_client)) list(
    source_sha256 = digest::digest(
      file = file.path(hpc_client, "vignettes/observing-runs.Rmd.orig"),
      algo = "sha256"
    ),
    knitted_sha256 = digest::digest(
      file = file.path(hpc_client, "vignettes/observing-runs.Rmd"),
      algo = "sha256"
    )
  ) else NULL,
  disclosure = "Unmodified dsBase defaults; no duplicated patients",
  service = if (mode == "dslite") "Signed local scheduler simulation; no hardware confidentiality" else "DSOpal"
), file.path(state, "run-evidence.json"), auto_unbox = TRUE, pretty = TRUE)
