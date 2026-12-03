test_that("resource summaries expose metadata and catalog without printing", {
  testthat::local_mocked_bindings(ds.imaging.metadata = function(...) list(n_privacy_units = 40L),
    ds.imaging.catalog = function(...) list(site=data.frame(kind="feature_table")),
    .package="dsImagingClient")
  output <- capture.output(result <- ds.imaging.summary(datasources=list(site=NULL)))
  expect_length(output, 0L)
  expect_named(result, c("metadata", "assets"))
  expect_equal(result$metadata$n_privacy_units, 40L)
})


test_that("pooled metadata sums counts without discarding suppressed sites", {
  sites <- list(a = list(n_samples=4L, n_privacy_units=3L, n_assets=2L, modality="CT"),
    b = list(n_samples=6L, n_privacy_units=5L, n_assets=3L, modality="MR"))
  testthat::local_mocked_bindings(.ds_safe_aggregate=function(...) sites, .package="dsImagingClient")
  conns <- list(a=NULL, b=NULL)
  result <- ds.imaging.metadata(datasources=conns, type="both")
  expect_identical(result$Study.Specific, sites)
  expect_equal(result$Combined$n_privacy_units, 8)
  expect_equal(result$Combined$n_samples, 10)
  expect_setequal(result$Combined$modality, c("CT", "MR"))
  sites$b$n_privacy_units <- NA_integer_
  expect_true(is.na(ds.imaging.metadata(datasources=conns)$n_privacy_units))
  sites$b <- NULL
  expect_error(ds.imaging.metadata(datasources=conns), "site|server|result", ignore.case=TRUE)
})

test_that("label summaries pool counts and withhold a suppressed combination", {
  sites <- list(a=data.frame(label=c("A","B"), n=c(3L,7L)),
    b=data.frame(label=c("A","B"), n=c(5L,6L)))
  testthat::local_mocked_bindings(.ds_safe_aggregate=function(...) sites, .package="dsImagingClient")
  conns <- list(a=NULL, b=NULL)
  result <- ds.imaging.label_distribution(datasources=conns, type="both")
  expect_identical(result$Study.Specific, sites)
  expect_equal(result$Combined, data.frame(label=c("A","B"), n=c(8L,13L)))
  expect_identical(ds.imaging.label_distribution(datasources=conns, type="split"), sites)
  sites$b <- data.frame(label=character(), n=integer())
  expect_equal(nrow(ds.imaging.label_distribution(datasources=conns)), 0L)
})


test_that("asset inventories combine descriptors with site provenance", {
  sites <- list(a=data.frame(asset_id="asset_a",kind="feature_table",modality="CT"),
    b=data.frame(asset_id=character(),kind=character(),modality=character()))
  testthat::local_mocked_bindings(.ds_safe_aggregate=function(...) sites, .package="dsImagingClient")
  out <- ds.imaging.catalog(datasources=list(a=NULL,b=NULL),type="both")
  expect_identical(out$Study.Specific,sites)
  expect_equal(out$Combined$study, "a")
  expect_equal(nrow(out$Combined),1L)
  expect_equal(ds.imaging.assets(datasources=list(a=NULL,b=NULL),type="split"),sites)
})
