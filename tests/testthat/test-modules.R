# Server-side module tests (shiny::testServer)

upload_df <- function(paths) {
  data.frame(name = basename(paths), size = file.size(paths), type = "", datapath = paths,
             stringsAsFactors = FALSE)
}
loaded_state <- function(dict = "Nature: sustainab*, green, carrying capacity, climate") {
  r <- new_state()
  r$docs <- make_test_docs()[, names(empty_docs())]
  r$dict_text <- dict
  r
}

test_that("documents module: upload, skip duplicates, edit label/year, remove", {
  r <- new_state()
  paths <- c(write_txt(POLICY_1982, "policy_1982.txt"), write_txt(POLICY_2022, "ntp_2022.txt"),
             write_txt("x", "bad.csv"))
  shiny::testServer(mod_documents_server, args = list(r = r), {
    session$setInputs(files = upload_df(paths))
    expect_equal(nrow(r$docs), 2)
    expect_true(all(nchar(r$docs$sha256) == 64))
    session$setInputs(files = upload_df(paths[1]))
    expect_equal(nrow(r$docs), 2)
    session$setInputs(table_cell_edit = list(row = 1, col = 0, value = "Policy of 1982"))
    expect_equal(r$docs$label[1], "Policy of 1982")
    session$setInputs(table_cell_edit = list(row = 1, col = 1, value = "1983"))
    expect_equal(r$docs$year[1], 1983L)
    session$setInputs(table_cell_edit = list(row = 1, col = 1, value = "abc"))
    expect_equal(r$docs$year[1], 1983L)
    session$setInputs(preview_doc = r$docs$doc_id[1])
    expect_match(output$checksum, r$docs$sha256[1], fixed = TRUE)
    r$validation <- sample_hits(data.frame(hit_id = "h", category = "C", doc_id = r$docs$doc_id[1],
                                           display = "D", sent_key = "k", sentence = "s", match = "s",
                                           start = 1L), 1, 1, "Dictionary")
    session$setInputs(table_rows_selected = 1, remove = 1)
    expect_equal(nrow(r$docs), 1)
    expect_equal(nrow(r$validation), 0)
  })
})

test_that("documents module: duplicate content under a different file name is skipped", {
  r <- new_state()
  original <- write_txt(POLICY_1982, "policy_1982.txt")
  renamed_copy <- write_txt(POLICY_1982, "same_content_different_name.txt")
  shiny::testServer(mod_documents_server, args = list(r = r), {
    session$setInputs(files = upload_df(original))
    expect_equal(nrow(r$docs), 1)
    session$setInputs(files = upload_df(renamed_copy))
    expect_equal(nrow(r$docs), 1)    # same content, different file name -> still skipped
  })
})

test_that("documents module: two identical files chosen in the same upload batch are deduplicated", {
  r <- new_state()
  one <- write_txt(POLICY_2022, "a.txt")
  two <- write_txt(POLICY_2022, "b.txt")   # same content as a.txt, different name, same batch
  shiny::testServer(mod_documents_server, args = list(r = r), {
    session$setInputs(files = upload_df(c(one, two)))
    expect_equal(nrow(r$docs), 1)
  })
})

test_that("dictionary module: empty by default, invalid rejected, valid applied, file round-trip", {
  r <- new_state()
  r$docs <- make_test_docs()[, names(empty_docs())]
  a <- make_analysis(r)
  shiny::testServer(mod_themes_server, args = list(r = r, a = a), {
    expect_equal(length(a$themes()), 0)
    expect_error(tr())                                   # validation message: no dictionary
    session$setInputs(cats = "broken line", apply = 1)
    expect_identical(r$dict_text, DEFAULT_THEMES)
    session$setInputs(cats = "Coast: beach*, coastal", apply = 2)
    expect_equal(names(a$themes()), "Coast")
    expect_equal(output$hash, category_hash(a$themes()))
    f <- tempfile(fileext = ".txt"); writeLines("Nature: green\nGrowth: growth", f)
    session$setInputs(load_txt = data.frame(name = "d.txt", size = 1, type = "", datapath = f))
    expect_equal(names(a$themes()), c("Nature", "Growth"))
    expect_equal(levels(tr()$category), c("Nature", "Growth"))
    session$setInputs(reset = 1)
    expect_equal(length(a$themes()), 0)
  })
})

test_that("modality module uses Biber classes and can be reset", {
  r <- loaded_state()
  a <- make_analysis(r)
  shiny::testServer(mod_modality_server, args = list(r = r, a = a), {
    expect_equal(levels(mp()$category), names(parse_category_text(BIBER_LEXICON)))
    session$setInputs(cats = "Obligation: must, shall", apply = 1)
    expect_equal(names(a$lexicon()), "Obligation")
    session$setInputs(reset = 1)
    expect_identical(r$lex_text, BIBER_LEXICON)
  })
})

