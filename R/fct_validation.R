# fct_validation.R -------------------------------------------------------------
# Validation of dictionary / lexicon matches, following standard content-analysis
# practice (Krippendorff 2004; Grimmer & Stewart 2013 "validate, validate, validate"):
#   1. draw a reproducible random sample of hits per category (seed recorded)
#   2. code each hit Relevant / Not relevant  -> precision with Wilson 95% CI
#   3. a second coder codes the same hits blind -> Cohen's kappa, Krippendorff's alpha

CODES <- c("Relevant", "Not relevant")

empty_validation <- function() {
  data.frame(hit_id = character(0), list_type = character(0), category = character(0),
             doc_id = character(0), display = character(0), sent_key = character(0),
             sentence = character(0), match = character(0), start = integer(0),
             seed = integer(0), dict_version = character(0),
             coder1 = character(0), coder2 = character(0),
             note = character(0), stringsAsFactors = FALSE)
}

#' Reproducible random sample of n hits (all hits if fewer).
#' @param dict_version the category_hash() of the dictionary/lexicon this
#'   sample's hits were extracted from, recorded on every row so a later
#'   edit to the dictionary can be detected as having invalidated the
#'   sample (see mod_validation.R's staleness check). NA if not supplied
#'   (e.g. a caller that does not track dictionary versions).
sample_hits <- function(hits, n, seed, list_type, dict_version = NA_character_) {
  if (!nrow(hits)) stop("This category has no hits to sample.", call. = FALSE)
  n <- min(as.integer(n), nrow(hits))
  set.seed(as.integer(seed))
  idx <- sort(sample.int(nrow(hits), n))
  s <- hits[idx, , drop = FALSE]
  s$list_type <- list_type
  s$seed <- as.integer(seed)
  s$dict_version <- dict_version
  s$coder1 <- ""; s$coder2 <- ""; s$note <- ""
  s <- s[, names(empty_validation())]
  rownames(s) <- NULL
  s
}

#' Normalise free-text codes ("r", "1", "yes", "Relevant" ...) to CODES or ""
normalise_code <- function(x) {
  x <- tolower(trimws(as.character(x)))
  x[is.na(x)] <- ""
  out <- rep("", length(x))
  out[x %in% c("relevant", "r", "1", "yes", "y", "true", "t")] <- "Relevant"
  out[x %in% c("not relevant", "notrelevant", "not_relevant", "n", "0", "no", "false", "f",
               "irrelevant", "nr")] <- "Not relevant"
  out
}

#' Wilson score interval for a proportion (Wilson 1927)
wilson_ci <- function(x, n, conf = 0.95) {
  if (n == 0) return(c(lower = NA_real_, upper = NA_real_))
  z <- stats::qnorm(1 - (1 - conf) / 2)
  p <- x / n
  den <- 1 + z^2 / n
  centre <- (p + z^2 / (2 * n)) / den
  half <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / den
  c(lower = max(0, centre - half), upper = min(1, centre + half))
}

