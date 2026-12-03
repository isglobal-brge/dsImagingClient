\name{ds.imaging.foundation_model}
\alias{ds.imaging.foundation_model}
\title{Frozen CT foundation-model features and risk}
\usage{ds.imaging.foundation_model(conns, handle = "img", image_asset = "images",
  profile = "pai_ct_historical_a21", alias = NULL, symbol = NULL)}
\arguments{
\item{conns}{DataSHIELD connections.}
\item{handle}{Initialized imaging handle.}
\item{image_asset}{Admitted native CT image asset.}
\item{profile}{Immutable profile: pai_ct_historical_a21 (default),
pai_ct_current_1f1c0c8, or the explicitly synthetic pai_ct_synthetic_v1.}
\item{alias}{Optional server-side asset alias.}
\item{symbol}{Optional server-side workflow symbol.}}
\value{Opaque workflow handles; no images, embeddings or individual risk scores.}
\description{Submits site-local preprocessing, frozen 4096-feature extraction and
the frozen logistic head. Historical a21 preprocessing is the replication default;
current upstream preprocessing is an explicit alternative. The synthetic profile
is only a test stand-in and has no clinical validity.}
