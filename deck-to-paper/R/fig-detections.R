by_region <- tapply(sites$rate, sites$region, mean)[c("North", "Central", "South", "Coast")]
par(mar = c(4, 6, 1, 1), family = "sans")
barplot(100 * by_region, horiz = TRUE, las = 1, col = "#00673E", border = NA,
  xlab = "Samples with a detection (%)")
