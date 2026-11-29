# fct_analysis.R ---------------------------------------------------------------
# Corpus building and the analyses. Every method here is an established
# corpus-linguistic / content-analytic procedure (see README "Methods & references"):
#   frequency lists (normalised per 10,000 words)
#   keyness: log-likelihood G2 (Dunning 1993; Rayson & Garside 2000) + Log Ratio (Hardie 2014)
#   collocation: window-based MI (Church & Hanks 1990), LL (Dunning 1993), t-score (Church et al. 1991)
#   concordance (KWIC) and dispersion
#   dictionary-based content analysis (researcher's dictionary; Krippendorff 2004)
#   modal verb frequencies by Biber et al. (1999) classes, per 1,000 words

#' quanteda corpus from the (ordered) docs table
build_corpus <- function(docs) {
  stopifnot(nrow(docs) > 0)
  df <- data.frame(doc_id = docs$doc_id, text = docs$text, label = docs$label,
                   year = docs$year, display = docs$display, stringsAsFactors = FALSE)
  quanteda::corpus(df, docid_field = "doc_id", text_field = "text")
}

#' Word tokens (no punctuation/numbers/symbols/URLs), lower-cased
word_tokens <- function(corp) {
  toks <- quanteda::tokens(corp, remove_punct = TRUE, remove_symbols = TRUE,
                           remove_numbers = TRUE, remove_url = TRUE)
  quanteda::tokens_tolower(toks)
}