test_that("keyness module stores results, settings and threshold", {
  r <- loaded_state()
  a <- make_analysis(r)
  shiny::testServer(mod_keyness_server, args = list(r = r, a = a), {
    session$setInputs(target = "ntp_2022", reference = NULL, threshold = "6.63", min_count = 1,
                      n = 10, stop = TRUE, sig_only = TRUE, run = 1)
    expect_s3_class(r$keyness, "data.frame")
    expect_equal(r$keyness_settings$threshold, 6.63)
    expect_equal(length(r$keyness_settings$reference), 2)
    session$setInputs(threshold = "3.84")
    expect_equal(r$keyness_settings$threshold, 3.84)
    session$setInputs(target = character(0), run = 2)
    expect_s3_class(r$keyness, "data.frame")
  })
})

test_that("collocates and concordance modules store results", {
  r <- loaded_state()
  a <- make_analysis(r)
  shiny::testServer(mod_collocates_server, args = list(r = r, a = a), {
    session$setInputs(node = "will", docs = NULL, left = 3, right = 3, min_freq = 1, stop = FALSE,
                      measure = "LL", go = 1)
    expect_true(nrow(r$collocates) > 0)
    expect_equal(attr(r$collocates, "settings")$ranked_by, "LL")
    session$setInputs(node = "two words", go = 2)
    expect_equal(attr(r$collocates, "settings")$node, "will")    # error keeps previous result
  })
  shiny::testServer(mod_concordance_server, args = list(r = r, a = a), {
    session$setInputs(pattern = "arrival*", docs = NULL, window = 5, go = 1)
    expect_equal(nrow(r$kwic), 3)
    expect_equal(attr(r$kwic, "pattern"), "arrival*")
  })
})

test_that("validation module: sample, code, precision, no duplicate sample", {
  r <- loaded_state()
  a <- make_analysis(r)
  shiny::testServer(mod_validation_server, args = list(r = r, a = a), {
    session$setInputs(list = "Dictionary", category = "Nature", n = 3, seed = 11, note = "", draw = 1)
    expect_equal(nrow(r$validation), 3)
    expect_true(all(r$validation$seed == 11L))
    first <- r$validation$hit_id
    session$setInputs(rel = 1)
    session$setInputs(note = "metaphorical use", notrel = 1)
    expect_equal(r$validation$coder1[1:2], c("Relevant", "Not relevant"))
    expect_equal(r$validation$note[2], "metaphorical use")
    session$setInputs(draw = 2)                                # refused: sample exists
    expect_identical(r$validation$hit_id, first)
    p <- prec()
    expect_equal(p$coded, 2L); expect_equal(p$precision, 0.5)
    expect_true(p$total_hits >= 3)
    session$setInputs(list = "Modality", category = "Volition/prediction", n = 2, seed = 1, draw = 3)
    expect_equal(nrow(r$validation), 5)
    session$setInputs(list = "Dictionary", category = "Nature", clear = 1)
    expect_equal(nrow(r$validation), 2)
  })
})

test_that("validation module warns when the dictionary changes after a sample was drawn", {
  r <- loaded_state()
  a <- make_analysis(r)
  shiny::testServer(mod_validation_server, args = list(r = r, a = a), {
    session$setInputs(list = "Dictionary", category = "Nature", n = 2, seed = 1, draw = 1)
    expect_true(all(!is.na(r$validation$dict_version)))
    expect_null(output$staleness)   # just drawn: not stale yet
    r$dict_text <- "Nature: green"  # same category name, different terms -> new version id
    session$flushReact()
    expect_match(paste(as.character(output$staleness), collapse = ""),
                 "changed since this category's sample was drawn")
  })
})

test_that("export module: methods note and project load", {
  r <- new_state()
  a <- make_analysis(r)
  docs <- make_test_docs()
  f <- tempfile(fileext = ".rds")
  save_project(f, docs, "Coast: beach*", DEFAULT_LEXICON, empty_validation())
  val <- list(precision = shiny::reactive(NULL))
  shiny::testServer(mod_export_server, args = list(r = r, a = a, validation = val), {
    session$setInputs(load = data.frame(name = "p.rds", size = 1, type = "", datapath = f))
    expect_equal(nrow(r$docs), 3)
    expect_equal(r$dict_text, "Coast: beach*")
    expect_match(methods_txt(), "3 policy documents")
    expect_match(methods_txt(), "Biber et al. (1999)", fixed = TRUE)
  })
})

test_that("app_server starts with an empty corpus without errors", {
  shiny::testServer(app_server, {
    expect_equal(nrow(r$docs), 0)
    expect_error(a$docs())
    expect_equal(length(a$themes()), 0)
  })
})
