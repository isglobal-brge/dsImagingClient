# Precompute the analyst articles

Run `precompute.R` from this checkout with R 4.3.3 and a private library containing
the four matching packages, dsBase/dsBaseClient 6.3.5, DSI, DSLite, knitr, withr and
processx. Manager setup requires the prepared radiomics Python and the dsImaging
manager 0.4.0 source and dependencies.

Set `DOCS_SERVER_SOURCE`, `DOCS_MANAGER_SOURCE`, `DOCS_HPC_CLIENT_SOURCE` and
`DOCS_HARNESS` to local checkouts. The harness must contain the hash-pinned
`fixtures/download_samples.py`, manifest and `admin/prepare-store.py`. They are
read/imported by path with bytecode disabled, never modified. The downloader
verifies twelve archives for six distinct public patients. Optional
`DOCS_SAMPLE_CACHE` is a colon-separated list of read-only existing cache roots;
missing data download only to your output directory. Review the source licences
linked in the first-look article before downloading.

```sh
export DOCS_BACKEND=dslite
export DSIMAGING_TEST_PYTHON=/opt/radiomics/bin/python
export PYTHONDONTWRITEBYTECODE=1
export ITK_GLOBAL_DEFAULT_NUMBER_OF_THREADS=2
timeout 900 Rscript tools/articles/precompute.R /private/fresh-article-run
```

This single entry point prepares released filesystem collections through the
manager, creates strict DSLite services with installed DESCRIPTION allowlists,
logs in and knits every `.Rmd.orig` to `.Rmd`. Manager/service setup is separate
from shown analyst code. No synthetic patients, invented outcomes, duplicated
privacy units or lowered gates are used. The clinical table contains only the
public patient key and source collection. LCTSC references union both reviewed
lung ROIs; other masks retain their original definitions.

Only the signed local scheduler transport is simulated. Actual installed runners,
DSI calls and dsBase gates execute; this does not establish hardware confidentiality
or live Opal/Armadillo deployment. The foundation article records an actual
unprepared-capability refusal and labels its unexecuted continuation. No embedding
values or model-performance claims are fabricated.

For actual prepared Opal sites, set `DOCS_BACKEND=opal` and `DOCS_OPAL_LOGINS` to a
private CSV with standard DSI login columns (`server`, `url`, `user`, `password`,
`table`, `driver`, and any required resource selection). Install DSOpal and use
`OpalDriver`, stable site names `site_a`/`site_b`, and clinical
tables with unique `patient_id`. Set `DOCS_IMAGE_RESOURCE` to the public fully
qualified Resource name (for example `imaging.images`); the default is `images`.
The builder substitutes that literal into both executed and shown code before
knitting, never into captured output. Sites need the same sample allocation and
capabilities for comparable outputs. No fixture preparation occurs in this mode.
Keep the CSV out of Git. Recovery reuses the supplied login table.

`run-evidence.json` records actual versions, backend, elapsed time and articles.
The output directory holds private stores, credentials and execution state: never
commit it. Articles contain only client-visible output of shown code. Expected
scientific refusals are retained; unexpected errors stop the build. Re-run in a
fresh directory, then build pkgdown locally. Pkgdown reads precomputed Markdown
fences and performs no server login.

To reuse an already prepared, private public-sample store without reconversion,
set `DOCS_PUBLIC_STORE` to its directory containing `registration.json`. Each run
still creates fresh DSLite state, revalidates the released Resources and executes
the analyst code. This option is only for the identical pinned fixture.
