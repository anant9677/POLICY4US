mk_hits <- function(n) data.frame(hit_id = paste0("h", seq_len(n)), category = "C", doc_id = "d",
                                  display = "D", sent_key = paste0("d#", seq_len(n)),
                                  sentence = paste("s", seq_len(n)), match = "s",
                                  start = 1L, stringsAsFactors = FALSE)

test_that("samples are reproducible from the seed and capped at the population", {
  h <- mk_hits(200)
  s1 <- sample_hits(h, 20, 42, "Dictionary"); s2 <- sample_hits(h, 20, 42, "Dictionary")
  s3 <- sample_hits(h, 20, 43, "Dictionary")
  expect_identical(s1$hit_id, s2$hit_id)
  expect_false(identical(s1$hit_id, s3$hit_id))
  expect_equal(nrow(s1), 20)
  expect_true(all(s1$seed == 42L) && all(s1$coder1 == ""))
  expect_equal(nrow(sample_hits(mk_hits(5), 50, 1, "Modality")), 5)
  expect_error(sample_hits(mk_hits(3)[0, ], 5, 1, "Dictionary"), "no hits")
  expect_named(s1, names(empty_validation()))
})

test_that("sample_hits records a dictionary version id when the caller supplies one", {
  s <- sample_hits(mk_hits(5), 5, 1, "Dictionary", dict_version = "abc123")
  expect_true(all(s$dict_version == "abc123"))
  s2 <- sample_hits(mk_hits(5), 5, 1, "Dictionary")
  expect_true(all(is.na(s2$dict_version)))
})

test_that("precision_table flags a category whose dict_version no longer matches", {
  v <- sample_hits(mk_hits(4), 4, 1, "Dictionary", dict_version = "old_hash")
  v$coder1 <- "Relevant"
  p_same  <- precision_table(v, current_hashes = list(Dictionary = "old_hash"))
  p_diff  <- precision_table(v, current_hashes = list(Dictionary = "new_hash"))
  p_none  <- precision_table(v)
  expect_false(p_same$stale)
  expect_true(p_diff$stale)
  expect_true(is.na(p_none$stale))
})

test_that("codes are normalised", {
  expect_equal(normalise_code(c("R", "relevant", "1", "Yes", "N", "not relevant", "0", "maybe", NA)),
               c(rep("Relevant", 4), rep("Not relevant", 3), "", ""))
})

test_that("Wilson interval equals prop.test without continuity correction", {
  for (x in list(c(40, 50), c(0, 20), c(20, 20), c(7, 30))) {
    ours <- wilson_ci(x[1], x[2])
    ref <- suppressWarnings(stats::prop.test(x[1], x[2], correct = FALSE)$conf.int)
    expect_equal(unname(ours), as.numeric(ref), tolerance = 1e-9)
  }
  expect_true(all(is.na(wilson_ci(0, 0))))
})

test_that("precision table counts coded and relevant hits", {
  v <- sample_hits(mk_hits(10), 10, 1, "Dictionary")
  v$coder1 <- c(rep("Relevant", 8), "Not relevant", "")
  p <- precision_table(v, list(`Dictionary::C` = 123))
  expect_equal(p$coded, 9L); expect_equal(p$relevant, 8L)
  expect_equal(p$precision, round(8 / 9, 3))
  expect_equal(p$total_hits, 123L)
  expect_null(precision_table(empty_validation()))
})

test_that("Cohen's kappa and Krippendorff's alpha match the irr package", {
  skip_if_not_installed("irr")
  set.seed(7)
  a <- sample(CODES, 60, TRUE, prob = c(0.7, 0.3))
  b <- ifelse(runif(60) < 0.8, a, sample(CODES, 60, TRUE))
  k <- cohen_kappa(a, b)
  expect_equal(k[["kappa"]], irr::kappa2(cbind(a, b))$value, tolerance = 1e-9)
  expect_equal(k[["agreement"]], mean(a == b))
  ka <- irr::kripp.alpha(rbind(as.integer(factor(a, CODES)), as.integer(factor(b, CODES))), method = "nominal")$value
  expect_equal(kripp_alpha_nominal(a, b), ka, tolerance = 1e-9)
})

test_that("reliability edge cases: perfect agreement, single category, blanks ignored", {
  a <- c("Relevant", "Not relevant", "Relevant", "")
  b <- c("Relevant", "Not relevant", "Relevant", "Relevant")
  expect_equal(cohen_kappa(a, b)[["kappa"]], 1)
  expect_equal(cohen_kappa(a, b)[["n"]], 3)
  expect_equal(kripp_alpha_nominal(a, b), 1)
  expect_true(is.na(cohen_kappa(rep("Relevant", 3), rep("Relevant", 3))[["kappa"]]))
  expect_true(is.na(kripp_alpha_nominal(rep("Relevant", 3), rep("Relevant", 3))))
})

test_that("blind sheet excludes coder-1 codes and coder-2 import merges by hit_id", {
  v <- sample_hits(mk_hits(4), 4, 1, "Dictionary")
  v$coder1 <- c("Relevant", "Relevant", "Not relevant", "Relevant")
  sheet <- coder2_sheet(v)
  expect_false(any(c("coder1", "coder2") %in% names(sheet)))
  sheet$code <- c("R", "N", "n", "")
  f <- tempfile(fileext = ".csv"); utils::write.csv(sheet, f, row.names = FALSE)
  v2 <- import_coder2(v, f)
  expect_equal(v2$coder2, c("Relevant", "Not relevant", "Not relevant", ""))
  expect_equal(attr(v2, "matched"), 3L)
  ag <- agreement_table(v2)
  expect_equal(ag$units[ag$list == "All"], 3L)
  bad <- tempfile(fileext = ".csv"); utils::write.csv(data.frame(x = 1), bad, row.names = FALSE)
  expect_error(import_coder2(v, bad), "hit_id")
})
