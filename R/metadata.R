# Module: Dataset Metadata

#' Get Imaging Dataset Metadata
#'
#' Calls \code{imagingMetadataDS()} on each server to retrieve
#' disclosure-safe metadata about the imaging dataset.
#'
#' @param conns DSI connections object.
#' @param handle Character; symbol name of the imaging handle
#'   (default \code{"img"}).
#' @return Named list of per-server metadata.
#' @examples
#' \dontrun{
#' # conns <- DSI::datashield.login(...)  # live DataSHIELD session
#' ds.imaging.init(conns, resource = "lung_ct_res", symbol = "img")
#' str(ds.imaging.metadata(conns, "img"))
#' }
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param type Combine, split, or both; standard DataSHIELD summary semantics.
ds.imaging.metadata <- function(conns = NULL, handle = "img", datasources = NULL, type = c("combine", "split", "both")) {
  conns <- .imaging_connections(conns, datasources)
  type <- match.arg(type)
  values <- .ds_safe_aggregate(conns, expr = call("imagingMetadataDS", handle))
  values <- .imaging_exact_workflow_results(values, conns, "Imaging metadata")
  combined <- list(Nstudies = length(values))
  for (field in c("n_samples", "n_privacy_units", "n_assets"))
    combined[[field]] <- sum(vapply(values, function(x) as.numeric(x[[field]]), numeric(1)))
  for (field in c("dataset_id", "modality", "task_types", "columns", "privacy_unit", "privacy_unit_col"))
    combined[[field]] <- unique(unlist(lapply(values, `[[`, field), use.names = FALSE))
  .imaging_summary_result(values, combined, type)
}
