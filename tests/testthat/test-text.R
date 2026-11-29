test_that("normalise_chars fixes ligatures, quotes, dashes, bullets and invisible chars", {
  x <- paste0("e", intToUtf8(0xFB03), "cient ", intToUtf8(0x201C), "green", intToUtf8(0x201D),
              " 2010", intToUtf8(0x2013), "15 ", intToUtf8(0x2022), " item", intToUtf8(0x200B), "s")
  expect_equal(normalise_chars(x), "efficient \"green\" 2010-15 -  items")
})

test_that("remove_running_lines drops repeated headers/footers but keeps body", {
  pages <- sprintf("NATIONAL TOURISM POLICY\nBody text unique to page %s.\nPage %d of 5",
                   c("one", "two", "three", "four", "five"), 1:5)
  out <- remove_running_lines(pages)
  expect_false(any(grepl("NATIONAL TOURISM POLICY", out)))
  expect_false(any(grepl("of 5", out)))
  expect_true(all(grepl("Body text unique", out)))
})

test_that("remove_running_lines leaves short documents untouched", {
  pages <- c("HEADER\nA", "HEADER\nB")
  expect_identical(remove_running_lines(pages), pages)
})

test_that("reflow_lines joins wrapped lines, de-hyphenates and keeps structure", {
  lines <- c("The Ministry will promote sus-", "tainable tourism in coastal",
             "areas of the country.", "Objectives",
             "- first bullet", "- second bullet", "", "New paragraph here.")
  out <- strsplit(reflow_lines(lines), "\n\n", fixed = TRUE)[[1]]
  expect_equal(out[1], "The Ministry will promote sustainable tourism in coastal areas of the country.")
  expect_equal(out[2], "Objectives")
  expect_equal(out[3:4], c("- first bullet", "- second bullet"))
  expect_equal(out[5], "New paragraph here.")
})

test_that("reflow_lines does not split after function words before capitals", {
  out <- reflow_lines(c("This is managed by the Ministry of", "Tourism and its partners."))
  expect_equal(out, "This is managed by the Ministry of Tourism and its partners.")
})

test_that("clean_policy_text removes bare page numbers", {
  txt <- clean_policy_text(c("First page sentence.\n\n3\n", "Second page sentence.\n- 4 -\n"))
  expect_false(grepl("^3$|- 4 -", txt))
  expect_match(txt, "First page sentence.")
  expect_match(txt, "Second page sentence.")
})

test_that("labels, years and ids", {
  expect_equal(make_label("National_Tourism_Policy_2002.pdf"), "National Tourism Policy 2002")
  expect_equal(guess_year("Draft_NTP_2022.pdf"), 2022L)
  expect_equal(guess_year("policy.pdf", "Issued by the Ministry in 1982. Revised 1982."), 1982L)
  expect_true(is.na(guess_year("policy.pdf", "no year here")))
  expect_equal(make_doc_id("NTP 2022", c("ntp_2022")), "ntp_2022_2")
  expect_equal(make_doc_id("!!!"), "doc")
  expect_equal(display_label(c("A", "B"), c(2001L, NA)), c("A (2001)", "B"))
})

test_that("display_label does not repeat a year already in the label", {
  expect_equal(display_label(c("Tourism Policy 1982", "NTP", "Plan"), c(1982L, 2002L, NA)),
               c("Tourism Policy 1982", "NTP (2002)", "Plan"))
})
