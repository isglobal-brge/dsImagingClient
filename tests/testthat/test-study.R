local_study_fixture <- function(sites = c("site_a", "site_b"),
                                 .env = parent.frame()) {
  state <- new.env(parent = emptyenv())
  state$conns <- stats::setNames(rep(list(list()), length(sites)), sites)
  state$ids <- stats::setNames(paste0("trk_", sprintf("%08d", seq_along(sites)),
    "-2222-4333-8444-555555555555"), sites)
  state$hash <- strrep("a", 64L)
  state$runtime <- strrep("b", 64L)
  state$checks <- stats::setNames(lapply(sites, function(site) list(
    capability = "radiomics-cpu", configured = TRUE, installed = TRUE,
    validated = TRUE, enabled = TRUE, model_ready = TRUE, ready = TRUE,
    reason_code = "ready", profile = "aerts_signature_v2",
    effective_settings_fingerprint = state$hash,
    runtime_fingerprint = state$runtime)), sites)
  state$status <- stats::setNames(lapply(sites, function(site) list(
    state = "RUNNING", is_done = FALSE, tracking_id = state$ids[[site]],
    effective_settings_fingerprint = state$hash,
    runtime_fingerprint = state$runtime)), sites)
  state$submitted <- list()
  state$assigned <- NULL
  state$recovered <- NULL
  state$opened <- NULL
  state$checks_made <- 0L
  state$methods <- character()
  local_mocked_bindings(
    ds.imaging.init = function(conns, resource, symbol) {
      state$opened <- list(resource = resource, symbol = symbol)
      invisible(TRUE)
    },
    .ds_safe_aggregate = function(conns, expr, ...) {
      method <- as.character(expr[[1L]])
      state$methods <- c(state$methods, method)
      if (identical(method, "imagingPlanCheckDS")) {
        state$checks_made <- state$checks_made + 1L
        return(state$checks[names(conns)])
      }
      if (identical(method, "imagingWorkflowStatusDS")) {
        return(state$status[names(conns)])
      }
      stop("Unexpected method in study fixture.")
    },
    .assign_domain_workflow = function(conns, method, request, symbol = NULL) {
      state$submitted[[length(state$submitted) + 1L]] <- request
      structure(list(symbol = symbol %||% "workflow", tracking_id = state$ids),
                class = "dsimaging_domain_submission")
    },
    ds.imaging.load_asset = function(conns, asset_id, symbol, handle, ...) {
      state$assigned <- list(ids = asset_id, symbol = symbol, handle = handle)
      invisible(TRUE)
    },
    ds.imaging.workflow.recover = function(conns, tracking_id, handle) {
      state$recovered <- list(ids = tracking_id, handle = handle)
      structure(list(symbol = "recovered", tracking_id = tracking_id),
                class = "dsimaging_domain_submission")
    },
    .package = "dsImagingClient", .env = .env)
  state
}

test_that("wait requires publication on every site, not a legacy completion flag", {
  state <- local_study_fixture()
  run <- ds.imaging.open(state$conns, "images")$radiomics(masks = "masks")$submit()
  for (site in names(state$status)) {
    state$status[[site]]$state <- "PUBLISHED"
    state$status[[site]]$is_done <- TRUE
    state$status[[site]]$asset_id <- paste0("asset_", strrep("c", 32))
  }
  for (legacy_state in c("FINISHED", "ACTIVE")) {
    state$status$site_a$state <- legacy_state
    expect_error(run$wait(timeout = 0), "timed out")
  }
  state$status$site_a$state <- "FAILED"
  expect_error(run$wait(timeout = 0), "failed or was cancelled on: site_a")
  state$status$site_a$state <- "PUBLISHED"
  expect_identical(run$wait(timeout = 0), run)
})

test_that("study opens without compute and plans compare every site's science", {
  state <- local_study_fixture()
  study <- ds.imaging.open(state$conns, "images", symbol = "study")
  expect_s3_class(study, "dsimaging_study")
  expect_identical(state$opened, list(resource = "images", symbol = "study"))
  expect_length(state$methods, 0L)
  plan <- study$radiomics(masks = "masks", settings = list(bin_width = 50))
  expect_s3_class(plan, "dsimaging_plan")
  checked <- plan$check()
  expect_true(checked$ready)
  expect_true(checked$scientific_agreement)
  expect_equal(checked$sites$site, names(state$conns))
  state$checks$site_b$effective_settings_fingerprint <- strrep("c", 64)
  checked <- plan$check()
  expect_false(checked$ready)
  expect_false(checked$scientific_agreement)
  expect_error(plan$submit(), "settings disagree")
  expect_length(state$submitted, 0L)
})

