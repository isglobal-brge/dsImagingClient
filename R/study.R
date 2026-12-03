# A study keeps authenticated connections in its live method closures. Only
# run$reference() is a serializable public recovery document.

#' Open an authorized imaging study
#'
#' Creates a server-side imaging handle and a small analyst facade. Resource
#' opening, metadata and asset discovery do not require a compute capability.
#' `study$radiomics()`, `study$foundation_model()` and `study$segmentation()`
#' make plans; `plan$check()` compares readiness and the
#' effective scientific fingerprint at every site. `plan$submit()` repeats that
#' check before assigning a workflow. `run$wait()` includes server publication;
#' `run$assign("features")` keeps all feature rows on the servers. Segmentation
#' assigns an opaque mask reference for server-side consumers.
#'
#' Save only `run$reference()`, not the live study/plan/run with its authenticated
#' connections. After a fresh login, open the authorized Resource again and call
#' `study$recover(reference)`. Public tracking IDs alone grant no data access.
#'
#' @param conns Named DSI connections, or one DSI connection.
#' @param resource Platform Resource name; never a source file or storage URL.
#' @param symbol Optional visible server symbol for the new imaging handle.
#' @return A `dsimaging_study` with `metadata()`, `assets()`, `reference()`,
#'   `radiomics()`, `foundation_model()`, `segmentation()`, `recover()` and `close()` methods. See the package README for a complete
#'   session and the method arguments.
#' @export
#' @param datasources DSI connections; NULL discovers the default connections.
#' @param newobj Optional assignment destination; overrides the legacy symbol argument.
ds.imaging.open <- function(conns = NULL, resource, symbol = NULL, datasources = NULL, newobj = NULL) {
  if (!is.null(newobj)) symbol <- newobj
  conns <- .imaging_connections(conns, datasources)
  conns <- .imaging_study_connections(conns)
  symbol <- symbol %||% .generate_symbol("dsIstudy")
  ds.imaging.init(conns, resource = resource, symbol = symbol)
  .imaging_new_study(conns, symbol)
}

.imaging_study_connections <- function(conns) {
  if (inherits(conns, "DSConnection")) {
    conns <- stats::setNames(list(conns), conns@name)
  }
  sites <- names(conns)
  if (!is.list(conns) || !length(conns) || length(sites) != length(conns) ||
      anyNA(sites) || anyDuplicated(sites) ||
      any(!grepl("^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}$", sites))) {
    stop("Use connections with unique, non-empty site names (letters, digits, ",
      "dots, hyphens or underscores).", call. = FALSE)
  }
  conns
}

.imaging_new_study <- function(conns, handle) {
  closed <- FALSE
  active <- function() {
    if (closed) stop("This study is closed. Open the Resource again.", call. = FALSE)
  }
  out <- list(
    sites = names(conns),
    metadata = function(type = c("combine", "split", "both")) {
      active()
      ds.imaging.metadata(conns, handle = handle, type = match.arg(type))
    },
    assets = function(type = c("combine", "split", "both")) {
      active()
      ds.imaging.assets(conns, handle = handle, type = match.arg(type))
    },
    reference = function(symbol, asset = "images") {
      active()
      ds.imaging.reference(conns, symbol = symbol, asset = asset, handle = handle)
    },
    radiomics = function(masks = NULL, profile = "aerts_signature:v2",
                         settings = list(), segmenter = NULL, batch_size = 10L) {
      active()
      .imaging_new_plan(conns, handle, masks, profile, settings, segmenter,
                        batch_size)
    },
    foundation_model = function(profile = "pai_ct_research_sitk_v1",
                                image_asset = "images", alias = NULL) {
      active()
      .imaging_foundation_profile(profile)
      .imaging_plan_assets(image_asset, alias)
      .imaging_plan(conns, handle,
        list(handle = handle, profile = profile, image_asset = image_asset,
             alias = alias), "foundation_model", profile,
        "imagingProcessFoundationModelDS")
    },
    segmentation = function(segmenter, image_asset = "images", alias = NULL) {
      active()
      .imaging_plan_assets(image_asset, alias)
      .imaging_plan_segmenter(segmenter)
      .imaging_plan(conns, handle,
        list(handle = handle, segmenter = segmenter, image_asset = image_asset,
             alias = alias), "segmentation", segmenter$provider,
        "imagingProcessSegmentationCollectionDS")
    },
    recover = function(reference) {
      active()
      reference <- .imaging_validate_run_reference(reference, names(conns))
      submission <- ds.imaging.workflow.recover(
        conns, reference$tracking_ids, handle = handle)
      .imaging_new_run(conns, handle, submission,
        profile = reference$profile,
        fingerprints = reference[c("effective_settings_fingerprints",
                                    "runtime_fingerprints")], recovering = TRUE,
        operation = reference$operation)
    },
    close = function() {
      if (!closed) ds.imaging.destroy(conns, symbol = handle)
      closed <<- TRUE
      invisible(TRUE)
    })
  structure(out, class = "dsimaging_study")
}

