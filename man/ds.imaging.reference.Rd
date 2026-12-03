\name{ds.imaging.reference}
\alias{ds.imaging.reference}
\title{Assign an image reference for another server-side package}
\usage{
ds.imaging.reference(conns, symbol = "images_ref", asset = "images", handle = "img")
}
\arguments{
\item{conns}{Named DSI connections, or one DSI connection.}
\item{symbol}{Target server symbol for the image reference.}
\item{asset}{Source asset name, opaque derived asset ID, or named site IDs /
workflow status results, including voxel map assets.}
\item{handle}{Initialized imaging handle symbol.}
}
\value{Invisibly TRUE; no image bytes or reference bearer are returned.}
\description{
Assigns an opaque, session-bound reference without Python or compute work.
An approved server method can consume the symbol through the dsImaging
version-1 reference contract. Images, source routes, patient mappings and
credentials stay at the site. The consumer must apply its own disclosure
controls. Destroying the imaging handle revokes its references.
}