test_that("unavailable capabilities fail before submission and runtime differences are visible", {
  state <- local_study_fixture()
  plan <- ds.imaging.open(state$conns, "images")$radiomics(masks = "masks")
  state$checks$site_b$installed <- FALSE
  state$checks$site_b$ready <- FALSE
  state$checks$site_b$reason_code <- "not_installed"
  expect_false(plan$check()$ready)
  expect_error(plan$submit(), "not ready on: site_b")
  expect_length(state$submitted, 0L)
  state$checks$site_b$installed <- TRUE
  state$checks$site_b$ready <- TRUE
  state$checks$site_b$runtime_fingerprint <- strrep("c", 64)
  checked <- plan$check()
  expect_true(checked$ready)
  expect_false(checked$runtime_agreement)
  expect_s3_class(plan$submit(), "dsimaging_run")
})

test_that("submit rechecks and pins science, wait finalizes, assign keeps rows remote", {
  state <- local_study_fixture()
  plan <- ds.imaging.open(state$conns, "images", symbol = "study")$radiomics(
    masks = "masks", settings = list(bin_width = 50))
  plan$check()
  run <- plan$submit()
  expect_identical(state$checks_made, 2L)
  expect_identical(state$submitted[[1L]]$profile$bin_width, 50)
  expect_identical(state$submitted[[1L]]$expected_effective_settings_fingerprint,
                   state$hash)
  expect_identical(names(run$status()), names(state$conns))
  expect_error(run$assign("features"), "not published")
  expect_error(run$wait(timeout = 0), "timed out")
  for (site in names(state$status)) {
    state$status[[site]]$state <- "PUBLISHED"
    state$status[[site]]$is_done <- TRUE
    state$status[[site]]$asset_id <- paste0("asset_", strrep("d", 32))
  }
  expect_identical(run$wait(timeout = 0), run)
  expect_true(run$assign("features"))
  expect_equal(state$assigned$symbol, "features")
  expect_equal(state$assigned$handle, "study")
  expect_identical(names(state$assigned$ids), names(state$conns))
  expect_identical(run$result(), run$status())
  expect_false(any(grepl("hpc", state$methods)))
})

test_that("a public reference survives serialization and requires fresh authorization", {
  state <- local_study_fixture()
  study <- ds.imaging.open(state$conns, "images", symbol = "study")
  run <- study$radiomics(masks = "masks")$submit()
  reference <- unserialize(serialize(run$reference(), NULL))
  expect_identical(reference$schema, "dsimaging_run_v1")
  expect_identical(reference$tracking_ids, state$ids)
  expect_false(any(vapply(reference, is.function, logical(1))))
  expect_setequal(names(reference), c("schema", "operation", "profile",
    "tracking_ids", "effective_settings_fingerprints", "runtime_fingerprints"))
  fresh <- ds.imaging.open(state$conns, "images", symbol = "fresh")
  recovered <- fresh$recover(reference)
  expect_s3_class(recovered, "dsimaging_run")
  expect_equal(state$recovered$handle, "fresh")
  expect_identical(recovered$reference(), reference)
  reference$private_path <- "/srv/private/patient.nii"
  expect_error(fresh$recover(reference), "Invalid imaging run reference")
  reference$private_path <- NULL
  names(reference$tracking_ids)[[1L]] <- "other_site"
  expect_error(fresh$recover(reference), "different site names")
})

test_that("single-site shape and print methods stay predictable and public", {
  state <- local_study_fixture("site_a")
  study <- ds.imaging.open(state$conns, "images")
  plan <- study$radiomics(masks = "masks")
  run <- plan$submit()
  expect_identical(names(run$status()), "site_a")
  expect_identical(plan$check()$sites$site, "site_a")
  expect_identical(names(run$reference()$tracking_ids), "site_a")
  rendered <- capture.output(print(study), print(plan), print(plan$check()), print(run))
  expect_true(any(grepl("site_a", rendered, fixed = TRUE)))
  expect_false(any(grepl("function|password|/srv/|resource_symbol|DSConnection", rendered)))
})

