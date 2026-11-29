TEST_DICT <- "Nature: sustainab*, green, carrying capacity, climate, emission*, waste\nGrowth: arrival*, growth, foreign exchange, earnings"

setup_corpus <- function(dict = TEST_DICT) {
  docs <- make_test_docs()
  th <- parse_category_text(dict, allow_empty = TRUE)
  lx <- parse_category_text(DEFAULT_LEXICON)
  corp <- build_corpus(docs)
  toks <- word_tokens(corp)
  s <- tag_sentences(split_sentences(docs), th, lx)
  list(docs = docs, th = th, lx = lx, corp = corp, toks = toks, s = s)
}

test_that("sentences are split per paragraph with unique keys", {
  k <- setup_corpus()
  expect_equal(nrow(k$s), 17)
  expect_false(anyDuplicated(k$s$sent_key) > 0)
})

test_that("tagging works with and without a dictionary", {
  k <- setup_corpus()
  expect_true(all(c("th_Nature", "th_Growth", "md_Volition/prediction") %in% names(k$s)))
  k0 <- setup_corpus(DEFAULT_THEMES)
  expect_false(any(startsWith(names(k0$s), "th_")))
  expect_null(theme_trends(k0$s, k0$docs, k0$toks))
  expect_null(term_table(k0$s, k0$docs, k0$th))
})

test_that("category rates = count / words x base, shares sum to 100", {
  k <- setup_corpus()
  tr <- theme_trends(k$s, k$docs, k$toks)
  w <- quanteda::ntoken(k$toks)
  expect_equal(tr$rate, round(tr$count / as.numeric(w[tr$doc_id]) * 1e4, 2))
  sh <- tapply(tr$share, tr$doc_id, sum)
  expect_true(all(abs(sh - 100) < 0.5))
  mp <- modality_profile(k$s, k$docs, k$toks)
  expect_equal(mp$rate, round(mp$count / as.numeric(w[mp$doc_id]) * 1e3, 2))
  expect_equal(levels(tr$display), k$docs$display)
})

test_that("modal counts: month May is not counted", {
  k <- setup_corpus()
  s82 <- k$s[k$s$doc_id == "policy_1982", ]
  expect_equal(sum(s82$`md_Permission/possibility/ability`), 1)   # 'may expand' only
})

test_that("frequency list normalises per 10,000 words with range", {
  k <- setup_corpus()
  fl <- frequency_list(k$toks, k$docs, remove_stopwords = TRUE, n = 20)
  w <- quanteda::ntoken(k$toks)
  i <- which(fl$term == "tourism")
  expect_equal(fl$total[i], 6L)
  expect_equal(fl$per10k_corpus[i], round(6 / sum(w) * 1e4, 2))
  expect_equal(fl$range[i], 3L)
  expect_false("the" %in% fl$term)
})

test_that("Rayson & Garside log-likelihood matches a hand calculation", {
  # a=10, b=5, c=d=1000: E1=E2=7.5; G2 = 2*(10*ln(10/7.5) + 5*ln(5/7.5))
  expect_equal(rayson_ll(10, 5, 1000, 1000), 2 * (10 * log(10 / 7.5) + 5 * log(5 / 7.5)))
  expect_equal(round(rayson_ll(10, 5, 1000, 1000), 3), 1.699)
  expect_equal(rayson_ll(0, 4, 100, 100), 2 * (4 * log(4 / 2)))     # zero cell handled
})

test_that("keyness uses the Rayson & Garside two-cell G2 (UCREL calculator), not the 4-cell variant", {
  txt <- c(t = "green green green tourism policy plan plan",
           r = "growth growth arrivals tourism policy policy plan")
  toks <- quanteda::tokens(txt)
  ours <- compute_keyness(toks, "t", "r", min_count = 1, remove_stopwords = FALSE)
  c_ <- 7; d_ <- 7
  g <- ours[ours$feature == "green", ]
  expect_equal(abs(g$G2), round(rayson_ll(3, 0, c_, d_), 2))
  # quanteda's "lr" is the full 4-cell G2 (Dunning 1993); check that we understand the difference
  m <- quanteda::dfm(toks)
  q <- as.data.frame(quanteda.textstats::textstat_keyness(m, target = "t", measure = "lr", correction = "none"))
  o <- c(3, 0, 4, 7); n <- 14
  e <- c(3 * 7 / n, 3 * 7 / n, 11 * 7 / n, 11 * 7 / n)
  full <- 2 * sum(ifelse(o > 0, o * log(o / e), 0))
  expect_equal(q$G2[q$feature == "green"], full, tolerance = 1e-6)
  # same direction and same ranking of the strongest keyword
  expect_equal(ours$feature[1], q$feature[1])
})

