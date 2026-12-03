# Analyst entry point; two resources hold the correctly paired reconstructions.
# Neither scan selection nor mask selection is inferred from filenames here.
source(system.file("examples", "segmentation-eval-common.R", package = "dsImagingClient"))
rider_test_retest <- function(logins = NULL, datasources = NULL,
    test_resource = "images", retest_resource = "retest_images", mask_asset = "masks",
    profile = list(name = "rider_native_ct_v1"),
    features = c("original_firstorder_Mean", "original_firstorder_Variance",
      "original_firstorder_Energy", "original_firstorder_Entropy", "original_shape_MeshVolume"),
    timeout = 900, evidence_label = "observed paired cohort") {
  seg_eval_session(logins, datasources, function(conns) {
    for (occasion in c("test", "retest")) {
      resource <- if (occasion == "test") test_resource else retest_resource
      handle <- paste0(occasion, "_img")
      dsImagingClient::ds.imaging.open(resource = resource, newobj = handle, datasources = conns)
      run <- dsImagingClient::ds.imaging.radiomics.extract(mask_asset = mask_asset,
        profile = profile, handle = handle, newobj = paste0(occasion, "_features_run"), datasources = conns)
      run$wait(timeout = timeout)
      run$assign(paste0(occasion, "_features"), columns = features, scans = "error")
    }
    dsBaseClient::ds.merge("test_features", "retest_features", by.x.names = "patient_id",
      by.y.names = "patient_id", suffixes = c(".test", ".retest"), newobj = "paired", datasources = conns)
    dsBaseClient::ds.merge("paired", "clinical", by.x.names = "patient_id",
      by.y.names = "patient_id", all.x = TRUE, newobj = "linked", datasources = conns)
    agreement <- lapply(features, function(feature) seg_eval_attempt({
      # Both moments use exactly the same complete pairs for this feature.
      dsBaseClient::ds.make(paste0("linked$", feature, ".test"), "test_value", datasources = conns)
      dsBaseClient::ds.make(paste0("linked$", feature, ".retest"), "retest_value", datasources = conns)
      dsBaseClient::ds.dataFrame(c("test_value", "retest_value"), completeCases = TRUE,
        newobj = "complete_pairs", datasources = conns)
      mx <- dsBaseClient::ds.mean("complete_pairs$test_value", "both", datasources = conns)
      my <- dsBaseClient::ds.mean("complete_pairs$retest_value", "both", datasources = conns)
      cv <- dsBaseClient::ds.cov("complete_pairs$test_value", "complete_pairs$retest_value",
        type = "combine", datasources = conns)
      m <- cv[["Variance-Covariance Matrix"]]
      n <- cv[["Number of complete cases used"]][1, 2]
      x <- seg_eval_mean(mx); y <- seg_eval_mean(my)
      if (any(!is.finite(c(m, n, x, y))) || n < 2) stop("Paired moments unavailable or insufficient.")
      vx <- m[1, 1]; vy <- m[2, 2]; covariance <- m[1, 2]
      population_scale <- (n - 1) / n
      ccc <- 2 * population_scale * covariance /
        (population_scale * (vx + vy) + (x - y)^2)
      ms_subject <- (vx + vy + 2 * covariance) / 2
      ms_error <- (vx + vy - 2 * covariance) / 2
      ms_occasion <- n * (x - y)^2 / 2
      icc <- (ms_subject - ms_error) /
        (ms_subject + ms_error + 2 * (ms_occasion - ms_error) / n)
      if (!all(is.finite(c(ccc, icc)))) stop("Degenerate paired moments: agreement is not estimable.")
      list(n = n, ccc = ccc, icc_a1 = icc, test_mean = mx, retest_mean = my, covariance = cv)
    }))
    names(agreement) <- features
    comparison <- data.frame(feature = features,
      published = "No matched PyRadiomics benchmark; current-feature repeatability control",
      reproduced_ICC_A1 = vapply(agreement, function(x) if (is.null(x$icc_a1)) NA_real_ else x$icc_a1, numeric(1)),
      reproduced_CCC = vapply(agreement, function(x) if (is.null(x$ccc)) NA_real_ else x$ccc, numeric(1)),
      evidence = evidence_label)
    seg_eval_finish(list(agreement = agreement,
      paired_dimensions = dsBaseClient::ds.dim("linked", "both", datasources = conns),
      formulations = c(ICC = "Two-way absolute agreement, single measurement ICC(A,1), k=2, ANOVA moment estimator.",
        CCC = "Lin concordance with population moments (variance/covariance divisor n).")), comparison)
  })
}
