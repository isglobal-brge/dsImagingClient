# dsImagingClient 0.7.0

An analyst client for authorized imaging resources and server-side workflows.
R >= 4.2 and DSI >= 1.5 are supported. The client requires neither Python nor
`dsHPCClient` for the study API. Server capabilities are prepared and enabled by
an administrator; analyst calls never install Python packages or model weights.

Released filesystem and generic S3 collections use the same analyst API. Managers
paste dsimaging-admin's settings into the server's collection Resource form;
analysts need only its Resource name. The
[released-collection example](inst/examples/store-collection.R) calculates QC,
assigns patient measurements, merges clinical data and fits a dsBase model.

## A radiomics study

```r
library(dsImagingClient)

study <- ds.imaging.open(conns, resource = "images")
study$metadata()
study$assets()
plan <- study$radiomics(
  masks = "masks", profile = "aerts_signature:v2",
  settings = list(bin_width = 25))
plan$check()
run <- plan$submit()
saveRDS(run$reference(), "radiomics-run.rds")
run$wait(timeout = 240)
run$assign("features")
# Apply an approved DataSHIELD analysis to the server-side features symbol.
```

`check()` returns a data frame in `$sites` containing configured, installed,
validated, enabled and model-ready states, safe reason codes, the effective
scientific fingerprint and the capability runtime fingerprint for each site.
`$ready` requires every site to be ready and to agree on effective scientific
settings. Different runtime identities are visible in `$runtime_agreement` and
are allowed; assess whether those implementation differences suit your study.
`submit()` repeats preflight and binds the expected scientific fingerprint to
the server's immutable profile snapshot. Changes to a requested bin width,
normalization, resampling or feature selection must affect that fingerprint.

The new study defaults to Aerts v2. The older `aerts_signature()` constructor
continues to default to historical v1. Neither profile is a fitted prognostic
model; a profile name containing `ibsi` is not a conformance certificate.
The 0.6.1 voxel capability is reinstated with real voxel execution. For maps use
`profile = "voxel_map_firstorder:v1"`, with `settings = list(kernel_radius = 2,
voxel_batch = 256, parameters = list(featureClass = list(firstorder = "Mean")))`.
After completion, `ds.imaging.reference(conns, "maps", asset = run$status())`
assigns an opaque reference for approved downstream server processes.
`run$assign("roi")` assigns per-patient mean/q25/q50/q75 columns at the servers;
use `ds.mean` and `ds.quantileMean` on those columns. No ROI protocol is registered.

`run$status()` and `run$result()` always return named lists by site, even for
one site. `wait()` polls the same server lifecycle and includes complete-roster
validation and publication. Published success is `PUBLISHED` with `is_done = TRUE`.
Failure, cancellation and timeout raise errors; a timeout leaves work running.
Call `run$wait()` again or save the public reference and reconnect later.
`assign()` returns invisibly TRUE after assigning every site's feature table.
No feature rows, patient IDs, images or private execution children are returned.

`assign()` accepts `columns`, `include_metadata`, `syntactic_names`, and `scans`.
The patient key is always present. Default `scans="first"` selects the smallest
sample ID per patient; `"mean"` averages numeric measurements and `"error"`
requires a single scan. Join Opal clinical tables with ordinary `ds.merge`.
All statistics then use dsBase/dsSurvival's usual controls.

See [the analyst script](inst/examples/plug-and-play.R) for login, segmentation,
radiomics, voxel maps, foundation embeddings, clinical joins, logistic and Cox
models, client meta-analysis and Dice summaries. The script accepts DSOpal or
DSLite login data; setup is separate in the server integration harness.

