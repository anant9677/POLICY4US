# utils_ui.R -------------------------------------------------------------------
# Shared UI helpers.

#' Standard data table
dt_table <- function(df, page_length = 15, filter = "top", ...) {
  DT::datatable(df, rownames = FALSE, filter = filter,
                options = list(pageLength = page_length, scrollX = TRUE, autoWidth = FALSE,
                               dom = "ftip"),
                ...)
}

#' PNG download for a reactive ggplot
download_plot_handler <- function(plot_r, name, width = 10, height = 6) {
  shiny::downloadHandler(
    filename = function() paste0(name, "_", format(Sys.Date()), ".png"),
    content = function(file) {
      w <- if (is.function(width)) width() else width
      h <- if (is.function(height)) height() else height
      ggplot2::ggsave(file, plot_r(), width = w, height = h, dpi = 300, bg = "white", limitsize = FALSE)
    }
  )
}

#' Sidebar editor for a category list (dictionary / modality lexicon), with
#' import/export of the list as a .txt file and its version id
category_editor_ui <- function(ns, title, value, help, reset_label = "Reset to default") {
  bslib::sidebar(
    width = 390, title = title,
    shiny::textAreaInput(ns("cats"), NULL, value = value, rows = 16, resize = "vertical"),
    shiny::div(class = "d-flex gap-2 flex-wrap",
      shiny::actionButton(ns("apply"), "Apply", class = "btn-primary btn-sm"),
      shiny::actionButton(ns("reset"), reset_label, class = "btn-outline-secondary btn-sm"),
      shiny::downloadButton(ns("save_txt"), "Save .txt", class = "btn-outline-secondary btn-sm")),
    shiny::fileInput(ns("load_txt"), NULL, accept = ".txt", buttonLabel = "Load .txt",
                     placeholder = "a saved list"),
    shiny::div(class = "small text-muted", "Version id: ", shiny::textOutput(ns("hash"), inline = TRUE)),
    shiny::helpText(help)
  )
}

#' Server logic for a category editor bound to r[[field]]
category_editor_server <- function(input, output, session, r, field, default, what,
                                   allow_empty = FALSE, file_name = "list.txt") {
  output$hash <- shiny::renderText(category_hash(parse_category_text(r[[field]], allow_empty = TRUE)))
  output$save_txt <- shiny::downloadHandler(
    filename = function() file_name,
    content = function(file) writeLines(r[[field]], file)
  )
  shiny::observeEvent(input$load_txt, {
    txt <- paste(readLines(input$load_txt$datapath, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    ok <- tryCatch({ parse_category_text(txt, allow_empty = allow_empty); TRUE },
                   error = function(e) {
                     shiny::showNotification(conditionMessage(e), type = "error", duration = 8)
                     FALSE
                   })
    if (ok) {
      r[[field]] <- txt
      shiny::updateTextAreaInput(session, "cats", value = txt)
      shiny::showNotification(paste(what, "loaded."), type = "message", duration = 3)
    }
  })
  shiny::observeEvent(input$apply, {
    ok <- tryCatch({ parse_category_text(input$cats, allow_empty = allow_empty); TRUE },
                   error = function(e) {
                     shiny::showNotification(conditionMessage(e), type = "error", duration = 8)
                     FALSE
                   })
    if (ok) {
      r[[field]] <- input$cats
      shiny::showNotification(paste(what, "applied."), type = "message", duration = 3)
    }
  })
  shiny::observeEvent(input$reset, {
    shiny::updateTextAreaInput(session, "cats", value = default)
    r[[field]] <- default
  })
  # keep the editor in sync when a project is loaded
  shiny::observeEvent(r[[field]], {
    if (!identical(input$cats, r[[field]])) shiny::updateTextAreaInput(session, "cats", value = r[[field]])
  }, ignoreInit = TRUE)
}

APP_CSS <- "
:root {
  --p4us-ink: #26333E;
  --p4us-ink-deep: #1C2B36;
  --p4us-forest: #45936F;
  --p4us-forest-light: #5FB489;
  --p4us-paper: #F7F6F2;
}
textarea.form-control { font-family: 'IBM Plex Mono', Menlo, Monaco, Consolas, monospace; font-size: 0.8rem; }
.preview-box { max-height: 460px; overflow-y: auto; white-space: pre-wrap;
               font-family: Georgia, 'Times New Roman', serif; font-size: 0.95rem; line-height: 1.5; }
.kwic-pre { text-align: right; color: #555; }
.kwic-key { font-weight: 700; color: var(--p4us-forest); }
.empty-hint { color: #6c757d; padding: 2rem; text-align: center; }
pre.shiny-text-output { white-space: pre-wrap; word-break: normal; font-size: 0.85rem; }

/* Navbar brand lockup: mark + custom wordmark (matches the POLICY4US brand kit) */
.navbar-brand { display: inline-flex; align-items: center; }
.p4us-brand {
  display: inline-flex; align-items: center; gap: 0.55rem;
}
.p4us-brand-mark { height: 28px; width: auto; display: inline-block; }
.p4us-brand-word {
  display: inline-flex; align-items: baseline;
  font-family: 'IBM Plex Mono', monospace; font-weight: 700; font-size: 1.05rem;
  letter-spacing: 0; color: var(--p4us-paper);
}
.p4us-brand-word span { margin-right: 0.12em; }
.p4us-brand-word span:last-child { margin-right: 0; }

.navbar.bg-primary, .navbar[style*='background-color: #26333E'] { border-bottom: 1px solid var(--p4us-ink-deep); }
"

#' NULL/NA default (base R only has %||% from 4.4)
`%||%` <- function(x, y) if (is.null(x) || (length(x) == 1 && is.na(x))) y else x

#' Compact download button that does not stretch inside cards
dl_button <- function(id, label) {
  shiny::div(class = "mt-2 mb-2", shiny::downloadButton(id, label, class = "btn-sm btn-outline-primary"))
}

#' A fileInput that lets the user pick a FOLDER instead of individual files.
#' Produces the exact markup shiny::fileInput() does (so its existing JS
#' binding and server-side input$<id> data.frame work completely unchanged),
#' with webkitdirectory/directory/mozdirectory added to the underlying
#' <input> so the OS folder picker opens instead of a file picker. Every
#' supported file inside the chosen folder (recursively) then arrives as if
#' it had been multi-selected by hand. One limitation: the standard fileInput
#' binding only reads each File object's base name, not its webkitRelativePath,
#' so files from different subfolders that happen to share a name are only
#' told apart by content (the existing SHA-256 de-dup in mod_documents.R).
dir_file_input <- function(id, label, ..., buttonLabel = "Choose folder") {
  x <- shiny::fileInput(id, label, multiple = TRUE, buttonLabel = buttonLabel, ...)
  htmltools::tagQuery(x)$find(".shiny-input-file")$
    addAttrs(webkitdirectory = NA, directory = NA, mozdirectory = NA)$
    allTags()
}
