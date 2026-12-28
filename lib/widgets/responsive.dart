/// Shared adaptive-layout constants (PHASES.md Phase 6, "Large screens").
///
/// The app deliberately uses two layout families:
///
/// * Text-centric screens — legal pages, crisis support, weekly report,
///   thought record, grounding, breathing, onboarding — keep the
///   [kReadingColumn] cap at every window size. A comfortable measure
///   beats a wide one.
/// * Dashboard screens — the home tab body and Settings — switch to the
///   wide layout once the window reaches [kWideLayoutMinWidth], and their
///   card grids split into two columns at [kTwoColumnMinWidth] of content
///   width. The home Log tab and the journal Entries tab stay reading
///   columns inside the wide body, since they are vertical text flows.
const double kReadingColumn = 760;
const double kWideLayoutMinWidth = 900;
const double kTwoColumnMinWidth = 840;
const double kWideContentMaxWidth = 1000;

/// Horizontal padding (16 per side) dashboard bodies apply to content.
const double _kDashboardPadding = 32;

/// Width cap for dashboard bodies at the current window width.
double dashboardMaxWidth(double windowWidth) =>
    windowWidth >= kWideLayoutMinWidth
        ? kWideContentMaxWidth
        : kReadingColumn;

/// Content width available inside a dashboard body at [windowWidth],
/// after the width cap and horizontal padding.
double dashboardContentWidth(double windowWidth) {
  final cap = dashboardMaxWidth(windowWidth);
  final width = windowWidth < cap ? windowWidth : cap;
  return width - _kDashboardPadding;
}