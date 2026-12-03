\name{ds.imaging.meta}
\alias{ds.imaging.meta}
\title{Meta-analyse approved site-specific imaging estimates}
\usage{ds.imaging.meta(results, method = c("fixed", "random"))}
\arguments{
\item{results}{Named list of approved site estimates from an imaging evaluation helper.}
\item{method}{Inverse-variance fixed effects, or DerSimonian--Laird random effects.}
}
\value{Meta-analytic estimate, Wald interval, analysis-scale SE, between-site variance, Q, I-squared as a proportion, and normalized site weights.}
\description{Combine Cox estimates on the log-HR scale, or AUC/Harrell C estimates on the logit scale with delta-method SE. Every site must have a finite nondegenerate approved estimate for the same frozen estimand. Suppressed sites are never silently omitted.}
\details{At least two independent sites are required. The caller must ensure independence; private patient rosters are not sent to the client. AUC/C values equal to zero or one and zero standard errors cannot be combined. Wald intervals use the normal distribution; the random-effects estimate uses the DerSimonian--Laird moment variance, not REML or Hartung--Knapp inference. With few sites, heterogeneity estimation is imprecise. The result is a synthesis of site-specific estimands and is not pooled patient-level AUC, C, Cox regression or KM.}
\seealso{\code{\link{ds.imaging.evaluate}}}
