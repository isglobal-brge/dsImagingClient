#' Request a frozen per-site imaging evaluation
#'
#' Only a site administrator can register the roster, outcomes, frozen score,
#' risk cutpoint, and KM time grid. This client selects a registered protocol and
#' metric and receives gated aggregates. Suppressed sites remain explicit.
#'
#' @param conns DataSHIELD connections.
#' @param evaluation_id Public administrator-approved evaluation identifier.
#' @param metric \code{"auc"}, \code{"cox_score"}, \code{"cox_group"},
#'   \code{"c"}, or \code{"km"}.
#' @param handle Initialized imaging handle.
#' @return Named list of site aggregates, never patient-level data.
#' @export
ds.imaging.evaluate <- function(conns, evaluation_id, metric = "auc", handle = "img") {
  .imaging_validate_symbol(handle)
  if (!is.character(evaluation_id) || length(evaluation_id) != 1L ||
      is.na(evaluation_id) ||
      !grepl("^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$", evaluation_id) ||
      grepl("..", evaluation_id, fixed = TRUE))
    stop("A public evaluation identifier is required.", call. = FALSE)
  if (!is.character(metric) || length(metric) != 1L || is.na(metric) ||
      !metric %in% c("auc", "cox_score", "cox_group", "c", "km"))
    stop("Unknown approved evaluation metric.", call. = FALSE)
  .ds_safe_aggregate(conns, call("imagingEvaluateDS", handle, evaluation_id, metric))
}

#' @rdname ds.imaging.evaluate
#' @export
ds.imaging.auc <- function(conns, evaluation_id, handle = "img") {
  ds.imaging.evaluate(conns, evaluation_id, "auc", handle)
}

#' @rdname ds.imaging.evaluate
#' @param type Cox HR per one unit of frozen risk (\code{"score"}) or high versus
#'   low risk at the administrator-frozen threshold (\code{"group"}).
#' @export
ds.imaging.cox <- function(conns, evaluation_id, type = c("group", "score"),
                           handle = "img") {
  type <- match.arg(type)
  ds.imaging.evaluate(conns, evaluation_id, paste0("cox_", type), handle)
}

#' @rdname ds.imaging.evaluate
#' @export
ds.imaging.concordance <- function(conns, evaluation_id, handle = "img") {
  ds.imaging.evaluate(conns, evaluation_id, "c", handle)
}

#' @rdname ds.imaging.evaluate
#' @export
ds.imaging.km <- function(conns, evaluation_id, handle = "img") {
  ds.imaging.evaluate(conns, evaluation_id, "km", handle)
}

#' Meta-analyse approved site-specific imaging estimates
#'
#' Inverse-variance fixed effects or DerSimonian--Laird random effects. Cox
#' estimates are combined on the log-HR scale. AUC and Harrell C use a logit
#' transform with delta-method SE. Results describe a synthesis of site-specific
#' estimands, not pooled patient-level AUC, C, Cox regression or survival curves.
#'
#' All sites must return a finite, nondegenerate approved estimate for the same
#' protocol and estimand. Suppressed sites are never silently dropped. Identifiers
#' for site rosters remain private; the caller must supply independent sites.
#'
#' @param results Named list returned by an imaging evaluation helper.
#' @param method \code{"fixed"} or \code{"random"}; random effects uses the
#'   DerSimonian--Laird moment estimate of between-site variance.
#' @return Aggregate estimate, Wald interval, analysis-scale SE, heterogeneity,
#'   and normalized site weights. KM summaries cannot be meta-analysed here.
#' @export
ds.imaging.meta <- function(results, method = c("fixed", "random")) {
  method <- match.arg(method)
  if (!is.list(results) || length(results) < 2L || is.null(names(results)) ||
      anyNA(names(results)) || any(!nzchar(names(results))) || anyDuplicated(names(results)))
    stop("Supply estimates from at least two independently named sites.", call. = FALSE)
  scalar_string <- function(x) is.character(x) && length(x) == 1L && !is.na(x)
  valid <- vapply(results, function(x) is.list(x) && identical(x$status, "ok") &&
    all(vapply(x[c("metric", "definition", "estimand_id", "scale")],
      scalar_string, logical(1))) &&
    all(c("metric", "definition", "estimand_id", "scale", "estimate", "se") %in% names(x)),
    logical(1))
  if (!all(valid))
    stop("Every supplied site must have an approved, unsuppressed estimate.", call. = FALSE)
  first <- results[[1L]]
  if (!first$metric %in% c("auc", "cox_score", "cox_group", "c"))
    stop("This metric has no supported meta-analysis.", call. = FALSE)
  for (key in c("metric", "definition", "estimand_id", "scale")) {
    if (!all(vapply(results, function(x) identical(x[[key]], first[[key]]), logical(1))))
      stop("Site estimates must use the same frozen estimand and protocol.", call. = FALSE)
  }
  positive_scalar <- function(x) is.numeric(x) && length(x) == 1L &&
    !is.na(x) && is.finite(x) && x > 0
  if (!all(vapply(results, function(x) positive_scalar(x$estimate) &&
      positive_scalar(x$se), logical(1))))
    stop("Meta-analysis requires finite estimates with positive standard errors.", call. = FALSE)
  estimate <- vapply(results, `[[`, numeric(1), "estimate")
  se <- vapply(results, `[[`, numeric(1), "se")
  if (first$metric %in% c("auc", "c")) {
    if (any(estimate >= 1) || !identical(first$scale, "probability"))
      stop("Logit meta-analysis requires probabilities strictly between zero and one.", call. = FALSE)
    effect <- stats::qlogis(estimate)
    error <- se / (estimate * (1 - estimate))
    backtransform <- stats::plogis
    analysis_scale <- "logit"
  } else {
    if (!identical(first$scale, "log_hr")) stop("Cox SE must be on the log-HR scale.", call. = FALSE)
    effect <- log(estimate)
    error <- se
    backtransform <- exp
    analysis_scale <- "log_hr"
  }
  variance <- error^2
  if (any(!is.finite(variance)) || any(variance <= 0))
    stop("Meta-analysis variances are unavailable.", call. = FALSE)
  fixed_weights <- 1 / variance
  fixed_mean <- sum(fixed_weights * effect) / sum(fixed_weights)
  q <- sum(fixed_weights * (effect - fixed_mean)^2)
  df <- length(effect) - 1L
  denominator <- sum(fixed_weights) - sum(fixed_weights^2) / sum(fixed_weights)
  tau2 <- if (method == "random") max(0, (q - df) / denominator) else 0
  weights <- 1 / (variance + tau2)
  mean <- sum(weights * effect) / sum(weights)
  mean_se <- sqrt(1 / sum(weights))
  limits <- backtransform(mean + c(-1, 1) * stats::qnorm(0.975) * mean_se)
  if (any(!is.finite(c(mean, mean_se, limits, tau2, q))))
    stop("Meta-analysis is numerically unavailable.", call. = FALSE)
  list(method = method, metric = first$metric, definition = first$definition,
    estimand_id = first$estimand_id, target = "meta_analysis_of_site_specific_estimands",
    sites = length(results), estimate = backtransform(mean), lower = limits[[1L]],
    upper = limits[[2L]], effect = mean, se = mean_se, analysis_scale = analysis_scale,
    confidence = 0.95, tau2 = tau2, q = q, q_df = df,
    i2 = if (q > 0) max(0, (q - df) / q) else 0,
    weights = weights / sum(weights))
}
