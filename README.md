# dsImagingClient 0.7.0 — for analysts

Open an authorized imaging Resource, plan a calculation, check site readiness,
submit, wait and assign its patient measurements. Use ordinary dsBase functions
on the resulting server-side data frames. Images, masks, identifiers and feature
rows stay at each site. Your machine needs R >= 4.2, DSI >= 1.5, DSOpal and
these client packages; it needs no Python or model weights.

## One complete session

Your administrator supplies the Opal URL, Resource name and clinical table.
This example assumes the released collection has a `masks` asset and the clinical
table has a unique `patient_id`. Set the four login environment variables to your
own connection details before starting R.

```r
library(DSOpal)
library(dsImagingClient)
library(dsBaseClient)

builder <- DSI::DSLoginBuilder$new()
builder$append(
  server = "site_a",
  url = Sys.getenv("OPAL_URL"),
  user = Sys.getenv("OPAL_USER"),
  password = Sys.getenv("OPAL_PASSWORD"),
  table = Sys.getenv("OPAL_TABLE"),
  driver = "OpalDriver"
)
conns <- DSI::datashield.login(builder$build(), assign = TRUE, symbol = "clinical")
study <- ds.imaging.open(datasources = conns, resource = "imaging.images")
plan <- study$radiomics(
  masks = "masks",
  profile = "demo_ct_firstorder_v1",
  settings = list(bin_width = 25)
)
plan$check()
run <- plan$submit()
run$wait(timeout = 300)
run$assign("features")
ds.merge(
  x.name = "features",
  y.name = "clinical",
  by.x.names = "patient_id",
  by.y.names = "patient_id",
  newobj = "linked",
  datasources = conns
)
ds.mean("linked$original_firstorder_Mean", type = "combine", datasources = conns)
ds.mean("linked$original_firstorder_Mean", type = "split", datasources = conns)
ds.mean("linked$original_firstorder_Mean", type = "both", datasources = conns)
ds.glm(
  formula = "linked$original_firstorder_Mean ~ 1",
  family = "gaussian",
  datasources = conns
)
study$close()
DSI::datashield.logout(conns)
```

Append another login row for each site. `combine` pools the released sufficient
statistics; `split` keeps site estimates; `both` returns both. A pooled GLM uses
all participating sites; fitting with a subset of `conns` gives a site model.
The illustration fits an intercept, not a clinical prediction model. Small
cohorts can be refused by dsBase even when assignment succeeds.

`check()` reports configured, installed, validated, enabled and model-ready states
and compares scientific settings across sites. `submit()` repeats those checks.
`wait()` returns only after validated publication; timeout leaves work running.
`assign()` returns an acknowledgement and creates one row per patient at each
server. Its default `scans = "first"` selects the smallest sample ID per patient;
`"mean"` averages numeric measurements and `"error"` requires one scan.

## The same plan for each capability

On an open study, choose one of these plans and use the same lifecycle:

```r
plan <- study$foundation_model(profile = "pai_ct_research_sitk_v1")
# Or: plan <- study$segmentation(
#   segmenter = ds.imaging.segmenter.lungmask(), alias = "lung_masks")
# Or: plan <- study$radiomics(masks = "masks", profile = "demo_ct_firstorder_v1")
plan$check()
run <- plan$submit()
run$wait(timeout = 300)
run$assign("result")
```

Foundation models assign patient feature tables, including the frozen risk score.
Segmentation assigns an opaque mask reference for server-side consumers; use the
published alias with `ds.imaging.segmentation.metrics()` to create patient
measurement tables. Masks and images stay on the servers. The plan checks,
submission recheck, timeout behavior and recovery reference work alike for all
three operations. `submit(newobj = "workflow")` names the server workflow.
Standalone client functions remain available for custom workflows.

For AUC, call `dsBaseClient::ds.auc(pred = "linked$risk_score",
y = "linked$endpoint", datasources = conns)` after joining an observed binary
outcome to the frozen predictions for the same complete cases. The result is a
named list by site, each containing `AUC` and `se`; there is no pooled `type`
argument. See the [foundation article](vignettes/foundation-embeddings.Rmd).

## Learn with public samples

The articles show exactly the analyst code after login and actual precomputed
DSLite results from six distinct pinned public patients. Three patients per site
are too few for the default GLM gate; those refusals are retained. The demonstration
sites are software partitions, not claims about participation by source hospitals.

- [First look and QC](vignettes/first-look.Rmd)
- [Radiomics and pooled/split dsBase models](vignettes/radiomics-models.Rmd)
- [Segmentation and agreement metrics](vignettes/segmentation-metrics.Rmd)
- [Foundation-model embeddings](vignettes/foundation-embeddings.Rmd)
- [Recovering runs](vignettes/recovering-runs.Rmd)

The [article builder](tools/articles/README.md) keeps manager/profile preparation
separate and can use DSOpal against prepared real sites. The short
[collection example](inst/examples/store-collection.R) also joins QC to clinical data.

For recovery, save `run$reference()` after the server seals its runtime identity,
log in again, reopen the same Resource and pass the saved list to `study$recover()`.
The reference contains public tracking IDs and fingerprints, not credentials.
Live study/run objects retain authenticated connections and must not be serialized.
Shared job discovery follows the administrator's node policy. Patient tables
remain protected by fresh collection authorization and dsBase disclosure control.

See the [server administrator guide](https://github.com/isglobal-brge/dsImaging)
for capabilities and node policies, and [NEWS](NEWS.md) for API migration.

Build this documentation locally from the checkout with
`Rscript tools/build-docs.R` after installing pkgdown, knitr and rmarkdown.
The build uses precomputed articles and does not deploy.