.imaging_plan_profile <- function(profile, settings) {
  allowed <- c("bin_width", "force2D", "normalize", "resampled_spacing",
    "feature_classes", "image_types", "selected_features", "bin_count",
    "voxel_based", "kernel_radius", "masked_kernel", "init_value", "voxel_batch", "parameters")
  if (is.character(profile) && length(profile) == 1L && !is.na(profile)) {
    profile <- list(name = sub(":v", "_v", profile, fixed = TRUE))
  }
  valid_list <- function(x, fields) {
    is.list(x) && !is.object(x) && (length(x) == 0L ||
      (!is.null(names(x)) && !anyNA(names(x)) && !anyDuplicated(names(x)) &&
       all(nzchar(names(x))) && all(names(x) %in% fields)))
  }
  if (!valid_list(profile, c("name", allowed)) ||
      !valid_list(settings, allowed) || !.imaging_public_token(profile$name)) {
    stop("Use a named radiomics profile and supported radiomics settings.",
         call. = FALSE)
  }
  for (field in names(settings)) profile[field] <- list(settings[[field]])
  for (field in setdiff(names(profile), "name")) {
    value <- profile[[field]]
    if (is.null(value)) next
    if (field == "parameters") {
      valid <- valid_list(value, c("setting", "voxelSetting", "imageType", "featureClass"))
    } else if (field == "init_value") {
      valid <- identical(value, "nan") || (is.numeric(value) && length(value) == 1L && is.finite(value))
    } else if (field %in% c("force2D", "normalize", "voxel_based", "masked_kernel")) {
      valid <- is.logical(value) && length(value) == 1L && !is.na(value)
    } else if (field %in% c("bin_width", "bin_count", "kernel_radius", "voxel_batch", "resampled_spacing")) {
      valid <- is.numeric(value) && length(value) %in%
        (if (field == "resampled_spacing") 3L else 1L) &&
        all(is.finite(value)) && all(value > 0)
    } else {
      valid <- is.character(value) && length(value) > 0L && length(value) <= 512L &&
        all(vapply(value, .imaging_public_token, logical(1)))
    }
    if (!isTRUE(valid) || is.object(value) || !is.null(dim(value))) {
      stop("Invalid radiomics setting: ", field, ".", call. = FALSE)
    }
  }
  profile
}

.imaging_public_token <- function(value) {
  is.character(value) && !is.object(value) && length(value) == 1L &&
    !is.na(value) && grepl("^[A-Za-z0-9][A-Za-z0-9_.:-]{0,127}$", value) &&
    !grepl("..", value, fixed = TRUE)
}

.imaging_new_plan <- function(conns, handle, masks, profile, settings,
                              segmenter, batch_size) {
  profile <- .imaging_plan_profile(profile, settings)
  if (is.null(masks) == is.null(segmenter)) {
    stop("Supply exactly one of masks (an asset alias) or segmenter.", call. = FALSE)
  }
  if (!is.null(masks)) {
    if (!.imaging_public_token(masks)) {
      stop("masks must name a server asset or alias, never a path.", call. = FALSE)
    }
    segmenter <- ds.imaging.segmenter.existing_mask(masks)
  }
  .imaging_plan_segmenter(segmenter)
  if (!is.numeric(batch_size) || length(batch_size) != 1L ||
      is.na(batch_size) || !is.finite(batch_size) || batch_size < 1L ||
      batch_size > 100L || batch_size != floor(batch_size)) {
    stop("batch_size must be an integer from 1 through 100.", call. = FALSE)
  }
  request <- list(handle = handle, segmenter = segmenter, profile = profile,
                  batch_size = as.integer(batch_size))
  .imaging_plan(conns, handle, request, "radiomics", profile$name,
                "imagingProcessRadiomicsCollectionDS")
}

