# mod_methods.R -- Methods & References: what every number in POLICY4US is,
# the exact formula behind it, and a verifiable citation (DOI/ISBN/URL) for
# each one. This is documentation, not a workflow step -- see the Guide tab
# for the step-by-step order. Nothing here depends on data being loaded,
# except the "Your current run" panel at the bottom, which only appears once
# documents are in the corpus (it reuses the same methods_note() that Export
# writes into every download, so the two always agree).

#' One method's accordion panel: name, plain-language description, formula,
#' which tab uses it, and its reference(s) (by REFERENCES `key`, so the text
#' above can't silently drift out of sync with the citation list). Collapsed
#' by default (bslib::accordion() opens only the first panel) so the tab
#' reads as a scannable list of nine headings rather than nine full cards at
#' once -- expanding one does not affect the others (multiple = TRUE).
#' @param description,formula a single string each (paste0() them yourself if
#'   writing one across several lines -- passing several string literals here
#'   would silently shift into the next parameter instead of concatenating).
method_card <- function(title, tab, description, formula, ref_keys) {
  refs <- Filter(function(r) r$key %in% ref_keys, REFERENCES)
  bslib::accordion_panel(
    title = shiny::span(title, shiny::tags$span(class = "badge text-bg-secondary ms-2", tab)),
    value = title,
    shiny::p(description),
    if (!is.null(formula)) shiny::tags$pre(class = "small bg-light p-2 rounded", formula),
    shiny::tags$ul(class = "small mb-0", lapply(refs, function(ref)
      shiny::tags$li(ref$citation, shiny::tags$br(), reference_link(ref),
                     shiny::tags$span(class = "text-muted", paste0(" -- used for: ", ref$used_for)))))
  )
}

