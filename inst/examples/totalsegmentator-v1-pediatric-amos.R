# Analyst-only independent v1 evaluation. AMOS references use released labels;
# pediatric references preserve overlapping RTSTRUCTs in eleven independent bits.
source(system.file("examples", "segmentation-eval-common.R", package = "dsImagingClient"))
totalsegmentator_v1_pediatric_amos <- function(logins = NULL, datasources = NULL,
    resource = "images", reference_asset = "masks", predicted_asset = NULL,
    pediatric_sites = "pediatric", adult_sites = c("center", "people"),
    segmenter = dsImagingClient::ds.imaging.segmenter.totalsegmentator_v1(),
    label_map = NULL, label_maps_by_site = NULL, timeout = 900, evidence_label = "observed cohort") {
  default_mapping <- is.null(label_map)
  if (is.null(label_map)) {
    organs <- c("spleen", "kidney_right", "kidney_left", "gallbladder", "liver", "stomach",
      "pancreas", "adrenal_gland_right", "adrenal_gland_left", "duodenum", "urinary_bladder")
    # TotalSegmentator v1's 104-label map -> AMOS22's released label map.
    prediction <- c(1L, 2L, 3L, 4L, 5L, 6L, 10L, 11L, 12L, 56L, 104L)
    reference <- c(1L, 2L, 3L, 4L, 6L, 7L, 10L, 11L, 12L, 13L, 14L)
    label_map <- stats::setNames(Map(function(p, r) list(prediction = p, reference = r),
      prediction, reference), organs)
  }
  seg_eval_session(logins, datasources, function(conns) {
    stopifnot(length(pediatric_sites) > 0L, length(adult_sites) > 0L,
      !length(intersect(pediatric_sites, adult_sites)),
      setequal(c(pediatric_sites, adult_sites), names(conns)))
    study <- dsImagingClient::ds.imaging.open(resource = resource, newobj = "img", datasources = conns)
    if (is.null(predicted_asset)) {
      plan <- study$segmentation(segmenter = segmenter,
        alias = "totalseg_v1_prediction")
      plan$check()
      run <- plan$submit(newobj = "segmentation")
      run$wait(timeout = timeout)
      run$assign("predicted_masks")
      predicted_asset <- "totalseg_v1_prediction"
    }
    for (site in names(conns)) {
      mapping <- label_maps_by_site[[site]]
      if (is.null(mapping)) {
        mapping <- label_map
        if (default_mapping && site %in% pediatric_sites) mapping <- stats::setNames(
          lapply(seq_along(label_map), function(i) list(prediction = label_map[[i]]$prediction,
            reference_bit = as.integer(2^(i-1)))), names(label_map))
      }
      metrics <- dsImagingClient::ds.imaging.segmentation.metrics(predicted_asset, reference_asset,
        label_map = mapping, absent_reference = "missing", hd95 = "max_directed",
        aggregate = "available", datasources = conns[site])
      metrics$wait(timeout = timeout)
      metrics$assign("measurements", scans = "error")
    }
    dsBaseClient::ds.merge("measurements", "clinical", by.x.names = "patient_id",
      by.y.names = "patient_id", all.x = TRUE, newobj = "linked", datasources = conns)
    columns <- c("dice", paste0("dice_", names(label_map)), paste0("reference_present_", names(label_map)))
    summaries <- seg_eval_summaries("linked", columns, conns)
    groups <- lapply(list(pediatric = pediatric_sites, adult = adult_sites), function(sites)
      seg_eval_summaries("linked", c("dice", "dice_adrenal_gland_left"), conns[sites]))
    model <- seg_eval_attempt(dsBaseClient::ds.glm("linked$dice ~ linked$pediatric",
      family = "gaussian", datasources = conns))
    meta <- seg_eval_models(conns)
    organ_meta <- lapply(summaries[paste0("dice_", names(label_map))], seg_eval_moment_meta)
    observed <- c(seg_eval_mean(groups$pediatric$dice$mean), seg_eval_mean(groups$adult$dice$mean),
      seg_eval_mean(groups$pediatric$dice_adrenal_gland_left$mean),
      seg_eval_mean(groups$adult$dice_adrenal_gland_left$mean))
    comparison <- data.frame(metric = c("Pediatric mean Dice", "AMOS mean Dice",
      "Pediatric left adrenal Dice", "AMOS left adrenal Dice", "Pediatric/adult Mann-Whitney P"),
      published = c("0.73", "0.81", "0.35", "0.68", "<.001"),
      reproduced = c(format(observed), "not reproduced: Gaussian contrast is a different estimand"),
      evidence = evidence_label)
    seg_eval_finish(list(summaries = summaries, groups = groups, gaussian_contrast = model,
      exploratory_site_meta = meta, organ_meta = organ_meta,
      joined_dimensions = dsBaseClient::ds.dim("linked", "both", datasources = conns),
      aggregation = "Per-patient mean over available reference organs; verify historical aggregation before claiming exact replication.",
      inference = "One pediatric institution: population, institution, acquisition and annotation are confounded."), comparison)
  })
}
