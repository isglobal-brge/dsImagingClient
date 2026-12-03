\name{ds.imaging.foundation_model}
\alias{ds.imaging.foundation_model}
\title{Frozen CT foundation-model features and risk}
\usage{ds.imaging.foundation_model(conns, handle = "img", image_asset = "images",
  profile = "pai_ct_research_sitk_v1", alias = NULL, symbol = NULL)}
\arguments{
\item{conns}{DataSHIELD connections.}
\item{handle}{Initialized imaging handle.}
\item{image_asset}{Admitted native CT image asset.}
\item{profile}{Immutable profile: pai_ct_research_sitk_v1 (default),
pai_ct_historical_a21, pai_ct_current_1f1c0c8, or the explicitly synthetic
pai_ct_synthetic_v1. The new research profile requires an updated server and
re-prepared foundation capability.}
\item{alias}{Optional server-side asset alias.}
\item{symbol}{Optional server-side workflow symbol.}}
\value{Opaque workflow handles; no images, embeddings or individual risk scores.}
\description{Submits site-local preprocessing, frozen 4096-feature extraction and
the frozen logistic head. Research SimpleITK preprocessing targets the released
features; both package API transforms remain explicit alternatives. The synthetic profile
is only a test stand-in and has no clinical validity.}