#' Precision per category from coder-1 codes; `totals` = total hits per category.
#' @param current_hashes optional named list/vector, e.g.
#'   list(Dictionary = category_hash(themes), Modality = category_hash(lexicon)),
#'   giving the CURRENT version id for each list type. When supplied, a
#'   `stale` column flags any category whose sample was drawn under a
#'   dictionary/lexicon version that no longer matches (i.e. the dictionary
#'   was edited after the sample was drawn, so precision here may no longer
#'   reflect what the current dictionary would find). NA (not TRUE/FALSE)
#'   when no dict_version was recorded or no current_hashes were given, so
#'   old project files and callers that don't track versions are left alone.
precision_table <- function(v, totals = NULL, current_hashes = NULL) {
  if (!nrow(v)) return(NULL)
  keys <- unique(v[, c("list_type", "category")])
  rows <- lapply(seq_len(nrow(keys)), function(i) {
    s <- v[v$list_type == keys$list_type[i] & v$category == keys$category[i], , drop = FALSE]
    coded <- sum(s$coder1 %in% CODES)
    rel <- sum(s$coder1 == "Relevant")
    ci <- wilson_ci(rel, coded)
    tot <- if (!is.null(totals)) totals[[paste(keys$list_type[i], keys$category[i], sep = "::")]] else NA
    dv <- if ("dict_version" %in% names(s)) s$dict_version[1] else NA_character_
    stale <- NA
    if (!is.null(current_hashes) && !is.na(dv)) {
      cur <- current_hashes[[keys$list_type[i]]]
      if (!is.null(cur)) stale <- !identical(dv, cur)
    }
    data.frame(list = keys$list_type[i], category = keys$category[i],
               total_hits = if (is.null(tot)) NA_integer_ else as.integer(tot),
               sampled = nrow(s), coded = coded, relevant = rel,
               precision = if (coded) round(rel / coded, 3) else NA_real_,
               ci95_lower = round(ci[["lower"]], 3), ci95_upper = round(ci[["upper"]], 3),
               seed = s$seed[1], dict_version = dv, stale = stale, stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

#' Cohen's kappa for two coders, nominal codes (Cohen 1960)
cohen_kappa <- function(a, b) {
  ok <- a %in% CODES & b %in% CODES
  a <- a[ok]; b <- b[ok]
  n <- length(a)
  if (!n) return(c(n = 0, agreement = NA, kappa = NA))
  lv <- sort(unique(c(a, b)))
  tab <- table(factor(a, lv), factor(b, lv))
  po <- sum(diag(tab)) / n
  pe <- sum(rowSums(tab) * colSums(tab)) / n^2
  k <- if (isTRUE(all.equal(pe, 1))) NA_real_ else (po - pe) / (1 - pe)
  c(n = n, agreement = po, kappa = k)
}

#' Krippendorff's alpha, nominal, two coders, no missing values in the pairs used
#' (Krippendorff 2004): alpha = 1 - D_o / D_e via the coincidence matrix
kripp_alpha_nominal <- function(a, b) {
  ok <- a %in% CODES & b %in% CODES
  a <- a[ok]; b <- b[ok]
  if (!length(a)) return(NA_real_)
  vals <- c(a, b)                        # each unit contributes both ordered pairs
  pairs_x <- c(a, b); pairs_y <- c(b, a)
  n <- length(vals)
  lv <- sort(unique(vals))
  o <- table(factor(pairs_x, lv), factor(pairs_y, lv))
  nc <- rowSums(o)
  d_o <- sum(o[row(o) != col(o)])
  d_e <- (sum(outer(nc, nc)) - sum(nc^2)) / (n - 1)
  if (d_e == 0) return(NA_real_)
  1 - d_o / d_e
}

#' Agreement per category (+ overall) for hits coded by both coders
agreement_table <- function(v) {
  both <- v[v$coder1 %in% CODES & v$coder2 %in% CODES, , drop = FALSE]
  if (!nrow(both)) return(NULL)
  grp <- unique(both[, c("list_type", "category")])
  one <- function(s, list, cat) {
    k <- cohen_kappa(s$coder1, s$coder2)
    data.frame(list = list, category = cat, units = as.integer(k[["n"]]),
               percent_agreement = round(100 * k[["agreement"]], 1),
               cohen_kappa = round(k[["kappa"]], 3),
               krippendorff_alpha = round(kripp_alpha_nominal(s$coder1, s$coder2), 3),
               stringsAsFactors = FALSE)
  }
  rows <- lapply(seq_len(nrow(grp)), function(i)
    one(both[both$list_type == grp$list_type[i] & both$category == grp$category[i], ],
        grp$list_type[i], grp$category[i]))
  rbind(do.call(rbind, rows), one(both, "All", "All categories"))
}

#' Blind sheet for a second coder (coder-1 codes are NOT included)
coder2_sheet <- function(v) {
  data.frame(hit_id = v$hit_id, list = v$list_type, category = v$category,
             document = v$display, sentence = v$sentence, matched_text = v$match,
             code = "", stringsAsFactors = FALSE)
}

#' Read a coder-2 CSV (needs columns hit_id and code) and merge into v
import_coder2 <- function(v, path) {
  x <- tryCatch(utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE,
                                encoding = "UTF-8"),
                error = function(e) stop("Could not read the CSV file.", call. = FALSE))
  if (!all(c("hit_id", "code") %in% names(x))) {
    stop("The CSV needs the columns 'hit_id' and 'code' (use the exported coder-2 sheet).", call. = FALSE)
  }
  codes <- normalise_code(x$code)
  i <- match(v$hit_id, x$hit_id)
  hit <- !is.na(i)
  v$coder2[hit] <- codes[i[hit]]
  attr(v, "matched") <- sum(hit & nzchar(v$coder2))
  v
}
