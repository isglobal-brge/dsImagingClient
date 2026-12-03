#' Summarize an assigned object or an imaging resource
#'
#' Assigned data use dsBaseClient directly. Numeric summaries use its weighted
#' quantile approximation for combine; data frame summaries show dimensions and
#' column names; categorical summaries use ds.table. No rows or pixels return.
#' @param x Assigned object or vector name; NULL describes the imaging resource.
#' @param type Combine, split, or both. Where dsBase lacks a both form the
#'   result has Study.Specific and Combined components.
#' @param datasources DSI connections; NULL discovers default connections.
#' @param conns Compatibility alias for datasources.
#' @param handle Initialized imaging resource handle.
#' @return Disclosure-controlled summaries, without patient rows.
#' @export
ds.imaging.summary <- function(x = NULL, type = c("combine", "split", "both"),
    datasources = NULL, conns = NULL, handle = "img") {
  if (is.list(x) || inherits(x, "DSConnection")) { conns <- x; x <- NULL }
  conns <- .imaging_connections(conns, datasources)
  type <- match.arg(type)
  if (is.null(x)) return(list(metadata = ds.imaging.metadata(conns,
    handle = handle, type = type), assets = ds.imaging.catalog(conns, handle = handle, type = type)))
  sites <- .imaging_base("ds.summary", list(x = x, datasources = conns))
  if (type == "split") return(sites)
  classes <- .imaging_base("ds.class", list(x = x, datasources = conns))
  if (all(vapply(classes, function(x) any(x %in% c("numeric", "integer")), logical(1)))) {
    combined <- ds.imaging.quantileMean(x, type = "combine", datasources = conns)
  } else if (all(vapply(classes, function(x) any(x %in% c("data.frame", "matrix")), logical(1)))) {
    combined <- list(dimensions = ds.imaging.dim(x, "combine", conns),
      columns = ds.imaging.colnames(x, "combine", conns))
  } else {
    combined <- ds.imaging.table(x, "combine", conns)
  }
  .imaging_summary_result(sites, combined, type)
}
