#' Standard DataSHIELD summaries of assigned imaging measurements
#'
#' These are thin dsBaseClient conveniences. All validity checks, disclosure
#' controls, pooling algorithms and return objects come from dsBaseClient.
#' Calling the corresponding dsBaseClient function directly is equivalent.
#' @param x Name of a server-side vector (for example "metrics$dice") or table.
#' @param type Combine, split, or both, with dsBaseClient semantics.
#' @param datasources DSI connections; NULL discovers default connections.
#' @param ... Other arguments passed to dsBaseClient.
#' @return The unmodified dsBaseClient result, containing study-specific and/or
#'   pooled components as requested by type.
#' @export
ds.imaging.mean <- function(x, type = c("combine", "split", "both"), datasources = NULL) {
  .imaging_base("ds.mean", list(x = x, type = match.arg(type), datasources = datasources))
}

#' @rdname ds.imaging.mean
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param type Combine, split, or both; standard DataSHIELD summary semantics.
ds.imaging.quantileMean <- function(x, type = c("combine", "split", "both"), datasources = NULL) {
  type <- match.arg(type)
  if (type == "both") return(list(Study.Specific = .imaging_base("ds.quantileMean",
    list(x = x, type = "split", datasources = datasources)), Combined = .imaging_base("ds.quantileMean",
    list(x = x, type = "combine", datasources = datasources))))
  .imaging_base("ds.quantileMean", list(x = x, type = type, datasources = datasources))
}

#' @rdname ds.imaging.mean
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param type Combine, split, or both; standard DataSHIELD summary semantics.
ds.imaging.dim <- function(x, type = c("combine", "split", "both"), datasources = NULL) {
  .imaging_base("ds.dim", list(x = x, type = match.arg(type), datasources = datasources))
}

#' @rdname ds.imaging.mean
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param type Combine, split, or both; standard DataSHIELD summary semantics.
ds.imaging.table <- function(x, type = c("combine", "split", "both"), datasources = NULL, ...) {
  .imaging_base("ds.table", c(list(rvar = x, type = match.arg(type), datasources = datasources), list(...)))
}

.imaging_base <- function(name, args) {
  if (!requireNamespace("dsBaseClient", quietly = TRUE))
    stop("Install dsBaseClient to use standard DataSHIELD summaries.", call. = FALSE)
  do.call(getExportedValue("dsBaseClient", name), args)
}

#' @rdname ds.imaging.mean
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param type Combine, split, or both; standard DataSHIELD summary semantics.
ds.imaging.colnames <- function(x, type = c("combine", "split", "both"), datasources = NULL) {
  type <- match.arg(type)
  values <- .imaging_base("ds.colnames", list(x = x, datasources = datasources))
  .imaging_summary_result(values, Reduce(union, values), type)
}

.imaging_summary_result <- function(sites, combined, type) {
  switch(type, split = sites, combine = combined,
    both = list(Study.Specific = sites, Combined = combined))
}


# Catalog entries are public asset descriptors, never patient rows.
.imaging_inventory_result <- function(values, conns, type) {
  values <- .imaging_exact_workflow_results(values, conns, "Imaging inventory")
  combined <- do.call(rbind, lapply(names(values), function(site) {
    frame <- values[[site]]
    if (!is.data.frame(frame)) stop("Imaging inventory returned an invalid response.", call. = FALSE)
    data.frame(study = rep(site, nrow(frame)), frame, stringsAsFactors = FALSE)
  }))
  rownames(combined) <- NULL
  .imaging_summary_result(values, combined, type)
}
