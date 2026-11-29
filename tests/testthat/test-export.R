test_that("SHA-256 of files matches the system tool", {
  f <- tempfile(); writeLines("abc", f)
  h <- file_sha256(f)
  expect_match(h, "^[0-9a-f]{64}$")
  sys <- Sys.which(c("sha256sum", "shasum"))
  skip_if(all(!nzchar(sys)))
  out <- if (nzchar(sys[["sha256sum"]])) system2(sys[["sha256sum"]], f, stdout = TRUE)
         else system2(sys[["shasum"]], c("-a", "256", f), stdout = TRUE)
  expect_equal(h, sub("\\s.*$", "", out))
})

test_that("uploaded documents carry a checksum", {
  docs <- make_test_docs()
  expect_true(all(grepl("^[0-9a-f]{64}$", docs$sha256)))
})

test_that("Excel workbook is written with all sheets", {
  docs <- make_test_docs()
  f <- tempfile(fileext = ".xlsx")
  write_analysis_xlsx(f, list(Documents = docs[, c("display", "year")], Keywords = NULL,
                              Long = data.frame(x = strrep("a", 40000)),
                              `A very long sheet name that exceeds limit` = data.frame(y = factor("z"))))
  con <- unz(f, "xl/workbook.xml", "rb"); wb <- rawToChar(readBin(con, "raw", 1e6)); close(con)
  expect_match(wb, "Documents")
  expect_false(grepl("Keywords", wb))
  expect_match(wb, "A very long sheet name that exc")
})

test_that("project save/load round-trips and rejects foreign files", {
  docs <- make_test_docs()
  v <- sample_hits(data.frame(hit_id = "h1", category = "C", doc_id = "d", display = "D",
                              sent_key = "d#1", sentence = "s", match = "s", start = 1L), 1, 1, "Dictionary")
  f <- tempfile(fileext = ".rds")
  save_project(f, docs, "A: x", DEFAULT_LEXICON, v)
  p <- load_project(f)
  expect_equal(p$docs$sha256, docs$sha256)
  expect_equal(p$validation, v)
  g <- tempfile(fileext = ".rds"); saveRDS(list(a = 1), g)
  expect_error(load_project(g), "not a POLICY4US project")
  legacy <- tempfile(fileext = ".rds")
  save_project(legacy, docs, "A: x", DEFAULT_LEXICON, v)
  lp <- readRDS(legacy); lp$app <- "PolicyLens"; saveRDS(lp, legacy)
  expect_equal(load_project(legacy)$docs$sha256, docs$sha256)
  lp$app <- "Policy4US"; saveRDS(lp, legacy)
  expect_equal(load_project(legacy)$docs$sha256, docs$sha256)
  bad <- tempfile(fileext = ".rds")
  save_project(bad, docs, "broken dictionary", DEFAULT_LEXICON, v)
  expect_error(load_project(bad), "Problem line")
  ok_empty <- tempfile(fileext = ".rds")
  save_project(ok_empty, docs, DEFAULT_THEMES, DEFAULT_LEXICON, empty_validation())
  expect_silent(load_project(ok_empty))
})

test_that("methods note cites the methods actually run", {
  docs <- make_test_docs()
  th <- parse_category_text("Nature: green")
  lx <- parse_category_text(DEFAULT_LEXICON)
  prec <- data.frame(category = "Nature", precision = 0.9, ci95_lower = 0.8, ci95_upper = 0.95, coded = 50)
  ag <- data.frame(list = "All", units = 20L, percent_agreement = 90, cohen_kappa = 0.78, krippendorff_alpha = 0.79)
  note <- methods_note(docs, th, lx,
                       list(min_count = 5, remove_stopwords = TRUE, threshold = 6.63, target = "T", reference = "R"),
                       list(node = "green", f_node = 3, span_left = 5, span_right = 5, N = 100, min_freq = 3),
                       prec, ag)
  for (cite in c("Rayson and Garside (2000)", "Hardie, 2014", "Church & Hanks, 1990", "Biber et al. (1999)",
                 "Krippendorff, 2004", "Wilson, 1927", "Cohen, 1960", "Baker et al., 2008", "p < 0.01"))
    expect_match(note, cite, fixed = TRUE)
  expect_match(note, category_hash(th), fixed = TRUE)
  expect_match(note, substr(docs$sha256[1], 1, 12), fixed = TRUE)
  bare <- methods_note(docs, list(), lx)
  expect_false(grepl("Keywords\\.|Collocation\\.|Dictionary\\.|Validation\\.", bare))
})

test_that("replication package contains everything needed", {
  skip_if(!nzchar(Sys.which("zip")))
  docs <- make_test_docs()
  z <- tempfile(fileext = ".zip")
  write_replication_zip(z, docs, "A: x", DEFAULT_LEXICON, list(Documents = docs[, c("display", "year")]),
                        "methods", list(docs = docs, dict_text = "A: x", lex_text = DEFAULT_LEXICON,
                                        validation = empty_validation()))
  files <- utils::unzip(z, list = TRUE)$Name
  for (f in c("README.txt", "checksums.csv", "dictionary.txt", "modality_lexicon.txt", "results.xlsx",
              "methods_note.txt", "references.txt", "session_info.txt", "project.rds"))
    expect_true(paste0("POLICY4US_replication/", f) %in% files, info = f)
  expect_equal(sum(grepl("cleaned_texts/.*\\.txt$", files)), nrow(docs))
  ex <- tempfile(); utils::unzip(z, exdir = ex)
  ck <- utils::read.csv(file.path(ex, "POLICY4US_replication", "checksums.csv"))
  expect_equal(ck$sha256_original, docs$sha256)
  expect_silent(load_project(file.path(ex, "POLICY4US_replication", "project.rds")))
})