| dsBaseClient function | Imaging equivalent / use |
| --- | --- |
| ASSIGN / `ds.dataFrame` | `run$assign(newobj)` / `ds.imaging.assign(x,newobj)` |
| `ds.merge` | use `ds.merge` on the assigned patient key |
| `ds.mean` | `ds.imaging.mean` (identical result) |
| `ds.quantileMean` | `ds.imaging.quantileMean` (identical split/combine; both wraps them) |
| `ds.dim` | `ds.imaging.dim` (identical result) |
| `ds.colnames` | `ds.imaging.colnames` (split identical; combine unions names) |
| `ds.summary` | `ds.imaging.summary(x)`; NULL describes the image resource |
| `ds.table` | `ds.imaging.table` (identical result) |
| `ds.glm`, `ds.auc` | call the standard functions on assigned columns |
| `ds.dataFrameSubset` | call directly, including for 4096-column embeddings |
| dsSurvivalClient `ds.coxph.SLMA`, `ds.survfit` | call directly after `ds.merge` |

Resource inventories combine public descriptors with a `study` column.
Every imaging summary accepts `type=c("combine","split","both")`. Wrappers
use dsBaseClient pooling; pooled quantiles are weighted approximations. For
upstream APIs lacking both, the combined result has `Study.Specific` and
`Combined` components. `datasources=NULL` discovers DSI connections; `newobj`
names assigned objects. Old positional `conns`/`symbol` remain supported.

## Recover after a fresh login

```r
# conns2 must use the same public site names as the saved reference.
fresh <- ds.imaging.open(conns2, resource = "images")
run <- fresh$recover(readRDS("radiomics-run.rds"))
run$wait(timeout = 240)
run$assign("features")
```

`run$reference()` is a plain versioned list of public tracking IDs, profile name
and per-site scientific/runtime fingerprints. The first call queries status and
uses the sealed workflow runtime identity when the server provides it; before
that identity is available the preflight fingerprint is retained. Scientific
identity must match the checked plan, and a sealed runtime identity cannot
change across subsequent status calls. Recovery verifies both saved fingerprints
on its first status call; missing or changed fingerprints fail closed. For a
recoverable reference, save after the server provides its sealed fingerprints.
The reference contains no connection,
credential, storage path or private bearer. Live study, plan and run methods
retain authenticated connections: save the reference rather than the live
object. Public tracking IDs do not authorize data access. Recovery requires the
fresh Resource's exact admitted collection; session symbols are not durable
recovery credentials. `ds.imaging.jobs(conns)` can rediscover public imaging
roots, subject to the site's shared logical-queue disclosure policy.

## Use images without radiomics

```r
study <- ds.imaging.open(conns, resource = "images")
study$reference("images_ref", asset = "images")
# Pass the symbol images_ref to an approved server-side consumer.
```

Opening a file/CSV Resource, inspecting its public metadata and assigning a
version-1 reference require no Python or compute execution. The image reference
stays in each server session. Trusted server packages resolve it through the
`dsImaging::imagingResolveReference()` integration API and keep private routes,
patient mappings and bytes inside the site. `study$close()` revokes the handle
and its dependent references. The symbol is not a downloadable image or a
portable bearer. This image reference differs from `run$reference()`, which is
a public recovery document for a submitted workflow.

## Segmentation and capability discovery

Use `ds.imaging.capabilities(conns)` and `ds.imaging.models(conns)` to inspect
site readiness. A segmentation plan selects an approved provider by name:

```r
plan <- study$radiomics(
  segmenter = ds.imaging.segmenter.ct_lung_threshold(),
  profile = "demo_ct_firstorder_v1")
plan$check()
```

Supply exactly one of `masks` or `segmenter`. LungMask, TotalSegmentator, nnU-Net
and MONAI require complete, verified administrator-registered model bundles.
Their public manifest digests identify model configuration, never patient data.
Missing, changed or disabled bundles fail before work. Existing masks and CT
thresholding require no learned weights. Administrator model recipes and
capability preparation are documented with the server release.

## Compatibility domain functions

These entry points remain available. They require the appropriate validated,
enabled capability at every site; a registered runner name is not proof of
readiness. Use an explicit handle for these examples, for example
`ds.imaging.open(conns, resource = "images", symbol = "img")`.