test_that("public projections reject malformed identities and discard private extras", {
  state <- local_study_fixture()
  plan <- ds.imaging.open(state$conns, "images")$radiomics(masks = "masks")
  state$checks$site_a$path <- "/srv/private/patient.nii"
  expect_false("path" %in% names(plan$check()$sites))
  state$checks$site_a$reason_code <- "/srv/private/patient.nii"
  expect_error(plan$check(), "invalid public response")
  state$checks$site_a$reason_code <- "ready"
  state$checks$site_a$runtime_fingerprint <- "not_a_hash"
  expect_error(plan$check(), "invalid public response")
  state$checks$site_a$runtime_fingerprint <- state$runtime
  run <- plan$submit()
  state$status$site_a$state <- "RUNNING"
  state$status$site_a$is_done <- TRUE
  expect_error(run$status(), "invalid response")
  state$status$site_a$state <- "FAILED"
  expect_error(run$wait(timeout = 0), "failed or was cancelled on: site_a")
})

test_that("references use sealed runtime identities and reject changed science or runtime", {
  state <- local_study_fixture()
  run <- ds.imaging.open(state$conns, "images")$radiomics(masks = "masks")$submit()
  for (site in names(state$status)) {
    state$status[[site]]$effective_settings_fingerprint <- state$hash
    state$status[[site]]$runtime_fingerprint <- strrep("d", 64)
  }
  reference <- run$reference()
  expect_identical(unname(reference$runtime_fingerprints), rep(strrep("d", 64), 2))
  expect_identical(run$status()$site_a$effective_settings_fingerprint, state$hash)
  state$status$site_a$runtime_fingerprint <- strrep("e", 64)
  expect_error(run$status(), "runtime fingerprint changed")
  state$status$site_a$runtime_fingerprint <- strrep("d", 64)
  state$status$site_a$effective_settings_fingerprint <- strrep("e", 64)
  expect_error(run$status(), "scientific fingerprint differs")
  state$status$site_a$effective_settings_fingerprint <- "/srv/private/settings.yaml"
  expect_error(run$status(), "invalid response")
})

test_that("first recovered status verifies both saved fingerprints", {
  state <- local_study_fixture()
  study <- ds.imaging.open(state$conns, "images")
  reference <- study$radiomics(masks = "masks")$submit()$reference()
  recovered <- study$recover(reference)
  state$status$site_a$runtime_fingerprint <- strrep("d", 64)
  expect_error(recovered$status(), "runtime fingerprint changed")
  state$status$site_a$runtime_fingerprint <- state$runtime
  state$status$site_a$effective_settings_fingerprint <- strrep("e", 64)
  expect_error(recovered$status(), "scientific fingerprint differs")
  state$status$site_a$effective_settings_fingerprint <- NULL
  expect_error(recovered$status(), "fingerprints are unavailable")
  state$status$site_a$effective_settings_fingerprint <- state$hash
  state$status$site_a$runtime_fingerprint <- NULL
  expect_error(recovered$status(), "fingerprints are unavailable")
  state$status$site_a$runtime_fingerprint <- state$runtime
  expect_identical(recovered$reference(), reference)
})

test_that("plan inputs reject paths and accept reinstated voxel controls", {
  state <- local_study_fixture()
  study <- ds.imaging.open(state$conns, "images")
  expect_error(study$radiomics(masks = "/private/mask.nii"), "never a path")
  expect_error(study$radiomics(masks = "masks", profile = "/private/profile.yaml"),
    "supported radiomics settings")
  expect_s3_class(study$radiomics(masks = "masks", settings = list(voxel_based = TRUE)),
    "dsimaging_plan")
  expect_error(study$radiomics(masks = "masks", settings = list(bin_width = NA_real_)),
    "Invalid radiomics setting")
  expect_error(study$radiomics(masks = "masks", batch_size = 101L),
    "1 through 100")
  expect_true(ds.imaging.radiomics.profile.voxel_firstorder()$voxel_based)
})


test_that("core image references use assign only and return no bearer", {
  calls <- list()
  state <- list(site_a = "img", site_b = "img")
  local_mocked_bindings(
    datashield.symbols = function(conns) state[names(conns)],
    datashield.assign.expr = function(conns, symbol, expr, success, error) {
      calls[[length(calls) + 1L]] <<- expr
      for (site in names(conns)) {
        state[[site]] <<- c(state[[site]], symbol)
        success(site)
      }
    },
    datashield.aggregate = function(...) stop("Core references must not aggregate."),
    .package = "DSI")
  expect_true(ds.imaging.reference(list(site_a = list(), site_b = list()),
    symbol = "images_ref", asset = "images", handle = "img"))
  expect_length(calls, 1L)
  expect_identical(calls[[1L]], call("imagingReferenceDS", "img", "images"))
  expect_error(ds.imaging.reference(list(site_a = list()), asset = "/private/image"),
    "never a path")
})

