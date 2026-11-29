# app_server.R -----------------------------------------------------------------
# Central state lives in `r` (reactiveValues); derived analysis objects are
# shared with every module through the list `a` of reactives.

new_state <- function() {
  shiny::reactiveValues(
    docs = empty_docs(),
    dict_text = DEFAULT_THEMES,
    lex_text = DEFAULT_LEXICON,
    validation = empty_validation(),
    keyness = NULL,
    keyness_settings = NULL,
    collocates = NULL,
    kwic = NULL
  )
}

make_analysis <- function(r) {
  docs <- shiny::reactive({
    d <- r$docs
    shiny::validate(shiny::need(nrow(d) > 0,
      "No policies loaded yet - add documents in the '1 Documents' tab."))
    order_docs(d)
  })
  themes  <- shiny::reactive(parse_category_text(r$dict_text, allow_empty = TRUE))
  lexicon <- shiny::reactive(parse_category_text(r$lex_text))
  corp    <- shiny::reactive(build_corpus(docs()))
  toks    <- shiny::reactive(word_tokens(corp()))
  sentences <- shiny::reactive(tag_sentences(split_sentences(docs()), themes(), lexicon()))
  list(docs = docs, themes = themes, lexicon = lexicon, corp = corp, toks = toks,
       sentences = sentences)
}

app_server <- function(input, output, session) {
  r <- new_state()
  a <- make_analysis(r)

  mod_guide_server("guide")
  mod_documents_server("documents", r)
  mod_overview_server("overview", a)
  mod_keyness_server("keyness", r, a)
  mod_collocates_server("collocates", r, a)
  mod_concordance_server("concordance", r, a)
  mod_themes_server("themes", r, a)
  mod_modality_server("modality", r, a)
  val <- mod_validation_server("validation", r, a)
  mod_export_server("export", r, a, val)
  mod_methods_server("methods", r, a, val)

  # Desktop mode: when the last window closes, stop R after a short grace
  # period (so a page reload does not kill the app).
  if (isTRUE(getOption("policy4us.desktop"))) {
    options(policy4us.connected = TRUE)
    .pl_sessions$n <- .pl_sessions$n + 1L
    session$onSessionEnded(function() {
      .pl_sessions$n <- .pl_sessions$n - 1L
      later::later(function() if (.pl_sessions$n <= 0L) shiny::stopApp(),
                   delay = getOption("policy4us.grace", 8))
    })
  }
}

.pl_sessions <- new.env()
.pl_sessions$n <- 0L
