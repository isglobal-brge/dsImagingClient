\name{ds.imaging.evaluate}
\alias{ds.imaging.evaluate}
\alias{ds.imaging.auc}
\alias{ds.imaging.cox}
\alias{ds.imaging.concordance}
\alias{ds.imaging.km}
\title{Request a frozen per-site imaging evaluation}
\usage{
ds.imaging.evaluate(conns, evaluation_id, metric = "auc", handle = "img")
ds.imaging.auc(conns, evaluation_id, handle = "img")
ds.imaging.cox(conns, evaluation_id, type = c("group", "score"), handle = "img")
ds.imaging.concordance(conns, evaluation_id, handle = "img")
ds.imaging.km(conns, evaluation_id, handle = "img")
}
\arguments{
\item{conns}{DataSHIELD connections.}
\item{evaluation_id}{Public administrator-approved evaluation identifier.}
\item{metric}{\code{"auc"}, \code{"cox_score"}, \code{"cox_group"}, \code{"c"}, or \code{"km"}.}
\item{handle}{Initialized imaging handle.}
\item{type}{Cox HR per one unit of frozen risk (score) or high versus low risk at the frozen threshold (group).}
}
\value{Named list of site aggregates, retaining suppressed sites.}
\description{Select a registered protocol and metric; only administrators freeze the roster, outcomes, score, threshold and time grid. Patient-level outcomes, predictions and event times never leave the site.}
\details{AUC uses DeLong SE and half credit for score ties. Harrell C uses infinitesimal-jackknife SE, higher scores meaning shorter survival. Cox uses Efron ties and reports SE on the log-HR scale. KM provides only rounded survival at fixed times after interval and risk-group gates. These are site-specific estimates. See the server package EVALUATION.md for the precise contract.}
\seealso{\code{\link{ds.imaging.meta}}}