test_that("keyness validates input and reports direction, log ratio and sizes", {
  k <- setup_corpus()
  expect_error(compute_keyness(k$toks, character(0)), "target")
  expect_error(compute_keyness(k$toks, "ntp_2022", "ntp_2022"), "both")
  expect_error(compute_keyness(k$toks["ntp_2022"], "ntp_2022"), "reference")
  expect_error(compute_keyness(k$toks, "ntp_2022", min_count = 999), "minimum")
  ks <- compute_keyness(k$toks, "ntp_2022", min_count = 1)
  expect_true(all(sign(ks$G2[ks$G2 != 0]) == sign(ks$log_ratio[ks$G2 != 0])))
  expect_equal(ks$direction[ks$feature == "arrivals"], "Over-used in reference")
  expect_false("the" %in% ks$feature)
  sz <- attr(ks, "sizes")
  expect_equal(sz[["target"]], as.integer(quanteda::ntoken(k$toks)[["ntp_2022"]]))
  expect_equal(ks$p, signif(stats::pchisq(abs(ks$G2), 1, lower.tail = FALSE), 3), tolerance = 0.01)
})

test_that("collocates: O, E, MI, t-score and LL match hand calculation", {
  toks <- quanteda::tokens(c(d1 = "x a node b x x", d2 = "a node c c c c"))
  co <- compute_collocates(toks, "node", 1, 1, min_freq = 1, remove_stopwords = FALSE)
  # N = 12, f_node = 2, span = 2, windows: (a,b) and (a,c) -> W = 4
  a <- co[co$collocate == "a", ]
  expect_equal(a$O, 2L)
  expect_equal(a$freq_corpus, 2L)
  E <- 2 * 2 * 2 / 12
  expect_equal(a$E, round(E, 3))
  expect_equal(a$MI, round(log2(2 / E), 3))
  expect_equal(a$t_score, round((2 - E) / sqrt(2), 3))
  # 2x2: o11=2, o12=2, o21=0, o22=8
  o <- c(2, 2, 0, 8); e <- c(4 * 2 / 12, 4 * 10 / 12, 8 * 2 / 12, 8 * 10 / 12)
  ll <- 2 * sum(ifelse(o > 0, o * log(o / e), 0))
  expect_equal(a$LL, round(ll, 2))
  expect_equal(attr(co, "settings")$f_node, 2L)
  expect_error(compute_collocates(toks, "two words"), "one node word")
  expect_error(compute_collocates(toks, "zzz"), "does not occur")
})

test_that("collocate windows stay inside documents and respect the span", {
  toks <- quanteda::tokens(c(d1 = "node a b c", d2 = "z y node"))
  co <- compute_collocates(toks, "node", 2, 0, min_freq = 1, remove_stopwords = FALSE)
  expect_setequal(co$collocate, c("z", "y"))           # left only; nothing from d1's right
  co2 <- compute_collocates(toks, "nod*", 0, 1, min_freq = 1, remove_stopwords = FALSE)
  expect_equal(co2$collocate, "a")
})

test_that("concordance finds phrases, filters, gives relative positions", {
  k <- setup_corpus()
  kw <- run_kwic(k$corp, "carrying capacity, arrival*", 5)
  expect_equal(nrow(kw), 4)
  expect_true(all(kw$relative_position > 0 & kw$relative_position <= 1))
  kw2 <- run_kwic(k$corp, "arrival*", 5, doc_ids = "policy_1982")
  expect_equal(unique(kw2$document), "policy 1982")
  expect_equal(nrow(run_kwic(k$corp, "zzzz")), 0)
  expect_error(run_kwic(k$corp, " , "), "Enter")
})

test_that("overview reports words, sentences, mean sentence length", {
  k <- setup_corpus()
  ov <- corpus_overview(k$docs, k$toks, k$s)
  expect_equal(ov$sentences, c(5L, 5L, 7L))
  expect_false("type_token_ratio" %in% names(ov))
})

test_that("all plots build without error", {
  k <- setup_corpus()
  tr <- theme_trends(k$s, k$docs, k$toks)
  mp <- modality_profile(k$s, k$docs, k$toks)
  ks <- compute_keyness(k$toks, "ntp_2022", min_count = 1)
  co <- compute_collocates(k$toks, "will", min_freq = 1, remove_stopwords = FALSE)
  kw <- run_kwic(k$corp, "will")
  ov <- corpus_overview(k$docs, k$toks, k$s)
  for (g in list(plot_theme_trends(tr), plot_theme_share(tr), plot_modality_rate(mp),
                 plot_modality_share(mp), plot_keyness(ks, threshold = 3.84),
                 plot_collocates(co, 10, "MI"), plot_dispersion(kw), plot_overview(ov))) {
    expect_s3_class(g, "ggplot")
    expect_no_error(ggplot2::ggplot_build(g))
  }
})
