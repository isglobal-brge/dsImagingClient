# Analyst script: supply a normal DSI login data frame. For DSOpal, use its
# driver and the registered resource/clinical table names at your sites.
# The DSLite acceptance passes profile = "pai_ct_synthetic_v1" explicitly:
# that small fixed network is a software fixture, not clinical evidence.
plug_and_play <- function(logins, profile = "pai_ct_research_sitk_v1",
                          image_resource = "images", foundation_resource = image_resource) {
  conns <- DSI::datashield.login(logins, assign = TRUE, symbol = "clinical")
  on.exit(DSI::datashield.logout(conns), add = TRUE)
  previous <- options(datashield.env = environment())
  on.exit(options(previous), add = TRUE)
  DSI::datashield.connections_default("conns", env = environment())
  study <- dsImagingClient::ds.imaging.open(resource = image_resource, newobj = "img")
  segmentation_plan <- study$segmentation(
    segmenter = dsImagingClient::ds.imaging.segmenter.ct_lung_threshold(min_voxels = 1L),
    alias = "predicted")
  segmentation_plan$check()
  segmentation <- segmentation_plan$submit(newobj = "segmentation")
  segmentation$wait(timeout = 480)
  segmentation$assign("predicted_masks")
  agreement <- dsImagingClient::ds.imaging.segmentation.metrics("predicted", "masks")
  agreement$wait(timeout = 480)
  agreement$assign("metrics")
  radiomics_plan <- study$radiomics(masks = "predicted",
    profile = dsImagingClient::ds.imaging.radiomics.profile.demo_ct_firstorder())
  radiomics_plan$check()
  radiomics <- radiomics_plan$submit(newobj = "radiomics_run")
  radiomics$wait(timeout = 480)
  radiomics$assign("features")
  voxel_plan <- study$radiomics(masks = "masks",
    profile = dsImagingClient::ds.imaging.radiomics.profile.voxel_firstorder(
      parameters = list(featureClass = list(firstorder = "Mean"))))
  voxel_plan$check()
  voxel <- voxel_plan$submit(newobj = "voxel_run")
  voxel$wait(timeout = 480)
  voxel$assign("roi")
  foundation_study <- dsImagingClient::ds.imaging.open(resource = foundation_resource, newobj = "fm")
  foundation_plan <- foundation_study$foundation_model(profile = profile)
  foundation_plan$check()
  foundation <- foundation_plan$submit(newobj = "foundation_run")
  foundation$wait(timeout = 480)
  foundation$assign("embeddings")
  foundation$assign("risk", columns = "risk_score")
  schema <- dsBaseClient::ds.colnames("embeddings", datasources = conns)
  for (site in names(conns)) dsBaseClient::ds.dataFrameSubset("embeddings",
    V1.name = "embeddings$patient_id", V2.name = "embeddings$patient_id", Boolean.operator = "==",
    keep.cols = match(c("patient_id", "risk_score", "feature_0001"), schema[[site]]),
    newobj = "selected", datasources = conns[site])
  dsBaseClient::ds.merge("risk", "clinical", by.x.names = "patient_id", by.y.names = "patient_id",
    newobj = "linked", datasources = conns)
  auc <- dsBaseClient::ds.auc(pred = "linked$risk_score", y = "linked$endpoint", datasources = conns)
  pooled_logistic <- dsBaseClient::ds.glm("linked$endpoint ~ linked$risk_score", family = "binomial",
    datasources = conns)
  site_logistic <- lapply(names(conns), function(site) dsBaseClient::ds.glm(
    "linked$endpoint ~ linked$risk_score", family = "binomial", datasources = conns[site]))
  names(site_logistic) <- names(conns)
  cox <- dsSurvivalClient::ds.coxph.SLMA(
    "survival::Surv(time, event) ~ risk_score", dataName = "linked", datasources = conns)
  beta <- vapply(cox, function(fit) fit$coefficients[1, 1], numeric(1))
  se <- vapply(cox, function(fit) fit$coefficients[1, 3], numeric(1))
  meta <- metafor::rma.uni(yi = beta, sei = se, method = "FE")
  means <- dsBaseClient::ds.mean("metrics$dice", type = "both", datasources = conns)
  quantiles <- dsBaseClient::ds.quantileMean("metrics$dice", type = "split", datasources = conns)
  pooled_quantiles <- dsBaseClient::ds.quantileMean("metrics$dice", type = "combine", datasources = conns)
  stopifnot(identical(means, dsImagingClient::ds.imaging.mean("metrics$dice", type = "both")),
    identical(quantiles, dsImagingClient::ds.imaging.quantileMean("metrics$dice", type = "split")),
    identical(pooled_quantiles, dsImagingClient::ds.imaging.quantileMean("metrics$dice", type = "combine")))
  dimensions <- lapply(c("features", "metrics", "roi", "embeddings", "risk", "selected", "linked"),
    function(x) dsBaseClient::ds.dim(x, type = "both", datasources = conns))
  names(dimensions) <- c("features", "metrics", "roi", "embeddings", "risk", "selected", "linked")
  result <- list(metadata = study$metadata(type = "both"), dimensions = dimensions,
    auc = auc, # Named site results, each with AUC and se; no pooled estimate.
    pooled_logistic = pooled_logistic$coefficients,
    site_logistic = lapply(site_logistic, `[[`, "coefficients"),
    site_cox = lapply(cox, `[[`, "coefficients"),
    meta_cox = c(log_hr = as.numeric(meta$b), se = meta$se, lower = meta$ci.lb, upper = meta$ci.ub),
    dice_mean = means, dice_quantiles = quantiles, dice_pooled_quantiles = pooled_quantiles,
    roi_mean = dsImagingClient::ds.imaging.mean("roi$original_firstorder_Mean_mean", "both"),
    image_intensity = dsImagingClient::ds.imaging.mean("metrics$image_mean", "both"),
    voxel_size = dsImagingClient::ds.imaging.quantileMean("metrics$voxel_size_mm3", "both"),
    slice_count = dsImagingClient::ds.imaging.quantileMean("metrics$slice_count", "both"))
  print(result)
  invisible(result)
}
