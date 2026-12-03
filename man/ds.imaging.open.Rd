\name{ds.imaging.open}
\alias{ds.imaging.open}
\title{Open an authorized imaging study}
\usage{
ds.imaging.open(conns, resource, symbol = NULL)
}
\arguments{
\item{conns}{Named DSI connections, or one DSI connection.}
\item{resource}{Platform Resource name; never a source file or storage URL.}
\item{symbol}{Optional visible server symbol for the new imaging handle.}
}
\value{A \code{dsimaging_study} exposing the methods described below.}
\description{
Open and inspect imaging resources independently of compute capabilities, then
check, submit, wait for and assign approved radiomics workflows. All feature
rows remain on the servers.
}
\details{
\code{study$metadata()} and \code{study$assets()} query authorized public metadata.
\code{study$reference(symbol, asset = "images")} assigns a reference for a trusted
server consumer without Python or compute work. \code{study$close()} revokes the
handle and its dependent references.

\code{study$radiomics(masks = NULL, profile = "aerts_signature:v2", settings = list(),
segmenter = NULL, batch_size = 10L)} creates a plan. Supply exactly one of an
existing mask asset name or a \code{ds.imaging.segmenter.*()} specification.
Profiles accept a registered name, the shorthand \code{"aerts_signature:v2"},
or a profile constructor. Supported overrides are \code{bin_width},
\code{force2D}, \code{normalize}, \code{resampled_spacing},
\code{feature_classes}, \code{image_types} and \code{selected_features}.
Servers validate settings and freeze the effective administrator profile.

\code{plan$check()} returns readiness, scientific and runtime agreement, and a
per-site data frame with configured/installed/validated/enabled/model-ready
states, safe reason codes and public fingerprints. \code{plan$submit(symbol = NULL)}
repeats preflight and refuses missing readiness or different effective scientific
settings. Different runtime identities are visible and do not by themselves
prevent submission. The scientific fingerprint is checked again by the server
against the snapshot used for submission.

\code{run$status()} and \code{run$result()} return a named list for every site,
including a single-site study. They expose only coarse state, completion,
public tracking IDs, published asset IDs and sealed scientific/runtime
fingerprints when known. \code{run$wait(timeout = 240,
poll_interval = 1)} includes validated server publication and returns the run
invisibly on success. Failure, cancellation or timeout raises an error; timeout
does not cancel the servers. \code{run$assign(symbol, columns = NULL,
include_metadata = FALSE, syntactic_names = FALSE)} assigns published features
inside each server. The optional automatic metadata join adds only the
manifest-declared label. No feature rows are returned.

Save only \code{run$reference()}, a plain versioned list of public tracking IDs,
profile name and per-site scientific/runtime fingerprints. Status supplies the
sealed workflow identity when available; the first reference queries status to
replace the preflight runtime identity. Scientific identity must match preflight,
and a sealed runtime identity may not change across subsequent status calls.
Recovery verifies both saved fingerprints on its first status call and fails
if either is missing or different. Save a recovery reference after the server
provides its sealed fingerprints.
Live study, plan and
run methods retain authenticated connections and must not be used as recovery
files. After a fresh login, open the authorized Resource and call
\code{study$recover(reference)}. Tracking IDs grant no authorization and an old
session symbol cannot recover a workflow. Site names must match the saved names.
}
\examples{
\dontrun{
study <- ds.imaging.open(conns, resource = "images")
plan <- study$radiomics(masks = "masks", profile = "aerts_signature:v2",
                        settings = list(bin_width = 25))
plan$check()
run <- plan$submit()
saveRDS(run$reference(), "radiomics-run.rds")
run$wait(timeout = 240)
run$assign("features")
}
}
