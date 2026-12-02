# fct_plots.R ------------------------------------------------------------------
# ggplot2 figures (publication-ready, colour-blind safe Okabe-Ito palette)

OKABE_ITO <- c("#0072B2", "#009E73", "#D55E00", "#CC79A7", "#E69F00",
               "#56B4E9", "#F0E442", "#000000", "#999999")

pal_for <- function(levels) {
  cols <- rep_len(OKABE_ITO, length(levels))
  names(cols) <- levels
  cols
}

#' Truncate long document labels and angle them on the x axis.
#' Wrapping onto multiple stacked lines was tried first but still
#' overlapped between neighbouring bars once there were several long
#' policy labels in a narrow card: each wrapped line still needs its own
#' per-category width, and strwrap()'s character-count estimate does not
#' match actual (proportional-font) pixel width. A single truncated,
#' rotated line only needs diagonal space, so it stays legible regardless
#' of how many categories there are or how long their labels are.
wrap_x <- function(max_chars = 22) {
  trunc <- function(x) ifelse(nchar(x) > max_chars, paste0(substr(x, 1, max_chars - 1), "…"), x)
  ggplot2::scale_x_discrete(labels = trunc)
}

#' Wrap a long y-axis title onto two lines. The live in-app charts render at
#' a fixed height of only ~3.6-4in (plotOutput height / res=110), far
#' shorter than the 6in used for the downloaded PNG. A long y-axis title
#' rotated 90 degrees needs vertical room proportional to its full string
#' length; at that in-app height a one-line title like "Modals per 1,000
#' words" is taller than the whole device and overlaps the plot title
#' sitting above it (confirmed by rendering at the exact live dimensions).
#' Splitting it across two shorter rotated lines fixes this without
#' changing plotOutput's height.
wrap_y <- function(label, width = 14) paste(strwrap(label, width), collapse = "\n")

theme_policy <- function() {
  ggplot2::theme_minimal(base_size = 13) +
    ggplot2::theme(legend.position = "bottom", panel.grid.minor = ggplot2::element_blank(),
                   axis.text.x = ggplot2::element_text(size = 10, angle = 40, hjust = 1, vjust = 1),
                   plot.title.position = "plot",
                   plot.margin = ggplot2::margin(5.5, 11, 5.5, 5.5))
}

plot_category_rate <- function(tr, ylab, title) {
  ggplot2::ggplot(tr, ggplot2::aes(x = display, y = rate, colour = category, group = category)) +
    ggplot2::geom_line(linewidth = 1) +
    ggplot2::geom_point(size = 2.6) +
    ggplot2::scale_colour_manual(values = pal_for(levels(tr$category))) +
    ggplot2::labs(x = NULL, y = ylab, colour = NULL, title = title) +
    wrap_x() + theme_policy() +
    ggplot2::guides(colour = ggplot2::guide_legend(nrow = 2))
}

plot_category_share <- function(tr, title) {
  ggplot2::ggplot(tr, ggplot2::aes(x = display, y = share, fill = category)) +
    ggplot2::geom_col(width = 0.7) +
    ggplot2::scale_fill_manual(values = pal_for(levels(tr$category))) +
    ggplot2::labs(x = NULL, y = wrap_y("% of category matches"), fill = NULL, title = title) +
    wrap_x() + theme_policy() +
    ggplot2::guides(fill = ggplot2::guide_legend(nrow = 2))
}

plot_theme_trends   <- function(tr) plot_category_rate(tr, wrap_y("Matches per 10,000 words"), "Dictionary categories across policies")
plot_theme_share    <- function(tr) plot_category_share(tr, "Category mix within each policy")
plot_modality_rate  <- function(mp) plot_category_rate(mp, wrap_y("Modals per 1,000 words"), "Modal verbs by semantic class (Biber et al. 1999)")
plot_modality_share <- function(mp) plot_category_share(mp, "Share of modal classes within each policy")

#' Keyness bars; bars below the chosen G2 threshold are faded
plot_keyness <- function(ks, n = 20, threshold = 3.84) {
  pos <- utils::head(ks[ks$G2 > 0, ], n)
  neg <- ks[ks$G2 < 0, ]
  neg <- utils::head(neg[order(neg$G2), ], n)
  top <- rbind(pos, neg)
  if (!nrow(top)) return(NULL)
  top$feature <- factor(top$feature, levels = top$feature[order(top$G2)])
  top$significant <- abs(top$G2) >= threshold
  ggplot2::ggplot(top, ggplot2::aes(x = G2, y = feature, fill = direction, alpha = significant)) +
    ggplot2::geom_col() +
    ggplot2::geom_vline(xintercept = c(-threshold, threshold), linetype = "dashed", colour = "#777777") +
    ggplot2::scale_alpha_manual(values = c(`TRUE` = 1, `FALSE` = 0.35), guide = "none") +
    ggplot2::scale_fill_manual(values = c("Over-used in target" = "#0072B2",
                                          "Over-used in reference" = "#D55E00")) +
    ggplot2::labs(x = "Log-likelihood G2 (signed)", y = NULL, fill = NULL,
                  title = "Keywords: target vs reference",
                  subtitle = sprintf("Dashed lines = significance threshold (G2 = %.2f); faded bars fall below it", threshold)) +
    ggplot2::theme_minimal(base_size = 13) +
    ggplot2::theme(legend.position = "bottom", plot.title.position = "plot")
}

plot_collocates <- function(co, n = 20, measure = "LL") {
  top <- utils::head(co[order(-co[[measure]]), ], n)
  if (!nrow(top)) return(NULL)
  top$collocate <- factor(top$collocate, levels = rev(top$collocate))
  s <- attr(co, "settings")
  ggplot2::ggplot(top, ggplot2::aes(x = .data[[measure]], y = collocate)) +
    ggplot2::geom_col(fill = "#0072B2") +
    ggplot2::geom_text(ggplot2::aes(label = paste0("O=", O)), hjust = -0.15, size = 3.2, colour = "#555555") +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0, 0.15))) +
    ggplot2::labs(x = measure, y = NULL,
                  title = sprintf("Collocates of '%s' (window %dL-%dR)", s$node, s$span_left, s$span_right),
                  subtitle = "O = co-occurrence frequency") +
    ggplot2::theme_minimal(base_size = 13) +
    ggplot2::theme(plot.title.position = "plot")
}

plot_dispersion <- function(k) {
  docs <- attr(k, "documents")
  k$document <- factor(k$document, levels = rev(docs))
  ggplot2::ggplot(k, ggplot2::aes(x = relative_position, y = document)) +
    ggplot2::geom_point(shape = 124, size = 6, colour = "#0B5C7A") +
    ggplot2::scale_x_continuous(limits = c(0, 1), labels = function(x) paste0(round(100 * x), "%")) +
    ggplot2::scale_y_discrete(drop = FALSE) +
    ggplot2::labs(x = "Position in document", y = NULL, title = "Dispersion of hits") +
    ggplot2::theme_minimal(base_size = 13) +
    ggplot2::theme(panel.grid.minor = ggplot2::element_blank(), plot.title.position = "plot")
}

plot_overview <- function(ov) {
  ov$document <- factor(ov$document, levels = ov$document)
  ggplot2::ggplot(ov, ggplot2::aes(x = document, y = words)) +
    ggplot2::geom_col(fill = "#0072B2", width = 0.6) +
    ggplot2::labs(x = NULL, y = "Words", title = "Corpus size by policy") +
    wrap_x() + theme_policy()
}
