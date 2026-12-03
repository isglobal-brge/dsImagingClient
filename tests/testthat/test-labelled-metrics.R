test_that('labelled metrics forward explicit scientific choices through DSI', {
  request <- NULL
  testthat::local_mocked_bindings(.submit_imaging_job = function(conns, job) {
    request <<- job
    invisible(job)
  }, .package = 'dsImagingClient')
  mapping <- list(right_lung=list(prediction=1L,reference=7L),
    left_lung=list(prediction=2L,reference=9L))
  ds.imaging.segmentation.metrics('prediction','reference',datasources=list(site=list()),
    label_map=mapping,hd95='max_directed',aggregate='complete')
  expect_equal(jsonlite::fromJSON(request$config$label_map)$left_lung$reference,9)
  expect_equal(request$config$hd95,'max_directed')
  expect_equal(request$config$aggregate,'complete')
  expect_equal(request$config$absent_reference,'missing')
  expect_equal(request$runner,'imaging_qc_metrics')
})
