# Module: Label Discovery
# Query available label sets for an imaging dataset.

#' Legacy label-set discovery
#'
#' Unrestricted manifest label discovery is retired. The server admits only the
#' manifest-declared label through handle-scoped workflows.
#'
#' @param conns DSI connections object.
#' @param symbol Character; the imaging handle symbol (default "img").
#' @return This function always errors with migration guidance.
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param newobj Optional assignment destination; overrides the legacy symbol argument.
ds.imaging.labels <- function(conns = NULL, symbol = "img", datasources = NULL, newobj = NULL) {
  if (!is.null(newobj)) symbol <- newobj
  stop("Label-set discovery is no longer available. Use ",
    "ds.imaging.label_distribution() for the admitted manifest label.",
    call. = FALSE)
}

#' Disclosure-controlled label distribution for an imaging dataset
#'
#' Tabulates the manifest-declared label at patient level on each node. The
#' server withholds the complete distribution when any cell is below its
#' DataSHIELD \code{nfilter.tab} threshold; otherwise it returns exact counts.
#' Image pixels never leave the node.
#'
#' @param conns DSI connections object.
#' @param symbol Character; the imaging handle symbol (default "img").
#' @param column Character or NULL; must be the dataset's declared
#'   \code{metadata.label_col}; NULL selects that declared column.
#' @param type Combine, split, or both. Counts are summed across sites; any
#'   suppressed site withholds the combined distribution.
#' @return Data frames with columns \code{label} and \code{n}; both returns
#'   Study.Specific and Combined components.
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param newobj Optional assignment destination; overrides the legacy symbol argument.
ds.imaging.label_distribution <- function(conns = NULL, symbol = "img", column = NULL, datasources = NULL, newobj = NULL, type = c("combine", "split", "both")) {
  if (!is.null(newobj)) symbol <- newobj
  conns <- .imaging_connections(conns, datasources)
  cc <- if (is.null(column)) call("imagingLabelDistDS", symbol)
        else call("imagingLabelDistDS", symbol, column)
  values <- .ds_safe_aggregate(conns, cc)
  values <- .imaging_exact_workflow_results(values, conns, "Label distribution")
  combined <- if (any(vapply(values, nrow, integer(1)) == 0L)) {
    data.frame(label = character(), n = integer())
  } else {
    stats::aggregate(n ~ label, data = do.call(rbind, values), FUN = sum)
  }
  .imaging_summary_result(values, combined, match.arg(type))
}
