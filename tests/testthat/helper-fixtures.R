# Test helpers: source the app code and build small synthetic policy files.
app_root <- normalizePath(file.path(testthat::test_path(), "..", ".."))
for (f in list.files(file.path(app_root, "R"), pattern = "\\.R$", full.names = TRUE)) source(f, local = FALSE)

POLICY_1982 <- paste(
  "Tourism Policy 1982",
  "The Government will promote India as a destination. Foreign exchange earnings and tourist arrivals are the main targets.",
  "Arrivals should grow every year and the industry may expand its market share.",
  "Infrastructure will be developed for foreign tourists in May 1982.",
  sep = "\n\n")
POLICY_2002 <- paste(
  "National Tourism Policy 2002",
  "Tourism is an engine of economic growth. The policy will increase arrivals and foreign exchange earnings.",
  "Private sector investment and public-private partnership will drive growth.",
  "Local communities should benefit, and the environment may be conserved where possible.",
  sep = "\n\n")
POLICY_2022 <- paste(
  "National Tourism Policy 2022",
  "Sustainable tourism shall be the guiding principle. All destinations must adopt carrying capacity norms.",
  "The Ministry will endeavour to promote green tourism and encourage local communities to participate.",
  "Emission reduction and waste management will be monitored through certification and standards.",
  "States may consider climate resilience. Private investment and FDI will be encouraged for growth.",
  sep = "\n\n")

write_txt <- function(txt, name) {
  p <- file.path(tempdir(), name); writeLines(txt, p); p
}

make_test_docs <- function() {
  paths <- c(write_txt(POLICY_2022, "ntp_2022.txt"), write_txt(POLICY_1982, "policy_1982.txt"),
             write_txt(POLICY_2002, "ntp_2002.txt"))
  res <- add_documents(empty_docs(), paths, basename(paths))
  order_docs(res$docs)
}

#' Multi-page PDF with a running header and page numbers on every page
make_test_pdf <- function(path = file.path(tempdir(), "test_policy_2015.pdf")) {
  grDevices::pdf(path, width = 8.5, height = 11)
  body <- list(
    c("The policy will promote sustainable tourism across all states.", "It covers coastal regions."),
    c("Carrying capacity shall be assessed for every destination.", "Beaches are a priority."),
    c("Local communities may participate in planning decisions.", "Panchayats are consulted."),
    c("Arrivals and foreign exchange remain important targets.", "Data will be published."))
  for (pg in 1:4) {
    graphics::plot.new()
    graphics::text(0.5, 0.98, "MINISTRY OF TOURISM - DRAFT POLICY DOCUMENT", cex = 0.8)
    for (i in seq_along(body[[pg]])) graphics::text(0.02, 0.8 - i * 0.05, body[[pg]][i], adj = 0, cex = 0.8)
    graphics::text(0.5, 0.02, sprintf("%d of 4", pg), cex = 0.8)
  }
  grDevices::dev.off()
  path
}

#' Small DOCX with a paragraph and a table
make_test_docx <- function(path = file.path(tempdir(), "guidelines_2019.docx")) {
  d <- officer::read_docx()
  d <- officer::body_add_par(d, "Coastal tourism guidelines 2019", style = "heading 1")
  d <- officer::body_add_par(d, "Operators must obtain certification before operating on beaches.")
  d <- officer::body_add_table(d, data.frame(Item = "Waste", Rule = "Waste shall be segregated at source."))
  print(d, target = path)
  path
}
