# start.R -- run by POLICY4US.app in the foreground of the app process (do not run inside RStudio)
support <- file.path(Sys.getenv("HOME"), "Library", "Application Support", "POLICY4US")
app_dir <- file.path(support, "app")
url_file <- file.path(support, "url")

pkgs <- readLines(file.path(app_dir, "packages.txt"))
pkgs <- pkgs[nzchar(pkgs) & !startsWith(pkgs, "#") & pkgs != "testthat"]
missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) {
  msg <- sprintf("Missing R packages: %s. Open Terminal and run install.sh again.",
                 paste(missing, collapse = ", "))
  system2("osascript", c("-e", shQuote(sprintf('display alert "POLICY4US" message "%s"', msg))))
  quit(status = 1)
}

options(policy4us.desktop = TRUE)
cat(format(Sys.time()), "- starting POLICY4US with", R.version.string, "\n")

# If no window ever connects (browser failed to open), do not keep R running forever
later::later(function() {
  if (!isTRUE(getOption("policy4us.connected"))) {
    cat(format(Sys.time()), "- no window connected within 120 s; stopping\n")
    shiny::stopApp()
  }
}, delay = 120)

tryCatch(
  shiny::runApp(
    app_dir,
    host = "127.0.0.1",
    port = httpuv::randomPort(),
    launch.browser = function(url) {
      writeLines(url, url_file)
      cat(format(Sys.time()), "- opening window at", url, "\n")
      system2("/bin/bash", c(shQuote(file.path(support, "open_window.sh")), shQuote(url)), wait = FALSE)
    }
  ),
  finally = unlink(url_file)
)
cat(format(Sys.time()), "- POLICY4US stopped\n")
