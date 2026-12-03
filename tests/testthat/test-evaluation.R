.evaluation_client_result <- function(estimate, se, metric = "cox_group",
                                      estimand_id = "fixed_protocol") {
  list(status = "ok", metric = metric, definition = paste0("test_", metric),
    estimand_id = estimand_id, estimate = estimate, se = se,
    scale = if (metric %in% c("auc", "c")) "probability" else "log_hr")
}

test_that("evaluation helpers send only public frozen identifiers and metrics", {
  seen <- list()
  testthat::local_mocked_bindings(.ds_safe_aggregate = function(conns, expr) {
    seen[[length(seen) + 1L]] <<- expr
    list(site = list(status = "suppressed", metric = expr[[4L]]))
  }, .package = "dsImagingClient")
  conns <- list(site = NULL)
  ds.imaging.auc(conns, "validation")
  ds.imaging.cox(conns, "validation", "score")
  ds.imaging.cox(conns, "validation", "group")
  ds.imaging.concordance(conns, "validation")
  ds.imaging.km(conns, "validation")
  expect_equal(vapply(seen, function(x) x[[4]], character(1)),
    c("auc", "cox_score", "cox_group", "c", "km"))
  expect_identical(seen[[1]], call("imagingEvaluateDS", "img", "validation", "auc"))
  expect_error(ds.imaging.auc(conns, "../private.csv"), "public evaluation")
  expect_error(ds.imaging.evaluate(conns, "validation", "refit"), "Unknown approved")
})

test_that("fixed and random effects HR agree with hand calculations", {
  effect <- c(.2, .8, -.1)
  se <- c(.1, .2, .15)
  inputs <- stats::setNames(lapply(seq_along(effect), function(i)
    .evaluation_client_result(exp(effect[i]), se[i])), c("a", "b", "c"))
  weights <- 1 / se^2
  expected <- sum(weights * effect) / sum(weights)
  fixed <- ds.imaging.meta(inputs, "fixed")
  expect_equal(fixed$effect, expected, tolerance = 1e-14)
  expect_equal(fixed$estimate, exp(expected), tolerance = 1e-14)
  expect_equal(fixed$se, sqrt(1 / sum(weights)), tolerance = 1e-14)
  q <- sum(weights * (effect - expected)^2)
  tau2 <- max(0, (q - 2) / (sum(weights) - sum(weights^2) / sum(weights)))
  random_weights <- 1 / (se^2 + tau2)
  random <- ds.imaging.meta(inputs, "random")
  expect_equal(random$tau2, tau2, tolerance = 1e-14)
  expect_equal(random$effect, sum(random_weights * effect) / sum(random_weights),
    tolerance = 1e-14)
  expect_equal(random$weights, stats::setNames(random_weights / sum(random_weights),
    names(inputs)))
  expect_identical(random$target, "meta_analysis_of_site_specific_estimands")
})

test_that("AUC and C meta-analysis use logit and delta-method uncertainty", {
  for (metric in c("auc", "c")) {
    inputs <- list(a = .evaluation_client_result(.6, .05, metric),
      b = .evaluation_client_result(.7, .07, metric))
    transformed <- stats::qlogis(c(.6, .7))
    variance <- (c(.05, .07) / (c(.6, .7) * (1 - c(.6, .7))))^2
    expected <- sum(transformed / variance) / sum(1 / variance)
    result <- ds.imaging.meta(inputs)
    expect_identical(result$analysis_scale, "logit")
    expect_equal(result$estimate, stats::plogis(expected))
    expect_equal(result$se, sqrt(1 / sum(1 / variance)))
  }
})

test_that("meta-analysis never silently drops suppressed or inconsistent sites", {
  inputs <- list(a = .evaluation_client_result(1.5, .2),
    b = .evaluation_client_result(1.2, .3))
  bad <- inputs
  bad$b <- list(status = "suppressed", metric = "cox_group")
  expect_error(ds.imaging.meta(bad), "Every supplied site")
  bad <- inputs
  bad$b$estimand_id <- "other_protocol"
  expect_error(ds.imaging.meta(bad), "same frozen estimand")
  bad <- inputs
  bad$b$se <- 0
  expect_error(ds.imaging.meta(bad), "positive standard errors")
  expect_error(ds.imaging.meta(inputs[1]), "at least two")
  probability <- list(a = .evaluation_client_result(1, .01, "auc"),
    b = .evaluation_client_result(.7, .02, "auc"))
  expect_error(ds.imaging.meta(probability), "strictly between")
})
