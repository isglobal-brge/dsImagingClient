#' Assign patient measurements to an ordinary DataSHIELD data frame
#'
#' Every row remains in the server session. Use dsBaseClient::ds.merge to join
#' clinical tables and the regular dsBase/dsSurvival statistical toolbox.
#' The patient identifier is always included, also with column selection.
#' @param x Asset alias, per-site asset identifiers, or workflow status results.
#' @param newobj Name of the assigned data frame.
#' @param columns Optional column names; the patient key is always retained.
#' @param scans Repeated-scan rule: first (lexicographically smallest sample),
#'   mean (numeric averages), or error. Default first preserves frozen risk.
#' @param syntactic_names Repair column names for formulas.
#' @param handle Initialized imaging handle.
#' @param datasources DSI connections; NULL discovers the default connections.
#' @return Invisibly TRUE; no patient data are returned.
#' @export
ds.imaging.assign <- function(x, newobj, columns = NULL, scans = c("first", "mean", "error"),
    syntactic_names = FALSE, handle = "img", datasources = NULL) {
  ds.imaging.load_asset(asset_id = x, symbol = newobj, columns = columns,
    scans = match.arg(scans), syntactic_names = syntactic_names,
    handle = handle, datasources = datasources)
}

#' Compute per-patient segmentation agreement
#'
#' Runs the QC capability with predicted and reference binary foreground masks.
#' Dice and HD95 (millimetres) remain server-side; call run$assign(newobj), then
#' ds.mean or ds.quantileMean. Empty/empty gives Dice 1 and HD95 0; one empty
#' gives Dice 0 and missing HD95. Different physical grids are rejected.
#' @param x Predicted mask asset alias (same alias on each site).
#' @param reference Reference mask asset alias.
#' @param image_asset Source image asset.
#' @param handle Initialized imaging handle.
#' @param datasources DSI connections; NULL discovers default connections.
#' @return A workflow with status(), wait(), assign() methods.
#' @export
ds.imaging.segmentation.metrics <- function(x, reference, image_asset = "images",
    handle = "img", datasources = NULL) {
  ds.imaging.qc.metrics(mask_asset = x, reference_mask_asset = reference,
    image_asset = image_asset, handle = handle, datasources = datasources)
}
