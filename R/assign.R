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
#' Runs the QC capability with predicted and reference masks.
#' Dice and HD95 (millimetres) remain server-side; call run$assign(newobj), then
#' ds.mean or ds.quantileMean. Empty/empty gives Dice 1 and HD95 0; one empty
#' gives Dice 0 and missing HD95. Different physical grids are rejected.
#' @param x Predicted mask asset alias (same alias on each site).
#' @param reference Reference mask asset alias.
#' @param image_asset Source image asset.
#' @param handle Initialized imaging handle.
#' @param datasources DSI connections; NULL discovers default connections.
#' @param label_map Optional named list of organs, each with integer prediction
#'   and reference label vectors. NULL compares the union of positive labels.
#'   Either selector can instead be prediction_bit or reference_bit, a positive
#'   bit mask selecting voxels with any matching bit in an overlap-preserving
#'   integer label image. No anatomical priority is imposed on overlapping ROIs.
#' @param absent_reference In labelled mode, missing (default), empty (score
#'   the empty mask), or error. Missing labels never imply perfect agreement.
#' @param hd95 pooled (concatenated surface distances) or max_directed (maximum
#'   of the two directed 95th percentiles), in physical millimetres.
#' @param aggregate available or complete: average available organ scores or
#'   require every requested score. Each patient retains one row.
#' @return A workflow with status(), wait(), assign() methods.
#' @export
ds.imaging.segmentation.metrics <- function(x, reference, image_asset = "images",
    handle = "img", datasources = NULL, label_map = NULL,
    absent_reference = c("missing", "empty", "error"),
    hd95 = c("pooled", "max_directed"), aggregate = c("available", "complete")) {
  ds.imaging.qc.metrics(mask_asset = x, reference_mask_asset = reference,
    image_asset = image_asset, handle = handle, datasources = datasources,
    label_map = label_map, absent_reference = match.arg(absent_reference),
    hd95 = match.arg(hd95), aggregate = match.arg(aggregate))
}
