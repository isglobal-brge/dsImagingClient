# Analyst-only helpers. Source from the installed examples directory.
# All patient data stay in DSI sessions; only dsBase/dsSurvival releases are used.
# Clinical/label tables must have a unique patient_id. Left joins retain measured
# patients without clinical records; repeated clinical rows must be resolved first.
seg_eval_attempt <- function(expr) tryCatch(force(expr), error = function(e)
  list(status = "unavailable", reason = conditionMessage(e)))

seg_eval_session <- function(logins, datasources, analysis) {
  own <- is.null(datasources) && !is.null(logins)
  conns <- if (own) DSI::datashield.login(logins, assign = TRUE, symbol = "clinical") else
    if (!is.null(datasources)) datasources else DSI::datashield.connections_find()
  if (own) on.exit(DSI::datashield.logout(conns), add = TRUE)
  analysis(conns)
}

seg_eval_mean <- function(summary) {
  value <- summary$Global.Mean
  if (is.null(value)) return(NA_real_)
  as.numeric(value[1, "EstimatedMean"])
}

seg_eval_summaries <- function(table, columns, conns) {
  result <- lapply(columns, function(column) {
    x <- paste0(table, "$", column)
    list(mean = seg_eval_attempt(dsBaseClient::ds.mean(x, type = "both", datasources = conns)),
      variance = seg_eval_attempt(dsBaseClient::ds.var(x, type = "both", datasources = conns)),
      quantiles = seg_eval_attempt(dsBaseClient::ds.quantileMean(x, type = "split", datasources = conns)),
      pooled_quantile_approximation = seg_eval_attempt(dsBaseClient::ds.quantileMean(
        x, type = "combine", datasources = conns)))
  })
  stats::setNames(result, columns)
}

seg_eval_moment_meta <- function(summary) {
  means <- summary$mean$Mean.by.Study
  variances <- summary$variance$Variance.by.Study
  if (is.null(means) || is.null(variances) || !identical(rownames(means), rownames(variances)))
    return(list(status = "unavailable", reason = "Site moments unavailable."))
  fits <- stats::setNames(lapply(seq_len(nrow(means)), function(i) list(coefficients =
    matrix(c(means[i, "EstimatedMean"], sqrt(variances[i, "EstimatedVar"] / means[i, "Nvalid"])),
      nrow = 1))), rownames(means))
  seg_eval_meta(fits)
}

seg_eval_meta <- function(fits, coefficient = 1L) {
  # Never silently remove a suppressed or failed site.
  estimates <- lapply(fits, function(x) {
    b <- x$coefficients
    if (is.null(b) || is.null(dim(b)) || nrow(b) < coefficient) return(c(NA_real_, NA_real_))
    as.numeric(b[coefficient, c(1, 2)])
  })
  b <- vapply(estimates, `[`, numeric(1), 1)
  s <- vapply(estimates, `[`, numeric(1), 2)
  if (length(b) < 2L || any(!is.finite(b)) || any(!is.finite(s) | s <= 0))
    return(list(status = "unavailable", reason = "All requested sites need a finite estimate and positive standard error."))
  fit <- metafor::rma.uni(yi = b, sei = s, method = "FE")
  list(method = "inverse-variance fixed effect; exploratory", estimate = as.numeric(fit$b),
    se = fit$se, lower = fit$ci.lb, upper = fit$ci.ub, sites = names(fits))
}

seg_eval_models <- function(conns, gaussian = "linked$dice ~ 1", glm_formula = NULL,
                            glm_family = "binomial", cox_formula = NULL, auc = NULL) {
  fits <- stats::setNames(lapply(names(conns), function(site) seg_eval_attempt(
    dsBaseClient::ds.glm(gaussian, family = "gaussian", datasources = conns[site]))), names(conns))
  result <- list(site_gaussian = fits, meta = seg_eval_meta(fits))
  if (!is.null(glm_formula)) result$glm <- seg_eval_attempt(dsBaseClient::ds.glm(
    glm_formula, family = glm_family, datasources = conns))
  if (!is.null(cox_formula)) {
    result$cox <- seg_eval_attempt(dsSurvivalClient::ds.coxph.SLMA(
      cox_formula, dataName = "linked", datasources = conns))
    if (is.list(result$cox) && is.null(result$cox$status)) {
      cox_fits <- lapply(result$cox, function(fit) {
        b <- fit$coefficients
        if (!is.null(dim(b))) list(coefficients = b[, c(1, 3), drop = FALSE]) else list()
      })
      result$cox_meta <- seg_eval_meta(cox_fits)
    }
  }
  if (!is.null(auc)) result$auc <- if ("ds.auc" %in% getNamespaceExports("dsBaseClient"))
    seg_eval_attempt(dsBaseClient::ds.auc(pred = auc$pred, y = auc$y, datasources = conns)) else
    list(status = "unavailable", reason = "Installed dsBaseClient has no ds.auc.")
  result
}

seg_eval_finish <- function(result, comparison) {
  result$published_vs_reproduced <- comparison
  print(comparison, row.names = FALSE)
  invisible(result)
}