for (operation in c("foundation_model", "segmentation")) local({
  kind <- operation
  test_that(paste(kind, "uses the same preflight, publication and recovery lifecycle"), {
    state <- local_study_fixture()
    study <- ds.imaging.open(state$conns, "images", newobj = "study")
    plan <- if (kind == "foundation_model") study$foundation_model(
      profile = "pai_ct_synthetic_v1", image_asset = "ct", alias = "embeddings") else
      study$segmentation(ds.imaging.segmenter.ct_lung_threshold(min_voxels = 1L), alias = "masks2")
    expect_identical(plan$operation, kind)
    expect_true(plan$check()$ready)
    state$checks$site_b$effective_settings_fingerprint <- strrep("f", 64)
    expect_error(plan$submit(), "settings disagree")
    expect_length(state$submitted, 0L)
    state$checks$site_b$effective_settings_fingerprint <- state$hash
    state$checks$site_b$ready <- FALSE
    expect_error(plan$submit(), "not ready on: site_b")
    state$checks$site_b$ready <- TRUE
    run <- plan$submit(newobj = "calculation")
    expect_identical(run$operation, kind)
    expect_identical(state$submitted[[1]]$expected_effective_settings_fingerprint, state$hash)
    expect_identical(state$submitted[[1]]$handle, "study")
    expect_error(run$wait(timeout = 0), "timed out")
    expect_error(run$assign("results"), "not published")
    for (site in names(state$status)) {
      state$status[[site]]$state <- "PUBLISHED"
      state$status[[site]]$is_done <- TRUE
      state$status[[site]]$asset_id <- paste0("asset_", strrep("d", 32))
    }
    expect_identical(run$wait(timeout = 0), run)
    assigned_reference <- NULL
    local_mocked_bindings(ds.imaging.reference = function(conns, symbol, asset, handle) {
      assigned_reference <<- list(symbol = symbol, asset = asset, handle = handle)
      invisible(TRUE)
    }, .package = "dsImagingClient")
    expect_true(run$assign("results"))
    if (kind == "foundation_model") {
      expect_identical(state$assigned$symbol, "results")
      expect_null(assigned_reference)
    } else {
      expect_null(state$assigned)
      expect_identical(assigned_reference$symbol, "results")
      expect_identical(names(assigned_reference$asset), names(state$conns))
      expect_error(run$assign("results", columns = "patient_id"), "mask reference")
    }
    reference <- unserialize(serialize(run$reference(), NULL))
    expect_identical(reference$operation, kind)
    recovered <- ds.imaging.open(state$conns, "images", newobj = "fresh")$recover(reference)
    expect_identical(recovered$operation, kind)
    expect_identical(recovered$reference(), reference)
    state$status$site_a$runtime_fingerprint <- strrep("f", 64)
    expect_error(recovered$status(), "runtime fingerprint changed")
  })
})

test_that("segmentation can assign existing source masks without a derived table", {
  state <- local_study_fixture()
  plan <- ds.imaging.open(state$conns, "images")$segmentation(ds.imaging.segmenter.existing_mask("masks"))
  run <- plan$submit()
  for (site in names(state$status)) {
    state$status[[site]]$state <- "PUBLISHED"
    state$status[[site]]$is_done <- TRUE
    state$status[[site]]$source_asset <- "masks"
  }
  local_mocked_bindings(ds.imaging.reference = function(conns, symbol, asset, handle) {
    expect_identical(unname(asset), c("masks", "masks"))
    invisible(TRUE)
  }, .package = "dsImagingClient")
  expect_true(run$assign("mask_reference"))
  state$status$site_a$source_asset <- "/private/mask.nii"
  expect_error(run$status(), "invalid response")
})

test_that("all plan constructors respect closed studies and public selectors", {
  state <- local_study_fixture()
  local_mocked_bindings(ds.imaging.destroy = function(...) TRUE, .package = "dsImagingClient")
  study <- ds.imaging.open(state$conns, "images")
  expect_error(study$foundation_model(image_asset = "/private/ct"), "never paths")
  expect_error(study$foundation_model(profile = "latest"), "Unknown")
  expect_error(study$segmentation(list(provider = "/private/model")), "constructor")
  study$close()
  expect_error(study$foundation_model(), "closed")
  expect_error(study$segmentation(ds.imaging.segmenter.ct_lung_threshold()), "closed")
})
