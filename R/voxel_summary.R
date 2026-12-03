#' Request an approved voxel-map ROI summary
#' @param conns DataSHIELD connections.
#' @param summary_id Public administrator-registered summary protocol.
#' @param handle Authorized imaging handle.
#' @return Gated site means of fixed patient ROI measurements; never maps,
#'   per-patient measurements, counts, paths or voxel arrays.
#' @export
ds.imaging.maps.summary <- function(conns, summary_id, handle = "img") {
  .imaging_validate_symbol(handle)
  if (!.imaging_public_token(summary_id)) stop("A public summary identifier is required.", call. = FALSE)
  .ds_safe_aggregate(conns, call("imagingMapSummaryDS", handle, summary_id))
}