- `ds.imaging.dicom.convert()`
- `ds.imaging.preprocess()`
- `ds.imaging.mask.operation()`
- `ds.imaging.qc.metrics()`
- `ds.imaging.qc.visuals()`
- `ds.imaging.rt.convert()`
- `ds.imaging.rt.dose()`
- `ds.imaging.spatial.process()`
- `ds.imaging.wsi.tile()`
- `ds.imaging.embeddings.extract()`
- `ds.imaging.segment()`
- `ds.imaging.radiomics.extract()`
- `ds.imaging.radiomics.segment_and_extract()`
- `ds.imaging.radiomics.process_collection()`
- `ds.imaging.radiomics.collection_status()`
- `ds.imaging.radiomics.collection_publish()`
- `ds.imaging.radiomics.load_features()`

## Preprocessing, Masks, And QC

```r
ds.imaging.dicom.convert(conns, dicom_asset = "dicom", handle = "img")

ds.imaging.preprocess(
  conns,
  operations = c("resample", "clamp", "float32"),
  spacing = c(1, 1, 1),
  lower = -1000,
  upper = 400,
  handle = "img"
)

ds.imaging.mask.operation(
  conns,
  operation = "label_select",
  mask_asset = "totalseg_masks",
  labels = c(10, 11),
  handle = "img"
)

ds.imaging.qc.metrics(conns, mask_asset = "lung_masks", handle = "img")

ds.imaging.qc.visuals(conns, mask_asset = "lung_masks", max_tiles = 64,
  max_size = 192, handle = "img")
ds.imaging.embeddings.extract(conns, handle = "img")
ds.imaging.spatial.process(
  conns,
  operations = c("resample", "crop_to_mask"),
  mask_asset = "lung_masks",
  spacing = c(1, 1, 1),
  handle = "img"
)

# Radiotherapy assets can become reusable masks/tables.
rt <- ds.imaging.rt.convert(conns, rt_asset = "rt_struct", rois = "GTV-1",
  alias = "rt_masks", handle = "img")
ds.imaging.workflow.status(conns, rt)
# Run dose analysis after successful mask publication on every node.
ds.imaging.rt.dose(conns, mask_asset = "rt_masks", handle = "img")

# DICOM SEG uses the explicitly mapped source series; selected segments union.
ds.imaging.rt.convert(conns, rt_asset = "dicom_seg", dicom_asset = "dicom",
  segment_numbers = c(1L, 2L), output_asset = "seg_masks", handle = "img")

# Declare public ROI names and voxel values in the mapped labelled mask.
dose <- ds.imaging.rt.dose(conns, mask_asset = "labelled_masks",
  roi_labels = c("Tumour", "SpinalCord"), mask_labels = c(1L, 2L),
  output_asset = "roi_dose", alias = "roi_dose", handle = "img")
# After successful publication on every node, ASSIGN the complete table.
ds.imaging.load_asset(conns, asset_id = "roi_dose", symbol = "dose",
  handle = "img")

# WSI/pathology studies can publish tile manifests and optional tile PNGs.
ds.imaging.wsi.tile(conns, tile_size = 512, max_tiles = 1000, handle = "img")

# An administrator-installed MONAI bundle must return one mask per sample.
ds.imaging.segment(conns,
  segmenter = ds.imaging.segmenter.monai_bundle("registered_bundle"), handle = "img")
```

These routes require exact sample-to-patient associations in the sealed
collection roster. Each DICOM series enumerates and hashes every instance;
RTSTRUCT, DICOM SEG, RTDOSE and RTPLAN assets must match the sample's canonical patient
identifier and DICOM references. Ambiguous or incomplete inputs fail closed.
RT conversion produces one combined binary ROI mask per sample. Binary SEG
must reference the mapped series, match its patient/study/frame and use the
referenced source image grid. Select SEG labels with `rois` or numbers with
`segment_numbers`; select one segment in each separate call for per-segment
mask assets. Fractional SEG and ambiguous or resampled frame mappings remain
unavailable.

