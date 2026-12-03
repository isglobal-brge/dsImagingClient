# Module: Dataset Assets

#' List Dataset Assets
#'
#' Calls \code{imagingAssetsDS()} on each server to retrieve the names
#' and types of assets available in the imaging dataset.
#'
#' @param conns DSI connections object.
#' @param handle Character; symbol name of the imaging handle
#'   (default \code{"img"}).
#' @param type Combine, split, or both. Combined inventories retain a study column.
#' @return A combined data frame, per-site list, or Study.Specific/Combined list.
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
ds.imaging.assets <- function(conns = NULL, handle = "img", datasources = NULL, type = c("combine", "split", "both")) {
  conns <- .imaging_connections(conns, datasources)
  .imaging_inventory_result(.ds_safe_aggregate(conns, expr = call("imagingAssetsDS", handle)),
    conns, match.arg(type))
}
