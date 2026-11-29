test_that("no default dictionary categories ship; Biber lexicon parses", {
  expect_equal(parse_category_text(DEFAULT_THEMES, allow_empty = TRUE), list())
  expect_error(parse_category_text(DEFAULT_THEMES), "No categories")
  lx <- parse_category_text(DEFAULT_LEXICON)
  expect_equal(names(lx), c("Permission/possibility/ability", "Obligation/necessity", "Volition/prediction"))
  expect_true(all(c("can", "could", "=may", "might") %in% lx[[1]]))
  expect_true(all(c("must", "should", "have to", "need to", "ought to") %in% lx[[2]]))
  expect_true(all(c("will", "would", "shall") %in% lx[[3]]))
})

test_that("parse_category_text validates input", {
  expect_error(parse_category_text("no colon here"), "Problem line")
  expect_error(parse_category_text("A: x\nA: y"), "Duplicate")
  expect_error(parse_category_text("A: , ,"), "has no terms")
  expect_error(parse_category_text(": x"), "empty")
  expect_error(parse_category_text("A: *"), "only")
  out <- parse_category_text("# comment\nGreen Stuff: Sustainab*, Carrying Capacity  # trailing\n\n")
  expect_equal(out, list(`Green Stuff` = c("sustainab*", "carrying capacity")))
})

test_that("category_hash ignores comments/whitespace but tracks term changes", {
  a <- parse_category_text("A: x, y")
  b <- parse_category_text("# note\nA:   x,y  ")
  c <- parse_category_text("A: x, z")
  expect_equal(category_hash(a), category_hash(b))
  expect_false(category_hash(a) == category_hash(c))
  expect_equal(category_hash(list()), "none")
})

count1 <- function(term, text) stringi::stri_count_regex(text, term_to_regex(term))

test_that("term_to_regex: wildcards, phrases, boundaries, case", {
  expect_equal(count1("sustainab*", "Sustainable sustainability unsustainable"), 2)
  expect_equal(count1("*tourism", "ecotourism tourism"), 2)
  expect_equal(count1("eco*friendly", "eco-friendly ecofriendly"), 2)
  expect_equal(count1("carrying capacity", "carrying   capacity; Carrying\ncapacity"), 2)
  expect_equal(count1("green", "evergreen green greenery"), 1)
  expect_equal(count1("=may", "May 1992. States may act."), 1)
  expect_equal(count1("may", "May 1992. States may act."), 2)
  expect_equal(count1("pro-poor", "pro-poor tourism"), 1)
  expect_equal(count1("c++", "c++ and c"), 1)
  expect_equal(count1("(ppp)", "the (ppp) model"), 1)
})

test_that("Biber classes count central modals and semi-modals, not the month May", {
  lx <- parse_category_text(DEFAULT_LEXICON)
  x <- c("Operators must comply and have to register.", "States may act in May 2022.",
         "It will be done; it shall be reviewed.", "Agencies had better plan; they need to act.",
         "Nothing modal here.")
  m <- count_categories(x, lx)
  expect_equal(unname(m[1, "Obligation/necessity"]), 2)
  expect_equal(unname(m[2, "Permission/possibility/ability"]), 1)
  expect_equal(unname(m[3, "Volition/prediction"]), 2)
  expect_equal(unname(m[4, "Obligation/necessity"]), 2)
  expect_equal(sum(m[5, ]), 0)
})

test_that("count_terms and extract_hits agree with category counts", {
  th <- list(Nature = c("green", "sustainab*"))
  x <- c("green and sustainable", "sustainability", "nothing")
  expect_equal(count_terms(x, th)$count, c(1, 2))
  sent <- data.frame(doc_id = "d", display = "D", sent_key = paste0("d#", 1:3), sentence = x)
  h <- extract_hits(sent, th, "Nature")
  expect_equal(nrow(h), sum(count_categories(x, th)))
  expect_equal(h$match, c("green", "sustainable", "sustainability"))
  expect_false(anyDuplicated(h$hit_id) > 0)
  expect_equal(nrow(extract_hits(sent, list(N = "zzz"), "N")), 0)
})
