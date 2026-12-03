`ibsi-digital-benchmarks.csv` is public reference data for the native 3D profile
`ibsi_digital_phantom_v1`. Its 101 distinct PyRadiomics output names map to the
IBSI digital phantom's statistics, morphology and 3D texture references. It
contains no observed subject measurements. References and definitions are
attributed to Alex Zwanenburg and the IBSI contributors, whose
[versioned manual v10](https://github.com/theibsi/ibsi-doc/blob/b952e71e9d40569e8a9ff3c740bc389c04dd6c28/docs/03_Image_features.rst)
is CC BY 4.0. Values were checked against the
[official reference workbook](https://ibsi.radiomics.hevs.ch/assets/IBSI-1-submission-table.xlsx),
SHA-256 `3af20577b580f2161bd546e147338ff226abb1676488e2906f2ce908b7985710`.

`tolerance` is the published acceptance margin, not a confidence interval.
`decimal_places` reproduces the workbook's comparison precision: truncate
reference-minus-result toward zero at this decimal place, take the absolute
value, then compare with the tolerance. A zero tolerance does not imply equality
of unrounded floating-point values. The `comparison` column records that rule.

Only identity mappings to native outputs are included. Transformed excess
kurtosis, duplicate algebraic identities, deprecated shape outputs, other
aggregation modes and unavailable features are covered separately by the
administrator's full technical control. The bundled CSV includes the observed
native LeastAxisLength mismatch; it does not assert that every listed native
feature conforms. One synthetic image is one observation for dsBase gates.