.imaging_plan_segmenter <- function(segmenter) {
  if (!is.list(segmenter) || is.object(segmenter) ||
      !.imaging_public_token(segmenter$provider)) {
    stop("Use a ds.imaging.segmenter constructor.", call. = FALSE)
  }
}

.imaging_plan_assets <- function(image_asset, alias) {
  if (!.imaging_public_token(image_asset) ||
      (!is.null(alias) && !.imaging_public_token(alias))) {
    stop("image_asset and alias must name server assets, never paths.", call. = FALSE)
  }
}

.imaging_plan <- function(conns, handle, request, operation, profile, method) {
  check <- function() {
    query <- c(request[intersect(names(request),
      c("handle", "segmenter", "profile", "image_asset"))],
      list(operation = operation))
    values <- .ds_safe_aggregate(conns,
      expr = call("imagingPlanCheckDS", .ds_encode(query)))
    values <- .imaging_exact_workflow_results(values, conns, "Plan check")
    rows <- lapply(names(values), function(site) {
      .imaging_project_plan_check(values[[site]], site)
    })
    sites <- do.call(rbind, rows)
    rownames(sites) <- NULL
    fingerprints <- sites$effective_settings_fingerprint
    scientific_agreement <- !anyNA(fingerprints) &&
      length(unique(fingerprints)) == 1L
    runtimes <- sites$runtime_fingerprint
    runtime_agreement <- !anyNA(runtimes) && length(unique(runtimes)) == 1L
    structure(list(ready = all(sites$ready) && scientific_agreement,
      scientific_agreement = scientific_agreement,
      runtime_agreement = runtime_agreement, sites = sites),
      class = "dsimaging_plan_check")
  }
  submit <- function(symbol = NULL, newobj = NULL) {
    if (!is.null(newobj)) symbol <- newobj
    checked <- check()
    if (!isTRUE(checked$ready)) {
      unavailable <- checked$sites$site[!checked$sites$ready]
      if (length(unavailable)) {
        stop("Plan is not ready on: ", paste(unavailable, collapse = ", "),
          ". Inspect plan$check() before submitting.", call. = FALSE)
      }
      stop("Effective scientific settings disagree across sites. ",
        "Inspect plan$check() before submitting.", call. = FALSE)
    }
    request$expected_effective_settings_fingerprint <-
      checked$sites$effective_settings_fingerprint[[1L]]
    submission <- .assign_domain_workflow(conns, method, request, symbol = symbol)
    fingerprints <- list(
      effective_settings_fingerprints = stats::setNames(
        checked$sites$effective_settings_fingerprint, checked$sites$site),
      runtime_fingerprints = stats::setNames(
        checked$sites$runtime_fingerprint, checked$sites$site))
    .imaging_new_run(conns, handle, submission, profile, fingerprints,
                     operation = operation)
  }
  structure(list(sites = names(conns), operation = operation,
    profile = profile, check = check, submit = submit),
    class = "dsimaging_plan")
}

.imaging_project_plan_check <- function(value, site) {
  fail <- function() stop("Plan check returned an invalid public response.",
                          call. = FALSE)
  flags <- c("configured", "installed", "validated", "enabled", "model_ready",
             "ready")
  if (!is.list(value) || is.object(value) || is.null(names(value)) ||
      anyNA(names(value)) || anyDuplicated(names(value)) ||
      !all(c("capability", "profile", "reason_code", flags) %in% names(value))) fail()
  for (field in c("capability", "profile", "reason_code")) {
    if (!.imaging_public_token(value[[field]])) fail()
  }
  for (field in flags) {
    if (!is.logical(value[[field]]) || is.object(value[[field]]) ||
        length(value[[field]]) != 1L || is.na(value[[field]])) fail()
  }
  if (isTRUE(value$ready) && !all(unlist(value[setdiff(flags, "ready")]))) fail()
  hashes <- lapply(c("effective_settings_fingerprint", "runtime_fingerprint"),
    function(field) {
      hash <- value[[field]]
      if (is.null(hash) || identical(hash, NA_character_)) return(NA_character_)
      if (!is.character(hash) || is.object(hash) || length(hash) != 1L ||
          is.na(hash) || !grepl("^[0-9a-f]{64}$", hash)) fail()
      hash
    })
  if (isTRUE(value$ready) && anyNA(unlist(hashes))) fail()
  data.frame(site = site, capability = value$capability,
    configured = value$configured, installed = value$installed,
    validated = value$validated, enabled = value$enabled,
    model_ready = value$model_ready, ready = value$ready,
    reason_code = value$reason_code, profile = value$profile,
    effective_settings_fingerprint = hashes[[1L]],
    runtime_fingerprint = hashes[[2L]], stringsAsFactors = FALSE)
}

