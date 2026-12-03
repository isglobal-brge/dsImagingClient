# Run from the package root with an explicitly prepared R_LIBS_USER.
# Unit coverage is mandatory: a missing dependency or skipped case fails CI.
if (!requireNamespace("testthat", quietly = TRUE)) {
  stop("Install the declared testthat dependency before running client tests.")
}
results <- testthat::test_local(".", reporter = "summary", stop_on_failure = FALSE)
cases <- as.data.frame(results)
coverage <- list(
  R = getRversion(), DSI = utils::packageVersion("DSI"),
  files = length(unique(cases$file)), tests = nrow(cases),
  assertions_passed = sum(cases$passed), assertions_failed = sum(cases$failed),
  errors = sum(cases$error), skipped = sum(cases$skipped),
  warnings = sum(cases$warning))
coverage$R <- as.character(coverage$R)
coverage$DSI <- as.character(coverage$DSI)
cat("\nClient coverage:\n")
print(coverage)
report <- Sys.getenv("DSIMAGING_TEST_REPORT", "")
if (nzchar(report)) {
  jsonlite::write_json(coverage, report, auto_unbox = TRUE, pretty = TRUE)
}
if (any(unlist(coverage[c("assertions_failed", "errors", "skipped", "warnings")]) > 0)) {
  stop("Client test coverage contains failures, skips or warnings.")
}
