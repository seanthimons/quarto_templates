tbl <- aggregate(cbind(samples, detects) ~ region, data = sites, FUN = sum)
tbl$rate <- sprintf("%.0f%%", 100 * tbl$detects / tbl$samples)
knitr::kable(tbl, col.names = c("Region", "Samples", "Detections", "Detection rate"))
