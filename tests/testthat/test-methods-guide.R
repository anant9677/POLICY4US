# Methods & References (citations with a verifiable identifier) and Guide
# (the step-by-step workflow walkthrough). These are documentation tabs, not
# analysis, so the tests check: the reference data is internally consistent
# (no duplicate/unused/malformed keys), the identifier-formatting helpers do
# what they claim, and every card mod_methods.R renders actually cites
# something that exists in REFERENCES -- the failure mode these guard against
# is a typo'd `key` silently producing an empty, uncited card.

test_that("REFERENCES is internally consistent", {
  keys <- vapply(REFERENCES, `[[`, "", "key")
  expect_false(anyDuplicated(keys) > 0)
  for (ref in REFERENCES) {
    expect_true(nzchar(ref$citation))
    expect_true(nzchar(ref$used_for))
    # exactly one of doi / url / isbn / note is set (a stable identifier, or
    # an explicit statement that none exists -- never both, never neither)
    present <- c(!is.null(ref$doi), !is.null(ref$url), !is.null(ref$isbn), !is.null(ref$note))
    expect_equal(sum(present), 1, info = ref$key)
  }
})

test_that("reference_identifier/reference_line follow the doi > url > isbn > note precedence", {
  doi_ref  <- list(doi = "10.1/x", citation = "C")
  url_ref  <- list(url = "https://example.org/p", citation = "C")
  isbn_ref <- list(isbn = "978-0-0-000000-0", citation = "C")
  none_ref <- list(citation = "C", note = "no stable online identifier found")

  expect_equal(reference_identifier(doi_ref), "https://doi.org/10.1/x")
  expect_equal(reference_identifier(url_ref), "https://example.org/p")
  expect_equal(reference_identifier(isbn_ref), "ISBN 978-0-0-000000-0")
  expect_equal(reference_identifier(none_ref), "no stable online identifier found")

  expect_match(reference_line(doi_ref), "https://doi.org/10.1/x", fixed = TRUE)
  expect_match(reference_line(none_ref), "no stable online identifier found", fixed = TRUE)
})

test_that("reference_link renders a real hyperlink for doi/url, and plain text otherwise", {
  doi_html  <- as.character(reference_link(list(doi = "10.1/x", citation = "C")))
  url_html  <- as.character(reference_link(list(url = "https://example.org/p", citation = "C")))
  isbn_html <- as.character(reference_link(list(isbn = "978-0", citation = "C")))
  none_html <- as.character(reference_link(list(citation = "C", note = "no stable online identifier found")))

  expect_match(doi_html, '<a href="https://doi.org/10.1/x"', fixed = TRUE)
  expect_match(url_html, '<a href="https://example.org/p"', fixed = TRUE)
  expect_false(grepl("<a ", isbn_html, fixed = TRUE))
  expect_match(isbn_html, "ISBN 978-0", fixed = TRUE)
  expect_false(grepl("<a ", none_html, fixed = TRUE))
  expect_match(none_html, "no stable online identifier found", fixed = TRUE)
})

test_that("REFERENCES_TEXT has one line per reference, each ending in its identifier", {
  expect_length(REFERENCES_TEXT, length(REFERENCES))
  for (i in seq_along(REFERENCES)) {
    expect_match(REFERENCES_TEXT[i], reference_identifier(REFERENCES[[i]]), fixed = TRUE)
  }
})

test_that("every method_card in Methods & References cites a real, existing reference", {
  html <- as.character(mod_methods_ui("m"))
  # every reference's own citation text must appear somewhere on the page
  # (HTML-escaped, since rendering turns '&' into '&amp;')
  for (ref in REFERENCES) expect_match(html, htmltools::htmlEscape(ref$citation), fixed = TRUE, info = ref$key)
  # a card with no references (Concordance; a reading tool, no formula) must
  # still render without error and say so, not silently show an empty list
  expect_match(html, "no formula", fixed = TRUE)
  # the formula block appears for methods that have one, and is absent where
  # formula = NULL was passed (Concordance, Dictionary, Modality, Software,
  # Overall approach) -- spot-check one of each
  expect_match(html, "G2 = 2 \\* \\[ a\\*ln")
  expect_match(html, "kappa = \\(p_o - p_e\\)")
  # cards are collapsible accordion panels, not nine permanently-open cards:
  # one <div class="accordion-body"> per method_card(), regardless of its
  # open/closed state (collapsing only toggles a CSS class, it never removes
  # the content from the DOM)
  expect_match(html, 'data-require-bs-caller="accordion()"', fixed = TRUE)
  expect_equal(lengths(regmatches(html, gregexpr("accordion-body", html, fixed = TRUE))), 9)
})

test_that("Guide covers all nine steps, in order, with the freeze-before-validating warning", {
  html <- as.character(mod_guide_ui("g"))
  for (step in c("Documents", "Overview", "Keywords", "Collocates", "Concordance",
                "Dictionary", "Modality", "Validation", "Export")) {
    expect_match(html, step, info = step)
  }
  # several steps mention each other in passing (step 2 mentions "Keywords",
  # the intro mentions "Dictionary"), so a step's own badge+header -- not the
  # first bare mention of its name anywhere -- is what must appear in order
  badges <- paste0('class="badge text-bg-primary me-2">', 1:9, "</span>")
  pos <- vapply(badges, function(b) regexpr(b, html, fixed = TRUE)[1], numeric(1))
  expect_true(all(pos > 0))          # every badge 1-9 actually rendered
  expect_true(all(diff(pos) > 0))    # ...and in that order
  expect_match(html, "freeze the dictionary", fixed = TRUE)
  expect_match(html, "stale", fixed = TRUE)
  # same collapsible-accordion structure as Methods & References, one panel
  # per guide_step()
  expect_match(html, 'data-require-bs-caller="accordion()"', fixed = TRUE)
  expect_equal(lengths(regmatches(html, gregexpr("accordion-body", html, fixed = TRUE))), 9)
})

test_that("mod_methods_server shows nothing live with an empty corpus, and the real methods note once loaded", {
  r <- new_state()
  a <- make_analysis(r)
  val <- list(precision = shiny::reactive(NULL))
  shiny::testServer(mod_methods_server, args = list(r = r, a = a, validation = val), {
    expect_null(output$live)
  })

  r2 <- new_state()
  r2$docs <- make_test_docs()[, names(empty_docs())]
  a2 <- make_analysis(r2)
  shiny::testServer(mod_methods_server, args = list(r = r2, a = a2, validation = val), {
    expect_match(paste(as.character(output$live), collapse = ""), "Your current run, written out", fixed = TRUE)
    expect_match(paste(as.character(output$live), collapse = ""), "Biber et al. (1999)", fixed = TRUE)
  })
})