.imaging_status_by_site <- function(conns, workflow) {
  values <- .ds_safe_aggregate(conns,
    expr = call("imagingWorkflowStatusDS", .imaging_workflow_symbol(workflow)))
  values <- .imaging_exact_workflow_results(values, conns, "Workflow status")
  lapply(values, .imaging_project_workflow_status)
}

# A single polling/finalization contract is used by new and compatibility APIs.
.imaging_wait_status <- function(status, timeout, poll_interval = 1,
                                 on_timeout = NULL) {
  if (!is.numeric(timeout) || length(timeout) != 1L || !is.finite(timeout) ||
      timeout < 0 || !is.numeric(poll_interval) || length(poll_interval) != 1L ||
      !is.finite(poll_interval) || poll_interval <= 0) {
    stop("timeout must be non-negative and poll_interval must be positive.",
      call. = FALSE)
  }
  started <- proc.time()[["elapsed"]]
  repeat {
    values <- status()
    states <- vapply(values, `[[`, character(1), "state")
    failed <- states %in% c("FAILED", "CANCELLED")
    if (any(failed)) {
      stop("Imaging workflow failed or was cancelled on: ",
        paste(names(values)[failed], collapse = ", "), ".", call. = FALSE)
    }
    if (all(vapply(values, function(x) isTRUE(x$is_done) &&
        identical(x$state, "PUBLISHED"), logical(1)))) {
      return(values)
    }
    remaining <- timeout - (proc.time()[["elapsed"]] - started)
    if (remaining <= 0) {
      if (is.function(on_timeout)) return(on_timeout(values))
      stop("Imaging wait timed out; the servers continue processing. ",
        "Use run$status(), run$wait(), or save run$reference().", call. = FALSE)
    }
    Sys.sleep(min(poll_interval, remaining))
  }
}

.imaging_new_run <- function(conns, handle, submission, profile, fingerprints,
                             recovering = FALSE, operation = "radiomics") {
  last_status <- NULL
  ids <- submission$tracking_id
  sealed_runtime <- if (recovering) fingerprints$runtime_fingerprints else
    stats::setNames(rep(NA_character_, length(conns)), names(conns))
  status <- function() {
    values <- .imaging_status_by_site(conns, submission)
    for (site in names(values)) {
      scientific <- values[[site]]$effective_settings_fingerprint
      runtime <- values[[site]]$runtime_fingerprint
      if (recovering && (is.null(scientific) || is.null(runtime))) {
        stop("Recovered workflow fingerprints are unavailable; the saved ",
             "reference could not be verified.", call. = FALSE)
      }
      if (!is.null(scientific) && !identical(scientific,
          fingerprints$effective_settings_fingerprints[[site]])) {
        stop("Workflow scientific fingerprint differs from the checked plan.",
             call. = FALSE)
      }
      if (!is.null(runtime)) {
        if (!is.na(sealed_runtime[[site]]) &&
            !identical(runtime, sealed_runtime[[site]])) {
          stop("Sealed workflow runtime fingerprint changed unexpectedly.",
               call. = FALSE)
        }
        sealed_runtime[[site]] <<- runtime
        fingerprints$runtime_fingerprints[[site]] <<- runtime
      }
    }
    if (all(vapply(values, function(x) !is.null(x$tracking_id), logical(1)))) {
      current_ids <- vapply(values, `[[`, character(1), "tracking_id")
      if (!is.null(ids) && !identical(unname(current_ids),
          unname(.imaging_tracking_ids_by_server(conns, ids)))) {
        stop("Workflow tracking identity changed unexpectedly.", call. = FALSE)
      }
      ids <<- current_ids
    }
    last_status <<- values
    values
  }
  reference <- function() {
    # Read the sealed runtime identity before making the first recovery file.
    # Subsequent status/wait calls continue to validate its immutability.
    if (is.null(ids) || is.null(last_status)) status()
    if (is.null(ids)) stop("A recovery reference is not available yet.", call. = FALSE)
    out <- c(list(schema = "dsimaging_run_v1", operation = operation,
      profile = profile, tracking_ids = .imaging_tracking_ids_by_server(conns, ids)),
      fingerprints)
    .imaging_validate_run_reference(out, names(conns))
  }
  wait <- function(timeout = 240, poll_interval = 1) {
    .imaging_wait_status(status, timeout, poll_interval)
    invisible(out)
  }
  assign <- function(newobj, columns = NULL, include_metadata = FALSE,
                     syntactic_names = FALSE, scans = "first") {
    values <- status()
    if (!all(vapply(values, function(x) isTRUE(x$is_done) &&
        x$state %in% c("PUBLISHED", "FINISHED", "ACTIVE") &&
        (!is.null(x$asset_id) || (operation == "segmentation" &&
          !is.null(x$source_asset))), logical(1)))) {
      stop("Results are not published on every site. Use run$wait() first.",
        call. = FALSE)
    }
    if (operation == "segmentation") {
      if (!is.null(columns) || include_metadata || syntactic_names || scans != "first")
        stop("Segmentation assigns a mask reference; table options apply to measurements.",
             call. = FALSE)
      assets <- vapply(values, function(x) x$asset_id %||% x$source_asset, character(1))
      return(ds.imaging.reference(conns, symbol = newobj, asset = assets, handle = handle))
    }
    ds.imaging.load_asset(conns, asset_id = values, symbol = newobj,
      handle = handle, columns = columns, include_metadata = include_metadata,
      syntactic_names = syntactic_names, scans = scans)
  }
  out <- structure(list(sites = names(conns), operation = operation,
    profile = profile, status = status, result = status, wait = wait,
    assign = assign, reference = reference,
    cached_status = function() last_status), class = "dsimaging_run")
  out
}

