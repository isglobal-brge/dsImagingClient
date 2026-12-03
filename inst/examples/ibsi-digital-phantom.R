# The digital phantom is public. One phantom is one observation: standard
# dsBase suppression still applies; the administrator harness supplies its
# ungated public-reference validation table separately. Do not duplicate it.
source(system.file("examples", "segmentation-eval-common.R", package = "dsImagingClient"))
ibsi_digital_phantom <- function(logins = NULL, datasources = NULL, resource = "images",
    mask_asset = "masks", profile = list(name = "ibsi_digital_phantom_v1"),
    benchmark = NULL, timeout = 900, evidence_label = "public digital phantom") {
  if (is.null(benchmark)) benchmark <- utils::read.csv(system.file("examples", "data",
    "ibsi-digital-benchmarks.csv", package = "dsImagingClient"), stringsAsFactors = FALSE)
  seg_eval_session(logins, datasources, function(conns) {
    dsImagingClient::ds.imaging.open(resource = resource, newobj = "img", datasources = conns)
    run <- dsImagingClient::ds.imaging.radiomics.extract(mask_asset = mask_asset,
      profile = profile, newobj = "features_run", datasources = conns)
    run$wait(timeout = timeout)
    run$assign("features", scans = "error")
    dsBaseClient::ds.merge("features", "clinical", by.x.names = "patient_id",
      by.y.names = "patient_id", all.x = TRUE, newobj = "linked", datasources = conns)
    summaries <- stats::setNames(lapply(unique(benchmark$feature), function(feature)
      seg_eval_attempt(dsBaseClient::ds.mean(paste0("linked$", feature), "both", datasources = conns))),
      unique(benchmark$feature))
    comparison <- benchmark
    comparison$reproduced <- vapply(benchmark$feature, function(feature)
      seg_eval_mean(summaries[[feature]]), numeric(1))
    # Match the official workbook's truncation to the reference precision.
    comparison$truncated_error <- trunc(abs(comparison$reference - comparison$reproduced) *
      10^comparison$decimal_places) / 10^comparison$decimal_places
    comparison$pass <- comparison$truncated_error <= comparison$tolerance
    comparison$evidence <- evidence_label
    seg_eval_finish(list(summaries = summaries,
      joined_dimensions = dsBaseClient::ds.dim("linked", "both", datasources = conns),
      interpretation = "Feature/configuration comparisons only; unavailable aggregates remain NA."), comparison)
  })
}
