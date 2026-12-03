\name{ds.imaging.maps.summary}
\alias{ds.imaging.maps.summary}
\title{Request an approved voxel-map ROI summary}
\usage{ds.imaging.maps.summary(conns, summary_id, handle = "img")}
\arguments{
\item{conns}{DataSHIELD connections.}
\item{summary_id}{Public administrator-registered summary protocol.}
\item{handle}{Authorized imaging handle.}
}
\value{Gated site means of fixed patient ROI measurements; never maps,
per-patient measurements, counts, paths or voxel arrays.}
\description{Only the administrator can register the roster, map features,
ROI statistics and disclosure gates. Repeated scans are averaged within a
patient before the site mean is computed. Small, missing, constant or dominant
contributions suppress the whole protocol.}
