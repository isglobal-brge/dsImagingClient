# dsImagingClient 0.7.0: analyst migration

* `run$wait()` returns successfully only when every site reports `PUBLISHED`.
  Older `FINISHED`/`ACTIVE` completion flags keep polling; terminal failures name
  the affected sites. Update the server flavour with the matching collection
  finalization fix; analyst scripts and saved run references stay compatible.
* All study capabilities now use plans: `study$foundation_model()` and
  `study$segmentation()` share radiomics' check, submit, wait, assign and recovery
  semantics. Submission rechecks scientific agreement and pins it on the server.
  Segmentation assigns an opaque mask reference; foundation models assign patient
  tables. Standalone functions and every existing provider/profile remain available.
* Examples and articles use study plans and `dsBaseClient::ds.auc(pred, y,
  datasources)`, preserving its per-site `AUC`/`se` result.
* Data-manager installation and Python examples use `dsimaging-store` 0.4.0.

* Use `ds.imaging.open()` and the plan/check/submit/wait/assign lifecycle.
  Success is published, not merely worker completion. `datasources` and `newobj`
  follow dsBase conventions; compatibility positional calls remain supported.
* Patient data frames include a join key and explicit repeated-scan policy.
  Replace imaging-specific evaluation/ROI registration with ordinary dsBase or
  dsSurvival methods. Standard means support combine/split/both.
* Save `run$reference()` rather than live authenticated closures. Reopen the exact
  authorized Resource after login and recover by public tracking IDs and hashes.
* The study defaults to Aerts v2; the explicit historical Aerts constructor keeps
  v1 by default. Profiles select features and are not fitted prognostic models.
* The historical LUNG1 and synthetic validation articles are replaced by five
  analyst tutorials generated from pinned public samples; historical results are
  not represented as a new acceptance run.

# Plug-and-play patient tables (development 0.7.0, 2026-12-03)

* Add an analyst-only released-collection example: open the registered Resource,
  calculate QC, assign patient measurements, merge clinical data and use ds.glm.
  The same API works with filesystem and generic S3 Resources without analyst
  credentials or configuration. Three-patient acceptance retains dsBase's GLM
  refusal; a separate synthetic cohort demonstrates successful fitting.
* Replace vendor-specific storage defaults and examples with generic S3 settings.
  Server 0.7.0 reads full released collection relations while retaining schema-1
  migration support; managers use its new Resource settings form/helper.

* Add configurable per-organ Dice/HD95 assignments, a separate TotalSegmentator
  v1 constructor and LungMask inference controls. Binary metric defaults remain
  compatible. New analyst-only LCTSC, pediatric/AMOS, IBSI and RIDER examples
  merge private measurements using dsBase and retain standard suppression.

* Assign radiomics, 4096-dimensional foundation embeddings/frozen risk,
  segmentation Dice/HD95, and voxel ROI measurements as ordinary patient-level
  data frames with the patient join key. Repeated scans have an explicit rule.
* Remove evaluation/ROI registration APIs, disclosure ledgers, stricter bespoke
  gates and imaging privacy profiles. Statistics use dsBase/dsSurvival.
* Add DSI default connections, newobj aliases, standard summary conveniences
  with combined/split/both results, and analyst-only end-to-end acceptance.
* Successful prepare() enables a capability by default; no manual runtime
  revision or per-study registration is needed. See migration notes.

Earlier entries below describe historical behavior superseded by this change.

# Earlier 0.7.0 development snapshots (superseded)

* Preserve the analyst API while migrating server execution and shared observation
  to dsHPC/dsHPCClient 0.5.0. No runner, job-spec, image, mount or key argument is
  exposed. Administrators must follow the server's SDK migration notes.
* Add `ds.imaging.foundation_model()` for the frozen Pai CT capability. The
  research SimpleITK profile is the default; outputs are opaque server-side assets.
  Upgrade the server and re-prepare its foundation capability alongside this
  client. The a21 and 1f1c0c8 package profiles remain selectable for replay.
* Add `ds.imaging.evaluate()`, `.auc()`, `.cox()`, `.concordance()` and `.km()` for
  approved frozen protocols. Add `.meta()` for fixed effects or DerSimonian–Laird
  random effects on log HR or logit AUC/C. Suppressed sites cannot be silently
  omitted. These are meta-analyses of site estimands, not pooled patient metrics.

* Add `ds.imaging.open()` and the study → radiomics plan → check → submit →
  wait → assign API. Preflight reports per-site capability states, effective
  scientific fingerprints and runtime identities. Submission rechecks readiness,
  rejects scientific disagreement and pins the expected effective profile hash.
* `run$wait()` includes validated server publication; `run$status()` and
  `run$result()` always return named per-site results, including a single site.
  The compatibility collection and chained-workflow wrappers use the same
  status/polling contract. Failure and cancellation stop waiting immediately.
