# Analyst-only example after a normal login. The manager registers `images` and
# the ordinary clinical table; the prepared server supplies imaging capabilities.
store_collection_analysis <- function(logins, expect_small_cohort = FALSE) {
  conns <- DSI::datashield.login(logins, assign = TRUE, symbol = "clinical")
  on.exit(DSI::datashield.logout(conns), add = TRUE)
  study <- dsImagingClient::ds.imaging.open(
    datasources = conns,
    resource = "images",
    newobj = "img"
  )
  on.exit(study$close(), add = TRUE, after = FALSE)
  qc <- dsImagingClient::ds.imaging.qc.metrics(datasources = conns)
  qc$wait(timeout = 300)
  qc$assign("features")
  dsBaseClient::ds.merge(
    x.name = "features",
    y.name = "clinical",
    by.x.names = "patient_id",
    by.y.names = "patient_id",
    newobj = "linked",
    datasources = conns
  )
  fit <- tryCatch(
    dsBaseClient::ds.glm(
      formula = "linked$image_mean ~ 1",
      family = "gaussian",
      datasources = conns
    ),
    error = function(e) list(error = conditionMessage(e))
  )
  if (expect_small_cohort) {
    # Three patients cannot estimate even one parameter at nfilter.glm = 0.33.
    stopifnot(
      is.null(fit$coefficients),
      length(fit$glm.overparameterized) > 0L,
      all(fit$glm.overparameterized == 1L)
    )
  } else {
    stopifnot(
      is.null(fit[["error", exact = TRUE]]),
      !is.null(fit$coefficients)
    )
  }
  result <- list(
    metadata = study$metadata(type = "both"),
    dimensions = dsBaseClient::ds.dim("linked", type = "both", datasources = conns),
    fit = fit
  )
  print(result)
  invisible(result)
}
