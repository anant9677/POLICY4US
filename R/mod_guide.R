# mod_guide.R -- "Guide": what each tab does, and the order they are meant to
# be used in. Purely informational (no reactive dependency on `r`/`a`), so it
# can be the very first thing a new user opens, before any document is
# uploaded. The step order here must stay in sync with app_ui.R's nav_panel
# order -- both exist because the analytical workflow genuinely has an order
# (you cannot validate a dictionary you have not written yet), not because
# the tabs happen to be numbered.

#' One workflow-step accordion panel. Collapsed by default (bslib::accordion()
#' opens only the first panel), so the tab reads as a scannable nine-step list
#' rather than nine full cards stacked at once; expanding one step does not
#' close another (multiple = TRUE), so the step 3-5 loop can be read side by
#' side while deciding on the dictionary in step 6.
#' @param does,why,before_you_move_on a single string each -- paste0() them
#'   yourself if writing one across several lines (several string literals
#'   here would silently shift into the next parameter instead of
#'   concatenating; see the same note on method_card() in mod_methods.R).
guide_step <- function(n, title, does, why, before_you_move_on = NULL) {
  bslib::accordion_panel(
    title = shiny::span(shiny::tags$span(class = "badge text-bg-primary me-2", n), title),
    value = paste0("step-", n),
    shiny::p(shiny::strong("What it does: "), does),
    shiny::p(shiny::strong("Why here: "), why),
    if (!is.null(before_you_move_on))
      shiny::div(class = "alert alert-warning py-2 px-3 mb-0 small",
                shiny::strong("Before you move on: "), before_you_move_on)
  )
}

mod_guide_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    bslib::card(
      bslib::card_header("Guide: using POLICY4US in order"),
      shiny::p("The nine numbered tabs are not nine independent tools -- they are one workflow, in the order the ",
               "numbers give them. Doing them out of order is the single most common way to end up with numbers ",
               "that cannot be defended (a frequency table from a corpus that still has a duplicate document in it; ",
               "a validation sample drawn against a dictionary you then kept editing)."),
      shiny::div(class = "alert alert-info small mb-0",
                shiny::strong("The one loop in the sequence: "),
                paste0("steps 3-5 (Keywords, Collocates, Concordance) and step 6 (Dictionary) feed each other. ",
                       "Read what the corpus actually says in 3-5, use that to write or revise your dictionary in 6, ",
                       "then go back to 3-5 to check the revised categories -- as many times as you need. Only once ",
                       "you stop changing the dictionary do you move on to 7 and 8 (see Methods & References for why: ",
                       "a validation sample in step 8 records the exact dictionary version it was drawn against, and ",
                       "a later edit is flagged as making that sample stale)."))
    ),
    bslib::accordion(
      id = ns("steps_accordion"),
    guide_step(
      1, "Documents",
      paste0("Upload the policy texts (PDF, DOCX, TXT or MD). Each is checked by content (SHA-256), so the same ",
             "text under two file names is only ever counted once."),
      paste0("Every later number is a count or a rate over this exact corpus -- get it right first: correct labels, ",
             "correct years (year sets the order on every chart), no accidental duplicates."),
      paste0("Check the corpus table: right number of documents, each with a sensible page/character count, no ",
             "warnings. A document that looks truncated or garbled here will look truncated or garbled everywhere ",
             "downstream.")
    ),
    guide_step(
      2, "Overview",
      "Per-document word/sentence/type counts and a frequency list of the most common words.",
      paste0("A sanity check on the whole corpus before running any statistic on it -- word counts here are the ",
             "denominator of every rate computed in Keywords, Modality and the Dictionary tab."),
      paste0("Do the word counts look right for each document's length? A document with far fewer words than its ",
             "page count usually means extraction went wrong (scanned pages with no OCR text layer, for example) -- ",
             "fix that in Documents before trusting anything else.")
    ),
    guide_step(
      3, "Keywords",
      "Which words are statistically over/under-used in one document (or group) versus another.",
      paste0("This is how you find out what the corpus actually emphasises, in its own words, before you write a ",
             "single category in your dictionary -- so categories are grounded in the text, not just in what you ",
             "expected to find.")
    ),
    guide_step(
      4, "Collocates",
      "What words surround a term of interest, and how strongly.",
      paste0("Turns a single keyword into its typical phrasing -- useful both for refining Keywords results and for ",
             "writing more precise dictionary terms (e.g. discovering that 'sustainable' mostly collocates with ",
             "'tourism' and 'development', not 'environment', changes what you'd want that category to mean).")
    ),
    guide_step(
      5, "Concordance",
      "Every occurrence of a word/phrase shown in context (KWIC).",
      paste0("Keywords and Collocates give you numbers; this is where you read the actual sentences behind them, ",
             "which is what tells you whether a word is being used the way you assumed.")
    ),
    guide_step(
      6, "Dictionary",
      "Write or edit your researcher-defined categories (POLICY4US ships none by default).",
      paste0("Built from what steps 3-5 just showed you, refined against theory/literature. This is the app's one ",
             "genuinely qualitative, judgment-driven step -- everything after it is mechanical counting against ",
             "whatever you decide here."),
      paste0("Once you're satisfied, stop editing it. Every dictionary edit after this point invalidates any ",
             "validation sample already drawn in step 8 (the app will warn you, but the point is to not need the ",
             "warning -- freeze the dictionary, then validate).")
    ),
    guide_step(
      7, "Modality",
      paste0("Counts modal/semi-modal verbs (must, should, will, can, ...) in three fixed, published semantic ",
             "classes (Biber et al. 1999) -- this list is not user-editable the way the Dictionary tab is."),
      paste0("A second, independent lens on the same corpus: not what topics are emphasised (Dictionary), but how ",
             "committed or hedged the language around them is (obligation vs. prediction vs. mere possibility).")
    ),
    guide_step(
      8, "Validation",
      paste0("Draw a random sample of your dictionary's hits, code each one Relevant / Not relevant, and get ",
             "precision with a 95% confidence interval -- optionally have a second person code the same sample ",
             "blind, for Cohen's kappa and Krippendorff's alpha."),
      paste0("A dictionary match is a hypothesis, not a fact -- 'sustainab*' matches 'sustainable tourism' and ",
             "'unsustainable debt' alike. This is how you find out, with a number you can report, how often your ",
             "categories are actually measuring what you think they are."),
      paste0("Do this only after step 6 is frozen. If you must edit the dictionary afterwards, delete the affected ",
             "sample(s) and redraw -- the app flags a stale sample, but precision computed against an edited ",
             "dictionary is not a number you can defend in a methods section.")
    ),
    guide_step(
      9, "Export",
      paste0("Excel workbook of every table, a replication .zip (cleaned texts, checksums, the exact dictionary/",
             "lexicon used, results, an auto-written methods paragraph with citations, session info), and project ",
             "save/load."),
      paste0("The point of everything above was to produce something reportable and reproducible -- this is where ",
             "that happens. Save a project file too, so you (or a reviewer) can reopen the exact session later.")
    )
    )
  )
}

mod_guide_server <- function(id) {
  shiny::moduleServer(id, function(input, output, session) invisible(NULL))
}
