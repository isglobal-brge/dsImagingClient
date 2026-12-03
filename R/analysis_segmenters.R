# Module: Segmentation Provider Constructors

#' Use existing mask asset (no segmentation needed)
#' @param mask_asset Character; asset_id or alias of existing masks.
#' @return A segmenter spec.
#' @export
ds.imaging.segmenter.existing_mask <- function(mask_asset) {
  list(provider = "existing_mask_asset", mask_asset = mask_asset)
}

#' TotalSegmentator segmenter
#'
#' Requires an administrator-registered, verified bundle for the selected task,
#' including its auxiliary models and requested resolution. No weights download
#' during inference.
#' @param task Character; segmentation task (default "total").
#' @param fast Logical; use fast mode (default FALSE).
#' @param roi_subset Character vector or NULL; specific ROIs.
#' @return A segmenter spec.
#' @export
ds.imaging.segmenter.totalsegmentator <- function(task = "total", fast = FALSE,
                                            roi_subset = NULL) {
  list(provider = "totalsegmentator", task = task, fast = fast,
       roi_subset = roi_subset)
}

#' Historical TotalSegmentator v1 1.5-mm segmenter
#'
#' Uses the separate 1.5.7 capability, Tasks 251--255 and fold 0, with native
#' image geometry restored by upstream preprocessing. Produces a combined mask
#' with official v1 labels plus individual organ masks. Capability preparation
#' and pinned weights are administrator tasks; inference is offline.
#' @param roi_subset Character vector or NULL; names from the v1 class map.
#' @param device Character; "auto", "cpu", or "gpu". GPU requires availability.
#' @param nr_thr_resamp Positive integer; resampling threads.
#' @param nr_thr_saving Positive integer; output threads.
#' @param force_split Logical; use upstream volume splitting for large images.
#' @return A segmenter spec for the historical 1.5-mm total model.
#' @export
ds.imaging.segmenter.totalsegmentator_v1 <- function(roi_subset = NULL,
    device = "auto", nr_thr_resamp = 1L, nr_thr_saving = 1L, force_split = FALSE) {
  list(provider = "totalsegmentator_v1", task = "total", roi_subset = roi_subset,
       device = match.arg(device, c("auto", "cpu", "gpu")),
       nr_thr_resamp = nr_thr_resamp, nr_thr_saving = nr_thr_saving,
       force_split = force_split)
}

#' LungMask segmenter (lung/lobe specific)
#'
#' Requires an administrator-registered, verified bundle for the selected model.
#' Fused models also require their fill-model weights. No weights download
#' during inference.
#' @param model Character; "R231", "LTRCLobes", "LTRCLobes_R231", "R231CovidWeb".
#' @param force_cpu Logical; run on CPU even when an accelerator is available.
#' @param batch_size Positive integer; axial slices per inference batch.
#' @param volume_postprocessing Logical; upstream connected-component and hole processing.
#' @param tqdm_disable Logical; suppress upstream progress bars.
#' @return A segmenter spec.
#' @export
ds.imaging.segmenter.lungmask <- function(model = "R231", force_cpu = FALSE,
  batch_size = 20L, volume_postprocessing = TRUE, tqdm_disable = FALSE) {
  list(provider = "lungmask_infer", model_name = model, force_cpu = force_cpu,
       batch_size = batch_size, volume_postprocessing = volume_postprocessing,
       tqdm_disable = tqdm_disable)
}

#' Lightweight CT lung threshold segmenter
#'
#' Creates a deterministic whole-lung mask from CT intensities using
#' SimpleITK connected components. This is intended as a fast,
#' dependency-light demo/QC segmenter; use model-based segmenters for
#' production organ segmentation.
#'
#' @param threshold Numeric HU upper threshold for candidate lung air.
#' @param max_components Integer maximum internal air components to keep.
#' @param min_voxels Integer minimum component size in voxels.
#' @return A segmenter spec.
#' @export
ds.imaging.segmenter.ct_lung_threshold <- function(threshold = -320,
                                           max_components = 2L,
                                           min_voxels = 1000L) {
  list(provider = "ct_lung_threshold",
       threshold = threshold,
       max_components = as.integer(max_components),
       min_voxels = as.integer(min_voxels))
}

#' nnU-Net v2 segmenter
#'
#' Resolves an administrator-registered, verified model bundle on each server.
#' Its selected fold and checkpoint must already be present.
#' @param model_name Character; registered nnU-Net bundle task identifier.
#' @param fold Character; fold to use (default "all").
#' @return A segmenter spec.
#' @export
ds.imaging.segmenter.nnunet <- function(model_name, fold = "all") {
  list(provider = "nnunetv2_predict", model_name = model_name, fold = fold)
}

#' MONAI bundle segmenter
#'
#' Uses an administrator-registered, digest-verified bundle, including its
#' inference configuration and all weights. Inference is offline.
#' Each admitted sample must produce
#' exactly one mask with matching image geometry; mask bodies stay server-side.
#' @param bundle_name Character; registered MONAI bundle task identifier.
#' @return A segmenter spec.
#' @export
ds.imaging.segmenter.monai_bundle <- function(bundle_name) {
  list(provider = "monai_bundle_infer", bundle_name = bundle_name)
}
