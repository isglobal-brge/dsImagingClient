# Analyst entry point: source this installed example and call lungmask_lctsc().
# logins: ordinary DSI login rows with an authorized clinical/label table.
# Or use existing datasources after login. Resource names are logical names.
source(system.file("examples", "segmentation-eval-common.R", package = "dsImagingClient"))
lungmask_lctsc <- function(logins = NULL, datasources = NULL, resource = "images",
    reference_asset = "masks", predicted_asset = NULL,
    segmenter = dsImagingClient::ds.imaging.segmenter.lungmask(model = "R231"),
    label_map = list(right_lung = list(prediction = 1L, reference = 1L),
                     left_lung = list(prediction = 2L, reference = 2L)),
    timeout = 900, glm_formula = NULL, glm_family = "binomial",
    cox_formula = NULL, auc = NULL, evidence_label = "observed cohort") {
  seg_eval_session(logins, datasources, function(conns) {
    study <- dsImagingClient::ds.imaging.open(resource = resource, newobj = "img", datasources = conns)
    if (is.null(predicted_asset)) {
      plan <- study$segmentation(segmenter = segmenter,
        alias = "r231_prediction")
      plan$check()
      run <- plan$submit(newobj = "segmentation")
      run$wait(timeout = timeout)
      run$assign("predicted_masks")
      predicted_asset <- "r231_prediction"
    }
    metrics <- dsImagingClient::ds.imaging.segmentation.metrics(predicted_asset, reference_asset,
      label_map = label_map, hd95 = "max_directed", aggregate = "complete", datasources = conns)
    metrics$wait(timeout = timeout)
    metrics$assign("measurements", scans = "error")
    dsBaseClient::ds.merge("measurements", "clinical", by.x.names = "patient_id",
      by.y.names = "patient_id", all.x = TRUE, newobj = "linked", datasources = conns)
    columns <- c("dice", "hd95_mm", paste0("dice_", names(label_map)))
    summaries <- seg_eval_summaries("linked", columns, conns)
    models <- seg_eval_models(conns, glm_formula = glm_formula, glm_family = glm_family,
      cox_formula = cox_formula, auc = auc)
    comparison <- data.frame(metric = "LCTSC patient mean of left/right 3D Dice",
      published = 0.94, reproduced = seg_eval_mean(summaries$dice$mean),
      evidence = evidence_label, target = "24 official test cases; 8 per acquisition site")
    seg_eval_finish(list(summaries = summaries, models = models,
      joined_dimensions = dsBaseClient::ds.dim("linked", type = "both", datasources = conns),
      hd95_note = "New analysis: maximum directed HD95, face-connected voxel boundaries, millimetres.",
      protocol = "A pinned modern R231 run; historical 2020 software parity remains unestablished."), comparison)
  })
}