* `run$reference()` returns a plain recovery document with public tracking IDs,
  profile name and fingerprints. Status refreshes the sealed runtime identity,
  requires scientific agreement with preflight and rejects runtime changes once
  the sealed identity is known. Recovery verifies both saved fingerprints on
  its first status call and rejects missing or changed identities.
  Reconnect with fresh Resource authorization,
  then use `study$recover(reference)`. An old session symbol cannot recover work.
* `study$reference("images_ref")` and `ds.imaging.reference()` assign opaque
  references for trusted server packages without Python, radiomics or dsHPC.
  No image data, paths, credentials or private bearer is returned to the analyst.
* Support the DSI 1.5 assignment signatures while retaining exact per-site ACKs;
  pass `errors.print` only to versions that support it. Requirements are now
  explicit: R >= 4.2 and DSI >= 1.5. The client does not require Python or dsHPC.
* Reinstate `ds.imaging.radiomics.profile.voxel_firstorder()` with real private
  feature maps, all four voxel controls and explicit PyRadiomics parameter
  mappings. `ds.imaging.reference()` accepts per-site workflow results for server
  consumers; `ds.imaging.maps.summary()` requests a frozen patient-gated ROI
  protocol. Recompute 0.6.1 voxel-labelled outputs: they were scalar extractions.
* Correct documentation: complete-collection reuse, fresh authorization for
  recovery, automatic joins limited to the declared label, no IBSI-conformance
  claim from a profile name. Remove the stale generated pkgdown snapshot; rebuild
  it from this source release before publishing documentation.

## Migration from 0.6.x

Existing `ds.imaging.*` domain entry points remain available. New studies should
use the object API documented in `README.md`. `ds.imaging.radiomics.profile.aerts_signature()` still defaults to historical v1; the new study API defaults
explicitly to `aerts_signature:v2`. Select your intended profile in both cases.
The server now reports published success as `PUBLISHED` with `is_done = TRUE`;
code comparing collection publication to `ACTIVE` must use `PUBLISHED` instead.
A successful status means validation and publication finished, rather than only
that workers stopped. Do not insert generic `ds.hpc.wait()` before imaging
finalization. Save `run$reference()`, not live objects containing connections.

Effective overrides now change the scientific computation in server 0.7.0.
Recompute and review analyses that previously supplied non-default settings;
old results cannot be interpreted as if those settings were applied. Voxel
feature maps are unavailable. Prepared server capabilities are administrator
managed; the analyst API never installs runtimes or downloads model weights.

# dsImagingClient 0.6.0

* Model listings and capabilities expose registered provider/task names,
  readiness and manifest SHA-256 digests. Administrator installation reports
  the manifest digest after every required file has been downloaded and
  verified from a server-owned source recipe.
* Document the offline segmentation contract: LungMask, TotalSegmentator,
  nnU-Net and MONAI require complete administrator-registered bundles; absent
  or changed files fail closed. Analyst requests contain names, never model
  paths. Existing-mask and threshold workflows need no weight bundle.

# dsImagingClient 0.5.0

* `ds.imaging.rt.convert()` admits mapped binary DICOM SEG on the referenced
  source series grid, selected by segment labels or new `segment_numbers`.
  Selected segments form one union mask per sample; separate calls select
  individual segments. Exact patient/study/frame/source associations are
  required and every mapped file is integrity-checked.
* `ds.imaging.rt.dose()` accepts public `roi_labels` paired with `mask_labels`
  from one mapped `mask_asset` or a paired `mask_assets` vector. The complete
  sample-by-ROI table contains minimum, maximum, mean, standard deviation and
  voxel count. Absent labels retain missing-measurement rows; labels are never
  discovered from private masks. `ds.imaging.load_asset()` assigns the table
  under the same patient and disclosure controls as radiomics.
* RTSTRUCT conversion, RTDOSE/RTPLAN summaries, whole-slide tiling and MONAI
  bundle segmentation now submit through the dsImaging DataSHIELD workflows.
  The server requires exact sealed sample/patient mappings; masks, per-ROI
  rows, tile bodies and per-slide counts remain server-side. DICOM conversion
  accepts complete explicitly mapped multi-file series.
* QC thumbnails accept `max_tiles` (default 64, range 1–1024) alongside
  `max_size`. Pseudonymous thumbnails and the local manifest stay server-side;
  `max_images` remains deprecated and ignored.
* `ds.imaging.radiomics.profile.aerts_signature(version = "v2")` selects
  Energy, Compactness2 and original/wavelet-HLH GLRLM GrayLevelNonUniformity.
  The default historical v1 profile remains unchanged and is described as
  Aerts-inspired, using Compactness1 and RunLengthNonUniformity.

# dsImagingClient 0.4.0

