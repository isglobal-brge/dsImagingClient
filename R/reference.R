#' Assign an image reference for another server-side package
#'
#' Assigns an opaque, session-bound reference without opening Python or
#' submitting compute work. An approved server method can consume the symbol
#' through the dsImaging version-1 reference contract. Images, source routes,
#' patient mappings and credentials stay at the site; the consuming method
#' must apply its own disclosure controls. Destroying the imaging handle
#' revokes its references.
#'
#' @param conns Named DSI connections, or one DSI connection.
#' @param symbol Target server symbol for the image reference.
#' @param asset Source asset name, opaque derived asset ID, or named site IDs /
#'   workflow status results (including voxel map assets).
#' @param handle Initialized imaging handle symbol.
#' @return Invisibly TRUE; no image bytes or reference bearer are returned.
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param newobj Optional assignment destination; overrides the legacy symbol argument.
ds.imaging.reference <- function(conns = NULL, symbol = "images_ref", asset = "images",
                                 handle = "img", datasources = NULL, newobj = NULL) {
  if (!is.null(newobj)) symbol <- newobj
  conns <- .imaging_connections(conns, datasources)
  conns <- .imaging_study_connections(conns)
  symbol <- .imaging_validate_symbol(symbol)
  handle <- .imaging_validate_symbol(handle)
  assets <- tryCatch(.imaging_asset_ids_by_server(conns, asset),
    error = function(e) stop("asset must name server assets, never a path.", call. = FALSE))
  .imaging_require_symbol_absent(conns, symbol)
  .imaging_require_symbol_present(conns, handle)
  complete <- FALSE
  on.exit({
    if (!complete) {
      cleanup <- tryCatch(.imaging_remove_symbol_exact(conns, symbol),
        error = function(e) list(failures = "unknown node"))
      if (length(cleanup$failures)) warning(
        "Image reference cleanup was incomplete on: ",
        paste(cleanup$failures, collapse = ", "), ".", call. = FALSE)
    }
  }, add = TRUE)
  for (selected_asset in unique(unname(assets))) {
    selected <- conns[names(assets)[assets == selected_asset]]
    .imaging_assign_exact(selected, "Image reference assignment", function(success, error) {
      .imaging_dsi_assign("datashield.assign.expr", selected, symbol = symbol,
        expr = call("imagingReferenceDS", handle, selected_asset), success = success,
        error = error)
    })
  }
  complete <- TRUE
  invisible(TRUE)
}
