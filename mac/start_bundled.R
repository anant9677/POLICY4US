# start_bundled.R -- run by the SELF-CONTAINED POLICY4US.app (built by
# build_dmg.sh) in the foreground of the app process. Unlike start.R (used by
# install.sh's system-R build), the app code, R runtime and package library
# all live read-only inside the .app bundle itself; only the running app's
# url-file and the log live under the user's Library folders, via the paths
# the launcher passes in through environment variables.
app_dir    <- Sys.getenv("POLICY4US_APP_DIR")
support    <- Sys.getenv("POLICY4US_SUPPORT_DIR")
open_window <- Sys.getenv("POLICY4US_OPEN_WINDOW_SCRIPT")
url_file   <- file.path(support, "url")

pkgs <- readLines(file.path(app_dir, "packages.txt"))
pkgs <- pkgs[nzchar(pkgs) & !startsWith(pkgs, "#") & !(pkgs %in% c("testthat", "shinytest2"))]
missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) {
  msg <- sprintf("Missing R packages in the bundled runtime: %s. Please reinstall POLICY4US.",
                 paste(missing, collapse = ", "))
  system2("osascript", c("-e", shQuote(sprintf('display alert "POLICY4US" message "%s"', msg))))
  quit(status = 1)
}

options(policy4us.desktop = TRUE)
cat(format(Sys.time()), "- starting POLICY4US (self-contained build) with", R.version.string, "\n")
cat(format(Sys.time()), "- R_HOME =", R.home(), "\n")
cat(format(Sys.time()), "- app_dir =", app_dir, "\n")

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
      # If launcher_bundled.sh already pre-launched PolicyViewer with a
      # loading screen (the normal cold-start case), it is already polling
      # this same url file itself and will switch to it on its own -- opening
      # a second window here would recreate the old duplicate-window bug.
      if (!identical(Sys.getenv("POLICY4US_VIEWER_PRELAUNCHED"), "1")) {
        system2("/bin/bash", c(shQuote(open_window), shQuote(url)), wait = FALSE)
      } else {
        cat(format(Sys.time()), "- viewer was pre-launched with a loading screen; it will pick up this URL itself\n")
      }
    }
  ),
  finally = unlink(url_file)
)
cat(format(Sys.time()), "- POLICY4US stopped\n")