mod_methods_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    bslib::card(
      bslib::card_header("Methods & References"),
      shiny::p("Every statistic POLICY4US reports is an established, published method -- nothing here is invented ",
               "or AI-generated. Each card below gives the formula actually implemented, which tab uses it, and a ",
               "reference you can look up yourself: a DOI link where one exists, otherwise the ISBN or the publisher/",
               "archive page. Full formula-level verification (hand-calculated examples, cross-checks against the ",
               "independent R packages these methods also appear in, and the full automated test suite) is documented ",
               "in NEWS.md."),
      shiny::p(class = "small text-muted",
               "How these identifiers were checked: each DOI/ISBN/URL below was looked up directly on the publisher's, ",
               "ACL Anthology's, or the DOI registry's own page on 2026-11-29 -- never guessed from the citation's shape. ",
               "Four of the fourteen references (older edited-volume chapters predating the DOI system) genuinely have ",
               "no stable online identifier; that is stated plainly rather than left blank or filled with a guess.")
    ),
    bslib::accordion(
      id = ns("methods_accordion"),
    method_card(
      "Keyness: log-likelihood G2 + Log Ratio", "3 Keywords",
      paste0("Which words are statistically over- or under-used in one set of documents (\"target\") compared to ",
             "another (\"reference\"), beyond what you'd expect from chance given how much text there is on each side."),
      paste("E1 = c*(a+b)/(c+d);  E2 = d*(a+b)/(c+d)",
            "G2 = 2 * [ a*ln(a/E1) + b*ln(b/E2) ]     (a, b = word's frequency in target / reference; c, d = total words in each)",
            "Log Ratio = log2( (a+0.5)/c / (b+0.5)/d )   (effect size; 0.5 added to avoid log(0))",
            "Reported significant at G2 >= 15.13 (p < 0.0001, 1 d.f.) by default.", sep = "\n"),
      c("dunning_1993", "rayson_garside_2000", "hardie_2014")
    ),
    method_card(
      "Collocation: MI, t-score, log-likelihood", "4 Collocates",
      "Which words co-occur with a node word more often than chance, within a window of N words either side.",
      paste("O = observed co-occurrence count; E = f(node) * f(collocate) * window_size / corpus_size",
            "MI = log2(O / E)                    (Mutual Information)",
            "t  = (O - E) / sqrt(O)",
            "LL computed on the full 2x2 contingency table (in-window/out-of-window x collocate/other)", sep = "\n"),
      c("church_hanks_1990", "church_et_al_1991", "dunning_1993", "evert_2008")
    ),
    method_card(
      "Concordance (KWIC)", "5 Concordance",
      paste0("Every occurrence of a word or phrase shown with its surrounding context, so a keyness or collocation ",
             "result can be read in situ rather than trusted as a bare number. A reading tool, not a statistical ",
             "test -- no formula."),
      NULL, character(0)
    ),
    method_card(
      "Dictionary-based content analysis", "6 Dictionary",
      paste0("Counting how often sentences match a researcher-defined list of terms per category (your dictionary ",
             "is your measurement instrument: POLICY4US ships none by default, and the app's own guidance is to ",
             "derive terms from theory or from what Keywords/Concordance actually show, then freeze the list before ",
             "validating precision)."),
      NULL, c("krippendorff_2004", "grimmer_stewart_2013")
    ),
    method_card(
      "Modality: Biber et al. (1999) semantic classes", "7 Modality",
      paste0("Counting modal and semi-modal verbs (must, should, will, can, ...) in three semantic classes from the ",
             "Longman Grammar: Permission/possibility/ability, Obligation/necessity, Volition/prediction -- ",
             "normalised per 1,000 words."),
      NULL, c("biber_et_al_1999", "fairclough_2003")
    ),
    method_card(
      "Validation: precision with a 95% confidence interval", "8 Validation",
      paste0("A random, reproducible sample of a category's dictionary hits is drawn (seed recorded) and coded ",
             "Relevant / Not relevant; precision = relevant / coded, reported with the Wilson score interval (more ",
             "reliable than the textbook normal-approximation interval at small sample sizes, which this is designed for)."),
      paste("p = x/n;  z = 1.96 for 95%",
            "centre = (p + z^2/2n) / (1 + z^2/n)",
            "half-width = z * sqrt( p(1-p)/n + z^2/4n^2 ) / (1 + z^2/n)", sep = "\n"),
      c("wilson_1927")
    ),
    method_card(
      "Inter-coder reliability: Cohen's kappa + Krippendorff's alpha", "8 Validation",
      paste0("When a second coder codes the same sample blind, how much they agree beyond what chance agreement ",
             "alone would predict -- two complementary measures (kappa is the more familiar one; alpha, ",
             "Krippendorff's own measure, is the one usually preferred in content-analysis methodology)."),
      paste("kappa = (p_o - p_e) / (1 - p_e)      p_o = observed agreement; p_e = agreement expected by chance",
            "alpha = 1 - D_o/D_e                   via the coincidence matrix over both coders' ordered pairs (nominal)",
            sep = "\n"),
      c("cohen_1960", "krippendorff_2004")
    ),
    method_card(
      "Software", "all tabs",
      "The tokenisation, corpus and document-feature-matrix engine every analysis above is built on.",
      NULL, c("benoit_et_al_2018")
    ),
    method_card(
      "Overall approach", "all tabs",
      paste0("Combining corpus statistics with qualitative close reading (corpus-assisted discourse studies), ",
             "rather than treating either alone as sufficient."),
      NULL, c("baker_et_al_2008")
    )
    ),
    shiny::uiOutput(ns("live"))
  )
}

mod_methods_server <- function(id, r, a, validation) {
  shiny::moduleServer(id, function(input, output, session) {
    output$live <- shiny::renderUI({
      ok <- tryCatch({ a$docs(); TRUE }, error = function(e) FALSE)
      if (!isTRUE(ok)) return(NULL)
      agreement <- agreement_table(r$validation)
      txt <- methods_note(a$docs(), a$themes(), a$lexicon(), r$keyness_settings,
                          if (!is.null(r$collocates)) attr(r$collocates, "settings") else NULL,
                          validation$precision(), agreement)
      bslib::card(
        bslib::card_header("Your current run, written out"),
        shiny::p(class = "small text-muted",
                 "The same methods note that '9 Export' writes into every download, generated from exactly the ",
                 "documents, dictionary, lexicon and settings loaded right now -- so what you read above and what ",
                 "you'd actually report are the same text."),
        shiny::tags$pre(class = "small", style = "white-space: pre-wrap;", txt)
      )
    })
  })
}