.imaging_validate_run_reference <- function(reference, sites) {
  fail <- function() stop("Invalid imaging run reference or different site names.",
                          call. = FALSE)
  fields <- c("schema", "operation", "profile", "tracking_ids",
              "effective_settings_fingerprints", "runtime_fingerprints")
  if (!is.list(reference) || is.object(reference) ||
      is.null(names(reference)) || anyNA(names(reference)) ||
      anyDuplicated(names(reference)) || !setequal(names(reference), fields) ||
      !identical(reference$schema, "dsimaging_run_v1") ||
      !.imaging_public_token(reference$operation) ||
      !reference$operation %in% c("radiomics", "foundation_model", "segmentation") ||
      !.imaging_public_token(reference$profile)) fail()
  for (field in c("tracking_ids", "effective_settings_fingerprints",
                 "runtime_fingerprints")) {
    values <- reference[[field]]
    if (!is.character(values) || is.object(values) || !is.null(dim(values)) ||
        is.null(names(values)) || anyNA(names(values)) ||
        anyDuplicated(names(values)) || !setequal(names(values), sites)) fail()
    if (field == "tracking_ids") {
      values <- vapply(values, .imaging_validate_tracking_id, character(1))
    } else if (anyNA(values) || any(!grepl("^[0-9a-f]{64}$", values))) fail()
    reference[[field]] <- values[sites]
  }
  reference[fields]
}

#' @export
print.dsimaging_study <- function(x, ...) {
  cat("Imaging study:", length(x$sites), "site(s)\n")
  cat("  ", paste(x$sites, collapse = ", "), "\n", sep = "")
  invisible(x)
}

#' @export
print.dsimaging_plan <- function(x, ...) {
  cat("Imaging plan:", x$operation, "|", x$profile, "|",
      length(x$sites), "site(s)\n")
  cat("  Use $check() to inspect readiness and effective settings.\n")
  invisible(x)
}

#' @export
print.dsimaging_plan_check <- function(x, ...) {
  cat("Imaging plan:", if (x$ready) "ready" else "not ready", "\n")
  cat("  Scientific settings agree:", x$scientific_agreement,
      "| Runtime identities agree:", x$runtime_agreement, "\n")
  print(x$sites, row.names = FALSE)
  invisible(x)
}

#' @export
print.dsimaging_run <- function(x, ...) {
  cat("Imaging run:", x$operation, "|", x$profile, "|",
      length(x$sites), "site(s)\n")
  values <- x$cached_status()
  if (is.null(values)) {
    cat("  Submitted; use $status() or $wait().\n")
  } else {
    for (site in names(values)) cat("  ", site, ": ", values[[site]]$state,
                                   "\n", sep = "")
  }
  invisible(x)
}
