# Module: Segment + Extract Chained Workflow

#' Segment images then extract radiomics features
#'
#' Chains segmentation and extraction into a single job.
#' Checks for existing masks and radiomics before recomputing.
#'
#' @param conns DSI connections object.
#' @param dataset_id Character or NULL; optional dataset identifier. The server
#'   derives it from \code{handle} and verifies any supplied value.
#' @param image_asset Character; asset_id or alias for images.
#' @param segmenter A segmenter from ds.imaging.segmenter.*().
#' @param profile A radiomics profile from ds.imaging.radiomics.profile.*().
#' @param visibility Compatibility argument. Complete validated outputs are
#'   shared server-side; this argument cannot alter server publication policy.
#' @param batch_size Retained for source compatibility; the dedicated chained
#'   workflow is one server-owned job and does not accept client-side batches.
#' @param poll_interval Numeric; seconds between status checks.
#' @param timeout Numeric; max seconds to wait. Set to 0 for fire-and-forget.
#' @param handle Character; initialized imaging handle (default \code{"img"}).
#' @param symbol Character or NULL; target server-side workflow symbol.
#' @return A workflow submission when \code{timeout = 0}; otherwise its final
#'   disclosure-controlled status, or a timeout response.
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param newobj Optional assignment destination; overrides the legacy symbol argument.
ds.imaging.radiomics.segment_and_extract <- function(conns = NULL, dataset_id = NULL,
                                               image_asset = "images",
                                               segmenter,
                                               profile = ds.imaging.radiomics.profile.ibsi_ct_3d(),
                                               visibility = "shared",
                                               batch_size = 10L,
                                               poll_interval = 15,
                                               timeout = 14400,
                                               handle = "img",
                                               symbol = NULL, datasources = NULL, newobj = NULL) {
  if (!is.null(newobj)) symbol <- newobj
  conns <- .imaging_connections(conns, datasources)
  .require_shared_workflow_visibility(visibility)
  request <- list(
    handle = handle,
    dataset_id = dataset_id,
    image_asset = image_asset,
    segmenter = segmenter,
    profile = profile
  )
  submission <- .assign_domain_workflow(
    conns, "imagingProcessSegmentAndExtractDS", request, symbol = symbol)
  if (identical(timeout, 0) || identical(timeout, 0L)) {
    submission$action <- "kicked_off"
    return(submission)
  }
  status <- .imaging_wait_status(
    function() .imaging_status_by_site(conns, submission),
    timeout, poll_interval,
    on_timeout = function(values) {
      warning("The servers continue processing; use ds.imaging.workflow.status().",
        call. = FALSE)
      list(action = "timeout", symbol = submission$symbol, handle = handle,
        tracking_id = submission$tracking_id, status = values)
    })
  if (identical(status$action, "timeout")) return(status)
  .collection_response(status, "Workflow status")
}
