test_that("foundation calls admit research and preserve package profiles", {
  testthat::local_mocked_bindings(.assign_domain_workflow = function(conns, method, request, symbol) {
    list(method = method, request = request)
  }, .package = "dsImagingClient")
  call <- ds.imaging.foundation_model(list())
  expect_identical(call$method, "imagingProcessFoundationModelDS")
  expect_identical(call$request$profile, "pai_ct_research_sitk_v1")
  for (profile in c("pai_ct_historical_a21", "pai_ct_current_1f1c0c8", "pai_ct_synthetic_v1")) {
    expect_identical(ds.imaging.foundation_model(list(), profile = profile)$request$profile, profile)
  }
  expect_error(ds.imaging.foundation_model(list(), profile = "latest"), "Unknown")
})
