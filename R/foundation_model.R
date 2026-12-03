#' Extract frozen Pai CT foundation-model features and risk
#'
#' Uses the admitted tumour seed or centroid at each site. Complete 4096-feature
#' vectors and the frozen logistic-head death risk remain server-side assets.
#' The research SimpleITK pipeline is the default for released-feature parity.
#' The two package API transforms and synthetic network remain selectable.
#'
#' @param conns DataSHIELD connections.
#' @param handle Initialized imaging handle at every site.
#' @param image_asset Admitted native CT image asset.
#' @param profile Immutable preprocessing profile identifier.
#' @param alias Optional server-side asset alias.
#' @param symbol Optional server-side workflow symbol.
#' @return Opaque workflow submission handles; no images, embeddings or scores.
#' @export
ds.imaging.foundation_model <- function(conns, handle = "img", image_asset = "images",
    profile = "pai_ct_research_sitk_v1", alias = NULL, symbol = NULL) {
  if (!is.character(profile) || length(profile) != 1L || is.na(profile) ||
      !profile %in% c("pai_ct_research_sitk_v1", "pai_ct_historical_a21",
                     "pai_ct_current_1f1c0c8", "pai_ct_synthetic_v1"))
    stop("Unknown foundation-model profile.", call. = FALSE)
  .assign_domain_workflow(conns, "imagingProcessFoundationModelDS",
    list(handle = handle, image_asset = image_asset, profile = profile, alias = alias),
    symbol = symbol)
}
