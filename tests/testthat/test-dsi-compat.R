test_that("DSI 1.5 assignment signatures preserve literal calls and ACKs", {
  captured <- NULL
  local_mocked_bindings(
    datashield.assign.expr = function(conns, symbol, expr, async = TRUE,
                                      success = NULL, error = NULL) {
      captured <<- expr
      success(names(conns)[[1L]])
    }, .package = "DSI")
  expr <- call("imagingInitDS", "resource_symbol")
  expect_true(dsImagingClient:::.imaging_assign_exact(list(site_a = NULL),
    "Assignment", function(success, error) {
      dsImagingClient:::.imaging_dsi_assign("datashield.assign.expr",
        list(site_a = NULL), symbol = "img", expr = expr,
        success = success, error = error)
    }))
  expect_identical(captured, expr)
})
