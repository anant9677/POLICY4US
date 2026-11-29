test_that("TXT files are read", {
  p <- write_txt(POLICY_2022, "x_2022.txt")
  r <- read_policy_file(p)
  expect_equal(r$ext, "txt")
  expect_match(r$text, "carrying capacity")
  expect_equal(r$warning, "")
})

test_that("DOCX paragraphs and table cells are read", {
  r <- read_policy_file(make_test_docx())
  expect_match(r$text, "Operators must obtain certification")
  expect_match(r$text, "Waste shall be segregated at source.")
})

test_that("PDF text is extracted and running header + page numbers removed", {
  r <- read_policy_file(make_test_pdf())
  expect_equal(r$n_pages, 4L)
  expect_match(r$text, "Carrying capacity shall be assessed")
  expect_false(grepl("MINISTRY OF TOURISM - DRAFT", r$text))
  expect_false(grepl("of 4", r$text))
})

test_that("unsupported files fail clearly", {
  p <- write_txt("x", "table.csv")
  expect_error(read_policy_file(p), "Unsupported file type")
})

test_that("add_documents keeps good files and reports bad ones", {
  good <- write_txt(POLICY_1982, "policy_1982.txt")
  bad  <- write_txt("x", "notes.csv")
  res <- add_documents(empty_docs(), c(good, bad), c("policy_1982.txt", "notes.csv"))
  expect_equal(nrow(res$docs), 1)
  expect_equal(res$docs$year, 1982L)
  expect_named(res$errors, "notes.csv")
})

test_that("order_docs sorts by year, undated last, unique display labels", {
  d <- empty_docs()
  d <- rbind(d, data.frame(doc_id = c("a", "b", "c", "d"), label = c("X", "Y", "Z", "Y"),
                           year = c(2022L, NA, 1982L, NA), file = "f", ext = "txt",
                           n_pages = NA_integer_, n_chars = 1L, warning = "", text = "t"))
  o <- order_docs(d)
  expect_equal(o$doc_id, c("c", "a", "b", "d"))
  expect_false(anyDuplicated(o$display) > 0)
})