#' Split documents into sentences (paragraph breaks are hard boundaries;
#' ICU sentence-boundary rules inside paragraphs)
split_sentences <- function(docs) {
  rows <- lapply(seq_len(nrow(docs)), function(i) {
    paras <- strsplit(docs$text[i], "\n\\s*\n", perl = TRUE)[[1]]
    s <- unlist(lapply(paras, function(p) {
      p <- gsub("\\s+", " ", p)
      stringi::stri_split_boundaries(p, type = "sentence")[[1]]
    }), use.names = FALSE)
    s <- trimws(s)
    s <- s[nzchar(s)]
    if (!length(s)) return(NULL)
    data.frame(doc_id = docs$doc_id[i], display = docs$display[i], year = docs$year[i],
               sent_no = seq_along(s), sentence = s, stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  if (is.null(out)) {
    out <- data.frame(doc_id = character(0), display = character(0), year = integer(0),
                      sent_no = integer(0), sentence = character(0))
  }
  out$sent_key <- paste0(out$doc_id, "#", out$sent_no)
  out$n_words  <- stringi::stri_count_words(out$sentence)
  out
}

#' Tag every sentence with dictionary-category counts (th_*) and modal-class
#' counts (md_*). Plain counting: no priority, no masking, no inference.
tag_sentences <- function(sent, themes, lexicon) {
  add <- function(sent, cats, prefix) {
    if (!length(cats)) return(sent)
    m <- count_categories(sent$sentence, cats, mask = FALSE)
    colnames(m) <- paste0(prefix, colnames(m))
    cbind(sent, as.data.frame(m, check.names = FALSE))
  }
  add(add(sent, themes, "th_"), lexicon, "md_")
}

#' Per-document overview
corpus_overview <- function(docs, toks, sent) {
  n_tok <- quanteda::ntoken(toks)[docs$doc_id]
  n_typ <- quanteda::ntype(toks)[docs$doc_id]
  n_sen <- as.integer(table(factor(sent$doc_id, levels = docs$doc_id)))
  data.frame(document = docs$display, year = docs$year, file = docs$file,
             pages = docs$n_pages, words = as.integer(n_tok), types = as.integer(n_typ),
             sentences = n_sen,
             mean_sentence_length = round(as.numeric(n_tok) / pmax(n_sen, 1), 1),
             stringsAsFactors = FALSE)
}

#' Aggregate tagged-sentence counts per document (long format)
#' @param prefix "th_" or "md_"; @param per normalisation base (10000 / 1000)
category_profile <- function(sent, docs, toks, prefix, per) {
  cols <- grep(paste0("^", prefix), names(sent), value = TRUE)
  if (!length(cols)) return(NULL)
  n_tok <- quanteda::ntoken(toks)
  rows <- lapply(docs$doc_id, function(d) {
    s <- sent[sent$doc_id == d, cols, drop = FALSE]
    data.frame(doc_id = d, category = sub(prefix, "", cols, fixed = TRUE),
               count = as.integer(colSums(s)), stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  out$words <- as.integer(n_tok[out$doc_id])
  out$rate  <- round(out$count / pmax(out$words, 1) * per, 2)
  tot <- tapply(out$count, out$doc_id, sum)
  out$share <- round(100 * out$count / pmax(tot[out$doc_id], 1), 1)
  out$display <- factor(docs$display[match(out$doc_id, docs$doc_id)], levels = docs$display)
  out$year    <- docs$year[match(out$doc_id, docs$doc_id)]
  out$category <- factor(out$category, levels = sub(prefix, "", cols, fixed = TRUE))
  out
}

theme_trends     <- function(sent, docs, toks) category_profile(sent, docs, toks, "th_", 10000)
modality_profile <- function(sent, docs, toks) category_profile(sent, docs, toks, "md_", 1000)

#' Term-level counts per document for one category list (wide table)
term_table <- function(sent, docs, cats) {
  if (!length(cats)) return(NULL)
  rows <- lapply(docs$doc_id, function(d) {
    tt <- count_terms(sent$sentence[sent$doc_id == d], cats)
    tt$document <- docs$display[docs$doc_id == d]
    tt
  })
  long <- do.call(rbind, rows)
  wide <- stats::reshape(long, idvar = c("category", "term"), timevar = "document",
                         direction = "wide")
  names(wide) <- sub("^count\\.", "", names(wide))
  wide$total <- rowSums(wide[, -(1:2), drop = FALSE])
  wide <- wide[order(wide$category, -wide$total), , drop = FALSE]
  rownames(wide) <- NULL
  wide
}

#' Frequency list: raw and per-10,000-word frequency per document and overall
frequency_list <- function(toks, docs, remove_stopwords = TRUE, min_nchar = 2, n = 100) {
  tk <- toks
  if (remove_stopwords) tk <- quanteda::tokens_remove(tk, quanteda::stopwords("en"))
  tk <- quanteda::tokens_select(tk, min_nchar = min_nchar)
  m <- quanteda::dfm(tk)
  tot_words <- quanteda::ntoken(toks)[quanteda::docnames(m)]          # base = all words
  mm <- as.matrix(m)
  total <- colSums(mm)
  keep <- order(-total)[seq_len(min(n, length(total)))]
  out <- data.frame(term = colnames(mm)[keep], total = as.integer(total[keep]),
                    per10k_corpus = round(total[keep] / sum(tot_words) * 1e4, 2),
                    stringsAsFactors = FALSE, check.names = FALSE)
  for (i in seq_len(nrow(mm))) {
    d <- rownames(mm)[i]
    out[[docs$display[docs$doc_id == d]]] <- round(mm[i, keep] / tot_words[[d]] * 1e4, 2)
  }
  out$range <- as.integer(colSums(mm[, keep, drop = FALSE] > 0))       # in how many documents
  rownames(out) <- NULL
  out
}

#' Log-likelihood G2 exactly as Rayson & Garside (2000), with Log Ratio
#' (Hardie 2014). a, b = frequency in target / reference; c, d = corpus sizes.
rayson_ll <- function(a, b, c, d) {
  e1 <- c * (a + b) / (c + d)
  e2 <- d * (a + b) / (c + d)
  t1 <- ifelse(a > 0, a * log(a / e1), 0)
  t2 <- ifelse(b > 0, b * log(b / e2), 0)
  2 * (t1 + t2)
}

#' Critical values of G2 (1 d.f.) used in corpus linguistics (Rayson et al.)
LL_CRITICAL <- c("p < 0.05" = 3.84, "p < 0.01" = 6.63, "p < 0.001" = 10.83, "p < 0.0001" = 15.13)

#' Keyness: target documents vs reference documents.
#' G2 is signed: positive = over-used in target. Log Ratio uses 0.5 smoothing
#' for zero frequencies (Hardie 2014).
compute_keyness <- function(toks, target_ids, reference_ids = NULL,
                            min_count = 3, remove_stopwords = TRUE) {
  ids <- quanteda::docnames(toks)
  target_ids <- intersect(target_ids, ids)
  if (!length(target_ids)) stop("Choose at least one target document.", call. = FALSE)
  if (is.null(reference_ids) || !length(reference_ids)) reference_ids <- setdiff(ids, target_ids)
  reference_ids <- intersect(reference_ids, ids)
  if (!length(reference_ids)) stop("Keyness needs at least one reference document (upload 2+ policies).", call. = FALSE)
  if (length(intersect(target_ids, reference_ids))) stop("A document cannot be both target and reference.", call. = FALSE)

  tk <- toks[ids %in% c(target_ids, reference_ids)]
  # corpus sizes are ALL running words, before stop-word filtering
  size_t <- sum(quanteda::ntoken(tk)[quanteda::docnames(tk) %in% target_ids])
  size_r <- sum(quanteda::ntoken(tk)[quanteda::docnames(tk) %in% reference_ids])
  if (remove_stopwords) tk <- quanteda::tokens_remove(tk, quanteda::stopwords("en"))
  tk <- quanteda::tokens_select(tk, min_nchar = 2)
  grp <- ifelse(quanteda::docnames(tk) %in% target_ids, "target", "reference")
  m <- quanteda::dfm_group(quanteda::dfm(tk), groups = grp)
  mm <- as.matrix(m)
  a <- if ("target" %in% rownames(mm)) mm["target", ] else 0 * mm[1, ]
  b <- if ("reference" %in% rownames(mm)) mm["reference", ] else 0 * mm[1, ]
  keep <- (a + b) >= min_count
  if (!any(keep)) stop("No words reach the minimum count.", call. = FALSE)
  a <- a[keep]; b <- b[keep]
  g2 <- rayson_ll(a, b, size_t, size_r)
  over <- (a / size_t) >= (b / size_r)
  out <- data.frame(
    feature = names(a),
    G2 = round(ifelse(over, g2, -g2), 2),
    p = signif(stats::pchisq(g2, df = 1, lower.tail = FALSE), 3),
    n_target = as.integer(a), n_reference = as.integer(b),
    per10k_target = round(a / size_t * 1e4, 2),
    per10k_reference = round(b / size_r * 1e4, 2),
    log_ratio = round(log2(((a + 0.5) / size_t) / ((b + 0.5) / size_r)), 2),
    stringsAsFactors = FALSE
  )
  out$direction <- ifelse(out$G2 >= 0, "Over-used in target", "Over-used in reference")
  out <- out[order(-out$G2), , drop = FALSE]
  rownames(out) <- NULL
  attr(out, "sizes") <- c(target = size_t, reference = size_r)
  out
}

#' Window-based collocates of a single-word node (glob allowed, e.g. sustainab*).
#' Window counts are computed on running text (all words) within each document;
#' stop-words are filtered from the results only.
#'   O = co-occurrence frequency, E = f_node * f_coll * span / N
#'   MI = log2(O / E)                       (Church & Hanks 1990)
#'   t  = (O - E) / sqrt(O)                 (Church et al. 1991)
#'   LL = G2 on the 2x2 table of window vs rest-of-corpus (Dunning 1993; Evert 2008)
compute_collocates <- function(toks, node, span_left = 5, span_right = 5, min_freq = 3,
                               remove_stopwords = TRUE, doc_ids = NULL) {
  node <- tolower(trimws(node))
  if (!nzchar(node) || grepl("\\s", node)) stop("Enter one node word (wildcards allowed, e.g. sustainab*).", call. = FALSE)
  if (!is.null(doc_ids) && length(doc_ids)) toks <- toks[quanteda::docnames(toks) %in% doc_ids]
  tl <- as.list(toks)
  N <- sum(lengths(tl))
  node_rx <- paste0("^", gsub("\\*", ".*", gsub("([.^$|?+()\\[\\]{}\\\\])", "\\\\\\1", node, perl = TRUE)), "$")
  window_idx <- function(p, len) {
    left  <- if (p > 1 && span_left > 0) seq.int(max(1L, p - span_left), p - 1L) else integer(0)
    right <- if (p < len && span_right > 0) seq.int(p + 1L, min(len, p + span_right)) else integer(0)
    c(left, right)
  }
  coll <- list()
  f_node <- 0L
  for (d in tl) {
    pos <- which(grepl(node_rx, d, perl = TRUE))
    f_node <- f_node + length(pos)
    for (p in pos) coll[[length(coll) + 1L]] <- d[window_idx(p, length(d))]
  }
  coll <- unlist(coll, use.names = FALSE)
  if (is.null(coll)) coll <- character(0)
  if (!f_node) stop("The node word does not occur in the selected documents.", call. = FALSE)
  coll <- coll[!grepl(node_rx, coll, perl = TRUE)]
  if (!length(coll)) stop("No collocates found.", call. = FALSE)
  O <- table(coll)
  freq_all <- table(unlist(tl, use.names = FALSE))
  f_c <- as.numeric(freq_all[names(O)])
  O <- as.numeric(O)
  W <- length(coll)                          # total words inside node windows
  span <- span_left + span_right
  E <- f_node * f_c * span / N
  # 2x2: rows = in window / not; cols = collocate / other
  o11 <- O; o12 <- W - O; o21 <- f_c - O; o22 <- N - W - f_c + O
  o21 <- pmax(o21, 0); o22 <- pmax(o22, 0)
  r1 <- o11 + o12; r2 <- o21 + o22; c1 <- o11 + o21; c2 <- o12 + o22; n <- r1 + r2
  term <- function(o, e) ifelse(o > 0, o * log(o / e), 0)
  ll <- 2 * (term(o11, r1 * c1 / n) + term(o12, r1 * c2 / n) + term(o21, r2 * c1 / n) + term(o22, r2 * c2 / n))
  out <- data.frame(collocate = names(table(coll)), O = as.integer(O), freq_corpus = as.integer(f_c),
                    E = round(E, 3), MI = round(log2(O / E), 3), t_score = round((O - E) / sqrt(O), 3),
                    LL = round(ll, 2), stringsAsFactors = FALSE)
  out <- out[out$O >= min_freq, , drop = FALSE]
  if (remove_stopwords) out <- out[!out$collocate %in% quanteda::stopwords("en"), , drop = FALSE]
  out <- out[order(-out$LL), , drop = FALSE]
  rownames(out) <- NULL
  attr(out, "settings") <- list(node = node, f_node = f_node, N = N, span_left = span_left,
                                span_right = span_right, min_freq = min_freq,
                                remove_stopwords = remove_stopwords)
  out
}

#' Concordance (key word in context)
run_kwic <- function(corp, pattern, window = 10, doc_ids = NULL) {
  pats <- trimws(strsplit(pattern, ",", fixed = TRUE)[[1]])
  pats <- pats[nzchar(pats)]
  if (!length(pats)) stop("Enter a word or phrase.", call. = FALSE)
  if (!is.null(doc_ids) && length(doc_ids)) {
    corp <- quanteda::corpus_subset(corp, quanteda::docnames(corp) %in% doc_ids)
  }
  toks <- quanteda::tokens(corp)
  k <- quanteda::kwic(toks, pattern = quanteda::phrase(pats), window = window,
                      valuetype = "glob", case_insensitive = TRUE)
  k <- as.data.frame(k)
  disp <- quanteda::docvars(corp, "display")
  names(disp) <- quanteda::docnames(corp)
  if (!nrow(k)) {
    out <- data.frame(document = character(0), position = integer(0), pre = character(0),
                      keyword = character(0), post = character(0), relative_position = numeric(0))
  } else {
    n_tok <- quanteda::ntoken(toks)
    out <- data.frame(document = unname(disp[k$docname]), position = k$from, pre = k$pre,
                      keyword = k$keyword, post = k$post,
                      relative_position = round(k$from / as.numeric(n_tok[k$docname]), 4),
                      stringsAsFactors = FALSE)
  }
  attr(out, "documents") <- unname(disp)
  out
}
