# test-plots.R -- fct_plots.R had no dedicated tests: every figure was only
# exercised indirectly (does it render without crashing, via the modules
# that call it / the shinytest2 smoke test). These check the figures
# actually encode the right data, not just that they draw something.

test_that("pal_for recycles the Okabe-Ito palette and names it by level", {
  p <- pal_for(c("A", "B"))
  expect_equal(names(p), c("A", "B"))
  expect_equal(unname(p), OKABE_ITO[1:2])
  p9 <- pal_for(letters[1:9])
  expect_length(unique(p9), 9)   # 9 levels, 9 colours in OKABE_ITO: none repeat
})

test_that("plot_category_rate/share plot the data given, keyed by category", {
  tr <- data.frame(display = factor(c("A", "A", "B", "B")), category = factor(c("X", "Y", "X", "Y")),
                   rate = c(1, 2, 3, 4), share = c(10, 90, 40, 60))
  p <- plot_category_rate(tr, "ylab", "title")
  expect_s3_class(p, "ggplot")
  expect_identical(p$data, tr)
  # group is mapped via aes(), not labs(): ggplot2 < 4.0 fills in $labels$group
  # (and every other aes-derived label) as soon as the plot object is built,
  # but ggplot2 >= 4.0 only does so once the plot is actually rendered
  # (ggplot_build()), so $labels$group is NULL on a freshly-constructed plot
  # there. The mapping itself (p$mapping$group) is a quosure on both versions,
  # so check that directly instead of relying on $labels' version-dependent
  # timing.
  expect_equal(rlang::as_label(p$mapping$group), "category")
  expect_equal(p$labels$y, "ylab")
  expect_equal(p$labels$title, "title")

  ps <- plot_category_share(tr, "share title")
  expect_identical(ps$data, tr)
  expect_equal(ps$labels$y, wrap_y("% of category matches"))  # label now wrapped to 2 lines to fix in-app title/axis overlap (see fct_plots.R wrap_y())
  expect_equal(ps$labels$title, "share title")
})

test_that("plot_keyness fades bars below the significance threshold, orders by G2, and handles no rows", {
  ks <- data.frame(feature = c("a", "b", "c"), G2 = c(20, -20, 2),
                   direction = c("Over-used in target", "Over-used in reference", "Over-used in target"))
  p <- plot_keyness(ks, n = 10, threshold = 15.13)
  expect_equal(as.character(p$data$feature), c("a", "c", "b"))
  expect_equal(p$data$significant, c(TRUE, FALSE, TRUE))
  expect_null(plot_keyness(data.frame(feature = character(0), G2 = numeric(0), direction = character(0))))
})

test_that("plot_keyness caps how many bars are shown on each side (n)", {
  # compute_keyness() always returns rows sorted by -G2 already; plot_keyness
  # itself does not re-sort "pos", so the input here is pre-sorted to match
  # that real precondition.
  ks <- data.frame(feature = paste0("w", 10:1), G2 = 10:1, direction = "Over-used in target")
  p <- plot_keyness(ks, n = 3, threshold = 0)
  expect_equal(nrow(p$data), 3)
  expect_equal(as.character(p$data$feature), c("w10", "w9", "w8"))
})

test_that("plot_collocates ranks by the chosen measure and keeps only the top n", {
  co <- data.frame(collocate = letters[1:5], O = 1:5, LL = c(5, 1, 4, 2, 3), MI = c(1, 2, 3, 4, 5))
  attr(co, "settings") <- list(node = "x", span_left = 5, span_right = 5)
  p_ll <- plot_collocates(co, n = 3, measure = "LL")
  expect_equal(as.character(p_ll$data$collocate), c("a", "c", "e"))        # top 3 by LL
  p_mi <- plot_collocates(co, n = 3, measure = "MI")
  expect_equal(as.character(p_mi$data$collocate), c("e", "d", "c"))        # top 3 by MI
  expect_null(plot_collocates(co[0, ], measure = "LL"))
})

test_that("plot_dispersion keeps every document (even with no hits) and reverses the display order", {
  k <- data.frame(document = c("B", "A"), relative_position = c(0.2, 0.8))
  attr(k, "documents") <- c("A", "B", "C")   # C has no hits but should still get a row on the axis
  p <- plot_dispersion(k)
  expect_equal(levels(p$data$document), c("C", "B", "A"))
})

test_that("plot_overview keeps the document order given and plots word counts", {
  ov <- data.frame(document = c("Y", "X"), words = c(10, 20))
  p <- plot_overview(ov)
  expect_equal(levels(p$data$document), c("Y", "X"))
  expect_equal(p$labels$y, "Words")
  expect_equal(p$labels$title, "Corpus size by policy")
})
