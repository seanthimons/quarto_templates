# Shared data for slides.qmd and paper.qmd: both run this file in their setup chunk.
# Replace the simulated data with the project's own loading code.
set.seed(533)
sites <- data.frame(
  site = sprintf("S%02d", 1:40),
  region = rep(c("North", "Central", "South", "Coast"), each = 10),
  samples = rpois(40, 12)
)
sites$detects <- rbinom(40, sites$samples, prob = rep(c(.15, .25, .35, .45), each = 10))
sites$rate <- sites$detects / sites$samples

n_sites <- nrow(sites)
n_samples <- sum(sites$samples)
detect_rate <- sprintf("%.0f%%", 100 * sum(sites$detects) / n_samples)