* Imaging workflow submissions now return their durable public tracking id
  when immediately available. `ds.imaging.jobs()` retrieves the complete
  imaging-only logical history across every dsHPC cursor while rejecting
  cursor replay, duplicate roots, and non-cardinality-free schemas; `limit` is
  only the server page size. Other valid dsHPC analysis roots are omitted, and
  `all = FALSE` preserves cursors for manual single-server continuation.
  Oversized or missing pages, remote attributes, warnings, and messages are
  rejected or reduced to generic diagnostics at the client boundary.
* `ds.imaging.load_asset()` and `ds.imaging.feature_view()` accept an
  `asset_symbol` created by `dsHPCClient::ds.hpc.load_output()`. The opaque
  reference remains server-side and is passed as an R symbol rather than being
  serialized into the client request.
* Analytical workflows default to shared validated outputs. Legacy
  `visibility` spellings remain source-compatible but cannot alter the server
  publication policy.
* `ds.imaging.workflow.recover()` recreates a lost collection workflow symbol
  from per-server tracking ids after the initialized handle reauthorizes each
  exact collection.

# dsImagingClient 0.3.6

* `ds.imaging.feature_view()` can now request a patient-keyed join with a normal
  server-side clinical table and declare the public target vocabulary, while
  keeping the resulting study behind an opaque capability for dsFlower.
* The bundled LUNG1 acceptance demonstrates the complete clinical-table,
  dsimaging-store, dsHPC radiomics, opaque-view, and patient-DP dsFlower path.
  Its default publish metadata is structural only, its clinical table remains
  separate, and its checked-in evidence contains no patient, asset, path, or
  exact cohort identifiers.

# dsImagingClient 0.3.5

* The LUNG1 demo now separates atomic dataset publication from DataSHIELD
  Resource handoff. It uses the current `dataset publish` and
  `dataset resource-plan` commands, supports secret-free plans for Opal and
  distinct Armadillo nodes, and no longer places store or Opal credentials in
  CLI arguments.

# dsImagingClient 0.3.4

* Imaging Resource initialization is backend-neutral across Opal and
  Armadillo and removes Armadillo's transient `R`/`rds` loader symbols on
  success and rollback. Pre-existing symbols are never overwritten or removed.

# dsImagingClient 0.3.3

* Added `ds.imaging.feature_view()` and its exact cleanup helper so complete
  derived feature assets can be handed to dsFlower as opaque, patient-bound
  session capabilities without exposing a data frame in the workspace.
  Multi-column selections are encoded as one literal transport argument, so
  they remain usable with the server's strict expression boundary.
* The packaged validation demo now publishes atomically and includes the
  mandatory patient identifier used by the current collection contract.

# dsImagingClient 0.3.2

* `ds.imaging.radiomics.segment_and_extract()` now calls the dedicated
  `imagingProcessSegmentAndExtractDS` workflow and forwards `image_asset`.
* Collection lifecycle responses now validate their closed public schema before
  returning server-provided states or asset references.

* Initialization now uses a deterministic protocol-owned temporary resource
  symbol. `ds.imaging.destroy()` also removes that symbol, so cleanup remains
  possible through the documented API even when both automatic removal
  attempts failed.
* Handle and workflow destruction remains retryable when the server cleanup
  succeeded but the client-side workspace removal failed: the server now
  reassigns an opaque tombstone until exact removal is confirmed.
* `ds.imaging.summary()` now reports only handle-scoped dataset metadata and
  catalog availability; it no longer calls the deliberately retired global
  job-listing API.
* Bundled synthetic validation evidence is explicitly labelled as a sanitized
  fixture and contains no dsHPC bearer identifiers or node-local paths.

* Imaging workflows now carry an initialized `handle` (default `"img"`).
  Optional legacy `dataset_id` values are verified against that handle by the
  server.
* Collection radiomics is submitted once through
  `imagingProcessRadiomicsCollectionDS()` and controlled by its opaque symbol;
  discovery, identifiers, fingerprints, and batching remain server-side.
  The server creates dsHPC job identifiers, and collection publication is
  all-or-nothing.
* Asset catalog and loading calls are handle-scoped. Global dataset registry
  listing is retired; initialize an authorized resource with
  `ds.imaging.init()` instead.
* `ds.imaging.destroy()` and workflow lifecycle helpers provide exact per-node
  cleanup acknowledgement and retain uncertain handles for an explicit retry.
* Calls carrying opaque handles or encoded workflow requests suppress DSI
  expression progress and raw remote diagnostics for the transport call, then
  restore the caller's diagnostic options.

# dsImagingClient 0.3.1

* `.ds_safe_aggregate()` no longer swallows per-server failures silently: one
  `warning()` is emitted per failed server at call time, in addition to the
  `ds_errors` attribute consumed by `.ds_first_result()`.
* Documentation: runnable `\donttest` examples added to the key analyst verbs
  (`ds.imaging.init`, `ds.imaging.datasets`, `ds.imaging.metadata`,
  `ds.imaging.validate`, `ds.imaging.radiomics.process_collection`,
  `ds.imaging.radiomics.load_features`, `ds.imaging.catalog`,
  `ds.imaging.jobs`).
