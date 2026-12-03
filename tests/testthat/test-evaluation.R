test_that("standard statistical conveniences delegate unchanged", {
  seen <- list()
  testthat::local_mocked_bindings(.imaging_base = function(name, args) {
    seen[[length(seen)+1L]] <<- list(name=name, args=args)
    list(result = name, type=args$type)
  }, .package="dsImagingClient")
  conns <- list(a=NULL, b=NULL)
  expect_equal(ds.imaging.mean("metrics$dice", "both", conns), list(result="ds.mean", type="both"))
  q <- ds.imaging.quantileMean("metrics$dice", "both", conns)
  expect_named(q, c("Study.Specific", "Combined"))
  expect_equal(q$Study.Specific$type, "split")
  expect_equal(q$Combined$type, "combine")
  expect_equal(seen[[1]]$args$datasources, conns)
})

test_that("assignment uses patient policy and dsBase argument names", {
  seen <- NULL
  testthat::local_mocked_bindings(ds.imaging.load_asset = function(...) {
    seen <<- list(...); invisible(TRUE)
  }, .package="dsImagingClient")
  expect_invisible(ds.imaging.assign("features", "analysis", columns="risk_score", scans="mean", datasources=list(a=NULL)))
  expect_equal(seen$symbol, "analysis")
  expect_equal(seen$scans, "mean")
  expect_equal(seen$columns, "risk_score")
})