The analyst receives opaque workflow and asset references. Masks, slides,
tiles, per-slide tile counts, local manifests and paths remain server-side.
WSI `max_tiles` is a per-slide cap. A dose asset is a complete per-ROI table
that `ds.imaging.load_asset()` can assign in the authorized server session;
its individual rows never cross through an imaging aggregate method. Supplying
`roi_labels` and paired positive integer `mask_labels` declares a public schema:
every sample has one `roi_label` row per declared ROI with `dose_min`, `dose_max`,
`dose_mean`, `dose_std` and `dose_voxels`. This permits tumour mean dose and
organ-at-risk maximum dose in the same table. Absent labels produce missing
measurements and zero voxels; undeclared mask values are ignored. No labels
are discovered from private masks. For a set of masks, use `mask_assets` with
one asset per ROI instead of `mask_asset`; for example, `c("tumour", "cord")`
with `mask_labels = c(1L, 1L)`. Each asset must cover the exact admitted roster.
Without a declared schema, legacy rows remain `whole_grid` and one optional
`mask` (the union of positive mask voxels).
Downstream DataSHIELD methods retain their disclosure controls, and minimum
cohort sizes count distinct patients rather than tiles or ROI rows.

QC `max_tiles` defaults to 64 (range 1–1024); `max_size` defaults to 192 pixels
(range 16–4096). All inputs are validated, then thumbnails are rendered in
stable sample order up to the cap. The complete output mapping records capped
samples explicitly. PNG names are pseudonymous; the unchanged local CSV lists
rendered samples and stays server-side. `max_images` remains deprecated and
ignored.

Use `ds.imaging.radiomics.profile.aerts_signature(version = "v2")` for the
published four-feature selection: original Energy, Compactness2 (sphericity
cubed), original GLRLM GrayLevelNonUniformity and wavelet-HLH GLRLM
GrayLevelNonUniformity. PyRadiomics settings match the historical profile.
The default `version = "v1"` preserves the Aerts-inspired historical selection
(Energy, Compactness1 and original/wavelet-HLH RunLengthNonUniformity) and its
byte-identical YAML. These profiles select features; they do not contain fitted
prognostic coefficients. The client supplies v1's four-feature filter; a direct
server v1 request without that filter retains the broader YAML candidate set.
The server enforces v2's exact four-feature selection.
[Aerts et al. (2014)](https://doi.org/10.1038/ncomms5006)
names the signature; its [supplement](https://www.ebi.ac.uk/europepmc/webservices/rest/PMC4059926/supplementaryFiles)
identifies Compactness2 in Figure 1 and feature 16. The
[PyRadiomics replication](https://pmc.ncbi.nlm.nih.gov/articles/PMC6805885/)
documents the equivalent sphericity-cubed definition.

The public client surface is `ds.imaging.*`; the former `ds.radiomics.*` and
`ds.segmenter.*` compatibility wrappers have been retired before production use.

## Public LUNG1 Study Demo

A reproducible TCIA NSCLC-Radiomics/LUNG1 federated radiomics study is bundled
under `inst/demos/lung1_federated_study`. It prepares CT + RTSTRUCT `GTV-1`
masks, publishes three simulated sites with `dsimaging-admin`, runs
dsHPC-backed Aerts-inspired v1 radiomics through `dsImaging`, and compares the federated
DataSHIELD feature summaries with a central PyRadiomics baseline. The historical
full validation used 422 public LUNG1 patients that passed conversion and is
based on the public Aerts/LUNG1 radiomics workflow. Its historical feature
selection uses RunLengthNonUniformity and Compactness1; it is not the published
four-feature selection now available as v2. No historical demonstration was
rerun for the 0.5.0 admission changes.

The demo also includes `run_lung1_linked_dslite.R`, a one-node engineering
acceptance that keeps `clinical.csv` as a normal DataSHIELD table, publishes
only structural imaging metadata, builds an opaque radiomics feature view, and
trains a patient-DP dsFlower logistic model. It is a systems demonstration, not
clinical validation or a three-node federation.

## Documentation sources

`README.md`, `NEWS.md`, package help and the vignette sources describe this
release. Historical vignettes are labelled as prior evidence. The stale generated
`docs/` site has been removed; regenerate it with `pkgdown::build_site()` from
the release checkout before publishing the documentation site. This repository
change does not publish a site.
