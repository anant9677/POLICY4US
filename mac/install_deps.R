# install_deps.R -- installs POLICY4US's R packages into the user library
args <- commandArgs(trailingOnly = TRUE)
pkg_file <- if (length(args)) args[1] else "packages.txt"
pkgs <- readLines(pkg_file)
pkgs <- trimws(pkgs[nzchar(trimws(pkgs)) & !startsWith(trimws(pkgs), "#")])

lib <- Sys.getenv("R_LIBS_USER")
if (!nzchar(lib)) lib <- file.path(Sys.getenv("HOME"), "Library", "R", "library")
lib <- path.expand(strsplit(lib, .Platform$path.sep)[[1]][1])
dir.create(lib, recursive = TRUE, showWarnings = FALSE)
.libPaths(c(lib, .libPaths()))

have <- function(p) requireNamespace(p, quietly = TRUE)
need <- pkgs[!vapply(pkgs, have, logical(1))]
cat("R", as.character(getRversion()), "| library:", lib, "\n")
if (length(need)) {
  cat("Installing:", paste(need, collapse = ", "), "\n")
  options(repos = c(CRAN = "https://cloud.r-project.org"))
  type <- if (.Platform$pkgType != "source") "binary" else "source"
  utils::install.packages(need, lib = lib, type = type, dependencies = c("Depends", "Imports", "LinkingTo"))
}
still <- pkgs[!vapply(pkgs, have, logical(1))]
if (length(still)) {
  cat("\nFAILED to install:", paste(still, collapse = ", "), "\n")
  quit(status = 1)
}
cat("All", length(pkgs), "packages ready.\n")
