# A small shinytest2 smoke test: actually loads the app in a headless
# browser, uploads one real policy document, and switches through every
# tab. This is the ONLY test in the suite that exercises the real Shiny
# reactive wiring (app_server.R + every mod_*.R together) rather than one
# module in isolation via shiny::testServer -- it is exactly the kind of
# test that would catch a crash that only appears when several modules
# share the same `r`/`a` reactive state at once.
#
# It skips cleanly (never fails install.sh --test) when shinytest2 or a
# headless Chrome is not available on this machine.

test_that("the app starts without crashing, loads a document, and every tab renders", {
  testthat::skip_if_not_installed("shinytest2")

  app_dir <- normalizePath(file.path(testthat::test_path(), "..", ".."))
  driver <- tryCatch(
    shinytest2::AppDriver$new(
      app_dir, name = "policy4us-smoke", height = 900, width = 1400,
      options = list(shiny.maxRequestSize = 300 * 1024^2),
      timeout = 20000, load_timeout = 20000
    ),
    error = function(e) e
  )
  if (inherits(driver, "error")) {
    testthat::skip(paste("Could not start a headless browser for shinytest2, skipping smoke test:", conditionMessage(driver)))
  }
  on.exit(driver$stop(), add = TRUE)

  html <- driver$get_html("body")
  expect_match(html, "POLICY4US")
  expect_match(html, "Choose files")
  expect_false(grepl("An error occurred", html, fixed = TRUE))
  expect_false(grepl("Disconnected from the server", html, fixed = TRUE))

  # Upload one real policy document so the tabs that need at least one
  # document (Overview, Keywords, Collocates, Concordance, Modality,
  # Export) exercise their real reactive wiring, not just the empty-state
  # placeholder.
  doc_path <- file.path(tempdir(), "ntp_2022_smoke.txt")
  writeLines(paste(
    "National Tourism Policy 2022",
    "Sustainable tourism shall be the guiding principle. All destinations must adopt carrying capacity norms.",
    "The Ministry will endeavour to promote green tourism and encourage local communities to participate.",
    "Emission reduction and waste management will be monitored through certification and standards.",
    sep = "\n\n"
  ), doc_path)
  driver$upload_file(`documents-files` = doc_path)
  driver$wait_for_idle(timeout = 20000)

  html <- driver$get_html("body")
  expect_false(grepl("An error occurred", html, fixed = TRUE))
  expect_false(grepl("Disconnected from the server", html, fixed = TRUE))

  # Switch through every tab -- loading a module that reads `a$docs()`,
  # `a$toks()` or `a$sentences()` for the first time is exactly where a
  # cross-module reactive-wiring crash would show up.
  for (tab in c("2 Overview", "3 Keywords", "4 Collocates", "5 Concordance", "6 Dictionary",
                "7 Modality", "8 Validation", "9 Export", "Methods & References", "Guide",
                "1 Documents")) {
    driver$set_inputs(nav = tab)
    driver$wait_for_idle(timeout = 10000)
    html <- driver$get_html("body")
    expect_false(grepl("An error occurred", html, fixed = TRUE))
    expect_false(grepl("Disconnected from the server", html, fixed = TRUE))
  }
})
